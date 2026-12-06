#!/usr/bin/env bash
#
# pve-create-vm.sh - Interactive VM builder for Proxmox VE (flagship script)
#
# Asks for the VM resources step by step, prints a brief, asks for
# confirmation and then runs `qm create` on the hypervisor.
#
# Works in two modes (auto-detected):
#   * from a workstation: connects to the node over SSH
#   * on the Proxmox node itself: runs `qm` locally
#
# Usage:  ./pve-create-vm.sh [--host IP] [--user USER] [--dry-run] [--remote]
#
set -Eeuo pipefail

VERSION="1.0.2"
PVE_HOST="${PVE_HOST:-192.168.0.50}"
PVE_USER="${PVE_USER:-root}"
LOG_FILE="${PVE_VM_LOG:-$HOME/pve-create-vm.log}"
DRY_RUN=0
FORCE_REMOTE=0

usage() {
  cat <<'USAGE'
pve-create-vm.sh - interactive VM builder for Proxmox VE

Options:
  --host IP     Proxmox node address (default: $PVE_HOST or 192.168.0.50)
  --user USER   SSH user             (default: $PVE_USER or root)
  --dry-run     Show the command but do not create anything
  --remote      Force SSH mode even if `qm` exists locally
  -h, --help    This help

Environment: PVE_HOST, PVE_USER, PVE_VM_LOG (log file, default ~/pve-create-vm.log)
USAGE
}

while (( $# )); do
  case $1 in
    --dry-run) DRY_RUN=1 ;;
    --remote)  FORCE_REMOTE=1 ;;
    --host)    PVE_HOST=${2:?missing value for --host}; shift ;;
    --user)    PVE_USER=${2:?missing value for --user}; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
  shift
done

# ---------- output helpers ----------
if [[ -t 1 ]]; then
  B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; N=$'\e[0m'
else
  B=''; G=''; Y=''; R=''; N=''
fi
die()  { echo "${R}ERROR:${N} $*" >&2; exit 1; }
warn() { echo "  ${Y}WARNING:${N} $*"; }

# read one line with a visible prompt (works with piped input too)
prompt() { # prompt <text> <default> -> sets REPLY_VAL
  printf '%s [%s]: ' "$1" "$2" >&2
  IFS= read -r REPLY_VAL || die "Input closed."
  REPLY_VAL=${REPLY_VAL:-$2}
}

ask() { # ask <var> <prompt> <default> <regex> <error>
  local __var=$1 __p=$2 __d=$3 __re=$4 __err=$5
  while true; do
    prompt "$__p" "$__d"
    if [[ $REPLY_VAL =~ $__re ]]; then printf -v "$__var" '%s' "$REPLY_VAL"; return 0; fi
    echo "  ${Y}!${N} $__err"
  done
}

ask_int() { # ask_int <var> <prompt> <default> <min> <max>
  local __var=$1 __p=$2 __d=$3 __min=$4 __max=$5
  while true; do
    prompt "$__p" "$__d"
    if [[ $REPLY_VAL =~ ^[0-9]+$ ]] && (( 10#$REPLY_VAL >= __min && 10#$REPLY_VAL <= __max )); then
      printf -v "$__var" '%s' "$((10#$REPLY_VAL))"; return 0
    fi
    echo "  ${Y}!${N} Enter a number between $__min and $__max."
  done
}

ask_yn() { # ask_yn <var> <prompt> <default 0|1>
  local __var=$1 __p=$2 __d=$3 __hint
  if [[ $__d == 1 ]]; then __hint="Y/n"; else __hint="y/N"; fi
  while true; do
    printf '%s [%s]: ' "$__p" "$__hint" >&2
    IFS= read -r REPLY_VAL || die "Input closed."
    case ${REPLY_VAL,,} in
      "")            printf -v "$__var" '%s' "$__d"; return 0 ;;
      y|yes|s|si|sí) printf -v "$__var" '%s' 1; return 0 ;;
      n|no)          printf -v "$__var" '%s' 0; return 0 ;;
    esac
    echo "  ${Y}!${N} Answer y or n."
  done
}

idx_find() { # idx_find <prefix> items...  -> 1-based index of first item starting with prefix, else 1
  local want=$1 i=1 it; shift
  for it in "$@"; do
    if [[ $it == "$want"* ]]; then echo "$i"; return 0; fi
    i=$((i + 1))
  done
  echo 1
}

choose() { # choose <var> <title> <default_index> items...  (also sets CHOICE_IDX)
  # internal names use a __c_ prefix so they never shadow the caller's variable
  local __c_var=$1 __c_title=$2 __c_def=$3 __c_i __c_n __c_sel
  shift 3
  local __c_items=("$@")
  __c_n=${#__c_items[@]}
  echo; echo "$__c_title"
  for __c_i in "${!__c_items[@]}"; do printf '  %d) %s\n' "$((__c_i + 1))" "${__c_items[$__c_i]}"; done
  while true; do
    prompt "Select 1-$__c_n" "$__c_def"
    __c_sel=$REPLY_VAL
    if [[ $__c_sel =~ ^[0-9]+$ ]] && (( 10#$__c_sel >= 1 && 10#$__c_sel <= __c_n )); then
      CHOICE_IDX=$((10#$__c_sel))
      printf -v "$__c_var" '%s' "${__c_items[$((CHOICE_IDX - 1))]}"
      return 0
    fi
    echo "  ${Y}!${N} Enter a number between 1 and $__c_n."
  done
}

# ---------- connection to the hypervisor ----------
LOCAL=0
if (( ! FORCE_REMOTE )) && command -v qm >/dev/null 2>&1; then LOCAL=1; fi

SSH_OPTS=()
CTL_DIR=''
cleanup() {
  if (( ! LOCAL )) && [[ -n $CTL_DIR ]]; then
    ssh "${SSH_OPTS[@]}" -O exit "$PVE_USER@$PVE_HOST" >/dev/null 2>&1 || true
    rm -rf "$CTL_DIR"
  fi
}
trap cleanup EXIT

pve() { # run a command string on the hypervisor
  if (( LOCAL )); then bash -c "$1"
  else ssh "${SSH_OPTS[@]}" "$PVE_USER@$PVE_HOST" "$1"
  fi
}

echo "${B}Proxmox VM builder v$VERSION${N}"
if (( LOCAL )); then
  echo "Mode: running on the Proxmox node"
else
  CTL_DIR=$(mktemp -d)
  SSH_OPTS=(-n -o ControlMaster=auto -o "ControlPath=$CTL_DIR/cm-%C" -o ControlPersist=300 -o ConnectTimeout=8)
  echo "Mode: SSH to $PVE_USER@$PVE_HOST (one password/key prompt, then the connection is reused)"
fi
(( DRY_RUN )) && echo "${Y}DRY RUN: nothing will be created.${N}"

PVE_VERSION=$(pve 'pveversion' 2>/dev/null) || die "Cannot reach the hypervisor ($PVE_HOST)."
echo "Connected: ${G}$PVE_VERSION${N}"

# ---------- inventory from the node ----------
NEXTID=$(pve 'pvesh get /cluster/nextid' | tr -d '"[:space:]')
[[ $NEXTID =~ ^[0-9]+$ ]] || die "Could not read the next free VM ID."

mapfile -t STORAGES < <(pve "pvesm status --content images | awk 'NR>1{print \$1}'")
(( ${#STORAGES[@]} )) || die "No storage that accepts VM disks was found."

mapfile -t ISOS < <(pve 'for s in $(pvesm status --content iso | awk "NR>1{print \$1}"); do pvesm list "$s" --content iso | awk "NR>1{print \$1}"; done')
mapfile -t BRIDGES < <(pve "ip -o link show type bridge | awk -F': ' '{print \$2}' | cut -d@ -f1 | grep -Ev '^(fwbr|fwpr|fwln|tap|veth)' || true")
(( ${#BRIDGES[@]} )) || BRIDGES=(vmbr0)

NODE_MEM_MB=$(pve "awk '/MemTotal/{print int(\$2/1024)}' /proc/meminfo" | tr -d '[:space:]' || true)

# ---------- profile (sets defaults only; everything stays editable) ----------
choose PROFILE "Select a profile (sets defaults, every value can be changed):" 1 \
  "Windows Server (UEFI + VirtIO drivers)" \
  "Windows 11 client (UEFI + TPM 2.0)" \
  "Linux server (cloud-init ready)" \
  "Custom"

case $CHOICE_IDX in
  1) D_OS=win11 D_MACHINE=q35   D_BIOS=ovmf    D_CORES=4 D_MEM=6144 D_DISK=60 D_TPM=0 D_CI=0 D_NAME=tpl-win2025 D_TAGS="lab,windows" D_ISOHINT=server ;;
  2) D_OS=win11 D_MACHINE=q35   D_BIOS=ovmf    D_CORES=4 D_MEM=8192 D_DISK=64 D_TPM=1 D_CI=0 D_NAME=tpl-win11   D_TAGS="lab,windows" D_ISOHINT=client ;;
  3) D_OS=l26   D_MACHINE=i440fx D_BIOS=seabios D_CORES=2 D_MEM=4096 D_DISK=32 D_TPM=0 D_CI=1 D_NAME=tpl-linux   D_TAGS="lab,linux" D_ISOHINT="" ;;
  *) D_OS=l26   D_MACHINE=i440fx D_BIOS=seabios D_CORES=2 D_MEM=2048 D_DISK=32 D_TPM=0 D_CI=0 D_NAME=vm01        D_TAGS="lab" D_ISOHINT="" ;;
esac

# ---------- collect the answers (can be re-run; previous answers become defaults) ----------
collect() {
  echo; echo "${B}-- General --${N}"
  while true; do
    ask VM_ID "VM ID" "${VM_ID:-$NEXTID}" '^[1-9][0-9]{2,8}$' "Use a number between 100 and 999999999."
    if pve "pvesh get /cluster/nextid --vmid $VM_ID" >/dev/null 2>&1; then break; fi
    echo "  ${Y}!${N} ID $VM_ID is already in use."
  done
  ask VM_NAME "Name (letters, digits, hyphens)" "${VM_NAME:-$D_NAME}" \
      '^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$' "Letters, digits and hyphens only; must not start or end with a hyphen."
  local tag_def=${VM_TAGS-$D_TAGS}
  ask VM_TAGS "Tags (comma separated, 'none' for no tags)" "${tag_def:-none}" '^[A-Za-z0-9_][A-Za-z0-9_.+;,-]*$' "Invalid tag list."
  [[ $VM_TAGS == none ]] && VM_TAGS=''

  echo; echo "${B}-- Operating system and firmware --${N}"
  local os_items=("win11 - Windows 11 / Server 2022 / Server 2025" "win10 - Windows 10 / Server 2016 / Server 2019" "l26 - Linux (2.6+ kernel)" "other - anything else")
  local sel
  choose sel "Guest OS type:" "$(idx_find "${VM_OS:-$D_OS}" "${os_items[@]}")" "${os_items[@]}"
  VM_OS=${sel%% *}

  local mach_items=("q35 (modern, PCIe)" "i440fx (classic, Proxmox default)")
  choose sel "Machine type:" "$(idx_find "${VM_MACHINE:-$D_MACHINE}" "${mach_items[@]}")" "${mach_items[@]}"
  VM_MACHINE=${sel%% *}

  local bios_items=("ovmf (UEFI, adds an EFI disk)" "seabios (legacy BIOS)")
  choose sel "Firmware:" "$(idx_find "${VM_BIOS:-$D_BIOS}" "${bios_items[@]}")" "${bios_items[@]}"
  VM_BIOS=${sel%% *}

  echo; echo "${B}-- CPU and memory --${N}"
  local cpu_items=("host (best performance; ties the VM to this CPU)" "x86-64-v3 (portable, recent CPUs)" "x86-64-v2-AES (portable, wide compatibility)" "kvm64 (generic, legacy)")
  choose sel "CPU type:" "$(idx_find "${VM_CPU:-host}" "${cpu_items[@]}")" "${cpu_items[@]}"
  VM_CPU=${sel%% *}
  ask_int VM_CORES "Cores (1 socket)" "${VM_CORES:-$D_CORES}" 1 128
  ask_int VM_MEM "Memory in MiB" "${VM_MEM:-$D_MEM}" 512 1048576

  echo; echo "${B}-- Disk and network --${N}"
  choose VM_STORE "Storage for the VM disk:" "$(idx_find "${VM_STORE:-local-lvm}" "${STORAGES[@]}")" "${STORAGES[@]}"
  ask_int VM_DISK "Disk size in GiB" "${VM_DISK:-$D_DISK}" 4 65536
  choose VM_BRIDGE "Network bridge:" "$(idx_find "${VM_BRIDGE:-vmbr0}" "${BRIDGES[@]}")" "${BRIDGES[@]}"
  local vlan_def=${VM_VLAN-}
  ask VM_VLAN "VLAN tag ('none' for untagged)" "${vlan_def:-none}" '^(none|[0-9]{1,4})$' "Enter 'none' or a VLAN number."
  if [[ $VM_VLAN == none ]]; then
    VM_VLAN=''
  elif (( 10#$VM_VLAN < 1 || 10#$VM_VLAN > 4094 )); then
    warn "VLAN $VM_VLAN is outside 1-4094; ignoring it."; VM_VLAN=''
  fi

  echo; echo "${B}-- Options --${N}"
  ask_yn VM_AGENT "Enable QEMU guest agent?" "${VM_AGENT:-1}"
  ask_yn VM_TPM "Add a virtual TPM 2.0?" "${VM_TPM:-$D_TPM}"
  if [[ $VM_OS == l26 || $VM_OS == other ]]; then
    ask_yn VM_CI "Add a Cloud-Init drive?" "${VM_CI:-$D_CI}"
  else
    VM_CI=0
  fi

  echo; echo "${B}-- Boot media --${N}"
  local iso_items=("${ISOS[@]}" "(none)")
  local iso_def=${#iso_items[@]} i=1 it first_win=0 found=0
  if [[ -n ${VM_ISO-} ]]; then
    iso_def=$(idx_find "$VM_ISO" "${iso_items[@]}")
  else
    for it in "${ISOS[@]}"; do
      local lc=${it,,}
      if [[ $VM_OS == win* ]]; then
        if [[ $lc != *virtio* && $lc != *ubuntu* && $lc != *debian* ]]; then
          if (( ! first_win )); then first_win=$i; fi
          if [[ -n $D_ISOHINT && $lc == *"$D_ISOHINT"* ]]; then iso_def=$i; found=1; break; fi
        fi
      elif [[ $lc == *ubuntu* || $lc == *debian* || $lc == *linux* ]]; then
        iso_def=$i; break
      fi
      i=$((i + 1))
    done
    if [[ $VM_OS == win* ]] && (( ! found )) && (( first_win )); then iso_def=$first_win; fi
  fi
  choose VM_ISO "Installer ISO (attached as CD/DVD on ide2):" "$iso_def" "${iso_items[@]}"
  [[ $VM_ISO == "(none)" ]] && VM_ISO=''

  if [[ $VM_OS == win* ]]; then
    local vio_def=${#iso_items[@]}
    i=1
    for it in "${ISOS[@]}"; do
      if [[ ${it,,} == *virtio* ]]; then vio_def=$i; break; fi
      i=$((i + 1))
    done
    if [[ -n ${VM_VIRTIO-} ]]; then vio_def=$(idx_find "$VM_VIRTIO" "${iso_items[@]}"); fi
    choose VM_VIRTIO "VirtIO drivers ISO (attached on ide0):" "$vio_def" "${iso_items[@]}"
    [[ $VM_VIRTIO == "(none)" ]] && VM_VIRTIO=''
  else
    VM_VIRTIO=''
  fi
  ask_yn VM_START "Start the VM right after creating it?" "${VM_START:-0}"
}

# ---------- build the qm command ----------
build_cmd() {
  local machine=$VM_MACHINE pek=0 slot
  if [[ $machine == i440fx ]]; then machine=pc; fi
  CMD=(qm create "$VM_ID"
       --name "$VM_NAME"
       --ostype "$VM_OS"
       --machine "$machine"
       --bios "$VM_BIOS"
       --cpu "$VM_CPU"
       --sockets 1
       --cores "$VM_CORES"
       --memory "$VM_MEM"
       --scsihw virtio-scsi-single
       --scsi0 "$VM_STORE:$VM_DISK,discard=on,ssd=1,iothread=1"
       --net0 "virtio,bridge=$VM_BRIDGE${VM_VLAN:+,tag=$VM_VLAN}"
       --agent "enabled=$VM_AGENT")
  if [[ -n $VM_TAGS ]]; then CMD+=(--tags "$VM_TAGS"); fi
  if [[ $VM_BIOS == ovmf ]]; then
    if [[ $VM_OS == win* ]]; then pek=1; fi
    CMD+=(--efidisk0 "$VM_STORE:1,efitype=4m,pre-enrolled-keys=$pek")
  fi
  if (( VM_TPM )); then CMD+=(--tpmstate0 "$VM_STORE:1,version=v2.0"); fi
  if [[ -n $VM_ISO ]]; then CMD+=(--ide2 "$VM_ISO,media=cdrom"); fi
  if [[ -n $VM_VIRTIO ]]; then CMD+=(--ide0 "$VM_VIRTIO,media=cdrom"); fi
  if (( VM_CI )); then
    slot=ide0
    if [[ -n $VM_VIRTIO ]]; then slot=ide3; fi
    CMD+=("--$slot" "$VM_STORE:cloudinit")
  fi
  if [[ -n $VM_ISO ]]; then CMD+=(--boot "order=ide2;scsi0"); else CMD+=(--boot "order=scsi0;net0"); fi
}

# quote one argument for bash only when needed (readable output, safe to execute)
shq() {
  if [[ $1 =~ ^[A-Za-z0-9_./:=+@%,-]+$ ]]; then printf '%s' "$1"
  else printf "'%s'" "${1//\'/\'\\\'\'}"
  fi
}
join_cmd() { local a out=''; for a in "$@"; do out+="$(shq "$a") "; done; printf '%s' "${out% }"; }

yn() { if (( $1 )); then echo yes; else echo no; fi; }

show_brief() {
  local pek_note=''
  if [[ $VM_BIOS == ovmf ]]; then pek_note=" + EFI disk on $VM_STORE"; fi
  echo; echo "${B}============== VM BRIEF ==============${N}"
  printf '  %-14s %s\n' "Target"   "$PVE_USER@$PVE_HOST"
  printf '  %-14s %s\n' "VM"       "$VM_ID  $VM_NAME${VM_TAGS:+   [tags: $VM_TAGS]}"
  printf '  %-14s %s\n' "OS type"  "$VM_OS"
  printf '  %-14s %s\n' "Firmware" "$VM_MACHINE / $VM_BIOS$pek_note"
  printf '  %-14s %s\n' "CPU"      "$VM_CORES cores, type $VM_CPU"
  printf '  %-14s %s\n' "Memory"   "$VM_MEM MiB"
  printf '  %-14s %s\n' "Disk"     "$VM_DISK GiB on $VM_STORE (VirtIO SCSI single, discard, SSD, iothread)"
  printf '  %-14s %s\n' "Network"  "VirtIO on $VM_BRIDGE${VM_VLAN:+, VLAN $VM_VLAN}"
  printf '  %-14s %s\n' "TPM 2.0"  "$(yn "$VM_TPM")"
  printf '  %-14s %s\n' "Guest agent" "$(yn "$VM_AGENT")"
  printf '  %-14s %s\n' "Cloud-Init" "$(yn "$VM_CI")"
  printf '  %-14s %s\n' "Installer ISO" "${VM_ISO:-none}"
  printf '  %-14s %s\n' "VirtIO ISO" "${VM_VIRTIO:-none}"
  printf '  %-14s %s\n' "Start after" "$(yn "$VM_START")"

  # sanity checks (warnings only)
  if [[ ${NODE_MEM_MB:-} =~ ^[0-9]+$ ]] && (( VM_MEM > NODE_MEM_MB )); then
    warn "Requested memory ($VM_MEM MiB) exceeds the node total ($NODE_MEM_MB MiB)."
  fi
  local avail
  avail=$(pve "pvesm status --storage '$VM_STORE' | awk 'NR>1{print int(\$6/1048576)}'" 2>/dev/null | tr -d '[:space:]' || true)
  if [[ $avail =~ ^[0-9]+$ ]] && (( VM_DISK > avail )); then
    warn "Disk ($VM_DISK GiB) is larger than the free space reported on $VM_STORE (~$avail GiB)."
  fi

  echo; echo "${B}Command that will run on the hypervisor:${N}"
  local i=3 line
  printf '  %s %s %s \\\n' "$(shq "${CMD[0]}")" "$(shq "${CMD[1]}")" "$(shq "${CMD[2]}")"
  while (( i < ${#CMD[@]} )); do
    line="$(shq "${CMD[$i]}") $(shq "${CMD[$((i + 1))]}")"
    if (( i + 2 < ${#CMD[@]} )); then printf '    %s \\\n' "$line"; else printf '    %s\n' "$line"; fi
    i=$((i + 2))
  done
  echo "${B}=======================================${N}"
}

# ---------- main loop: collect -> brief -> confirm ----------
while true; do
  collect
  build_cmd
  show_brief
  echo
  printf 'Create this VM? [y = create / r = re-enter values / N = cancel]: ' >&2
  IFS= read -r ANSWER || die "Input closed."
  case ${ANSWER,,} in
    y|yes|s|si|sí) break ;;
    r|re|redo)     continue ;;
    *)             echo "Cancelled. Nothing was created."; exit 0 ;;
  esac
done

REMOTE_CMD=$(join_cmd "${CMD[@]}")
mkdir -p "$(dirname "$LOG_FILE")"
printf '%s | %s@%s | dry_run=%s | %s\n' "$(date '+%F %T')" "$PVE_USER" "$PVE_HOST" "$DRY_RUN" "$REMOTE_CMD" >> "$LOG_FILE"

if (( DRY_RUN )); then
  echo; echo "${Y}[dry-run]${N} Would run on $PVE_HOST:"; echo "  $REMOTE_CMD"
  echo "Logged to $LOG_FILE"
  exit 0
fi

echo; echo "Creating VM $VM_ID on $PVE_HOST ..."
if ! pve "$REMOTE_CMD"; then die "qm create failed. Nothing else was changed; check the message above."; fi
echo "${G}VM $VM_ID ($VM_NAME) created.${N}"
echo; echo "Resulting configuration:"
pve "qm config $VM_ID" || true

if (( VM_START )); then
  echo; echo "Starting VM $VM_ID ..."
  pve "qm start $VM_ID" || warn "Could not start the VM."
fi

echo; echo "${B}Next steps${N}"
echo "  - Open the console: https://$PVE_HOST:8006 -> VM $VM_ID -> Console"
if [[ $VM_OS == win* && -n $VM_ISO ]]; then
  echo "  - Press a key at 'Press any key to boot from CD or DVD'."
  echo "  - At the disk screen choose 'Load driver' and browse the VirtIO CD:"
  echo "      vioscsi\\<windows version>\\amd64   (storage)  and  NetKVM\\<windows version>\\amd64  (network)"
fi
echo "  - Command logged to $LOG_FILE"
