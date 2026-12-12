#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Mass Deployment Template with Auto-Discovery (Linux + Windows)
# Usage:
#   ./deploy-wazuh-fleet.en.sh [MANAGER_IP] [VERSION] [SSH_USER]
# Optional environment variables (to reuse as a template for another agent):
#   SUBNETS="10.10.10 10.10.30"
#   LINUX_SCRIPT="scripts/wazuh/deploy-wazuh-linux.sh"
#   WIN_SCRIPT="scripts/wazuh/deploy-wazuh-windows.ps1"
#   INCLUDE_LOCAL="true"
# ==============================================================================
MANAGER_IP="${1:-10.10.30.40}"
WAZUH_VERSION="${2:-4.9.2-1}"
SSH_USER="${3:-administrator}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LINUX_SCRIPT="${LINUX_SCRIPT:-${SCRIPT_DIR}/deploy-wazuh-linux.sh}"
WIN_SCRIPT="${WIN_SCRIPT:-${SCRIPT_DIR}/deploy-wazuh-windows.ps1}"
INCLUDE_LOCAL="${INCLUDE_LOCAL:-true}"
read -r -a SUBNET_LIST <<< "${SUBNETS:-10.10.10 10.10.30}"

echo "=================================================="
echo "  Linux-Lab | Fleet Deploy (Auto-Discovery)"
echo "  Manager: ${MANAGER_IP} | Version: ${WAZUH_VERSION}"
echo "  Subnets: ${SUBNET_LIST[*]}"
echo "=================================================="

# ------------------------------------------------------------------------------
# SIEM01 Preflight: Disk usage check and vd_updater cache cleanup
#
# Why this block exists:
# During deployment, /var/ossec/queue/vd_updater (temporary decompression cache
# for the Vulnerability Detection module in Wazuh 4.9.2) grew to ~38 GB, filling
# the root partition (/) on SIEM01 to 100%. This caused two cascading failures:
#   1. wazuh-authd generated the key in memory but could not write to
#      /var/ossec/etc/client.keys ("No space left on device"), triggering false
#      "Duplicate agent name" errors on the agents.
#   2. wazuh-manager failed to restart cleanly.
# ------------------------------------------------------------------------------
DISK_USAGE="$(ssh -t "${SSH_USER}@${MANAGER_IP}" "df -P / | awk 'NR==2{gsub(/%/,\"\",\$5); print \$5}'" 2>/dev/null | tr -d '\r' | tail -n1 || echo "0")"
if [[ "$DISK_USAGE" =~ ^[0-9]+$ ]] && (( DISK_USAGE >= 90 )); then
  echo "[WARN] SIEM01 disk usage: ${DISK_USAGE}% (>=90%). Cleaning vd_updater cache..."
  ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/wazuh-control stop && sudo rm -rf /var/ossec/queue/vd_updater/tmp /var/ossec/queue/vd_updater/rocksdb && sudo mkdir -p /var/ossec/queue/vd_updater/tmp /var/ossec/queue/vd_updater/rocksdb && sudo chown -R wazuh:wazuh /var/ossec/queue/vd_updater && sudo systemctl start wazuh-manager"
  echo "[ OK ] vd_updater cleanup completed on SIEM01."
fi

# ------------------------------------------------------------------------------
# Auto-Discovery for Linux (SSH/22) and Windows (WinRM/5985 or OpenSSH/22)
# ------------------------------------------------------------------------------
discover_hosts() {
  echo ">>> Scanning subnets (${SUBNET_LIST[*]}) for Linux/Windows hosts..." >&2
  for prefix in "${SUBNET_LIST[@]}"; do
    for i in $(seq 1 254); do
      local ip="${prefix}.${i}"
      [[ "$ip" == "$MANAGER_IP" ]] && continue
      (
        # 1) Probe SSH (22/tcp) for Linux hosts
        if timeout 0.2 bash -c "</dev/tcp/${ip}/22" 2>/dev/null; then
          info="$(ssh -o BatchMode=yes -o ConnectTimeout=2 -o StrictHostKeyChecking=no \
            "${SSH_USER}@${ip}" "uname -s 2>/dev/null && hostname 2>/dev/null" 2>/dev/null || true)"
          os="$(sed -n '1p' <<<"$info" | tr -d '\r')"
          hname="$(sed -n '2p' <<<"$info" | tr -d '\r')"
          if [[ "$os" == "Linux" && -n "$hname" ]]; then
            echo "linux:${hname}:${ip}"
            exit 0
          fi
        fi
        # 2) Probe WinRM (5985/tcp) for Windows hosts without SSH
        if timeout 0.2 bash -c "</dev/tcp/${ip}/5985" 2>/dev/null; then
          echo "windows:win-${ip//./-}:${ip}"
        fi
      ) &
    done
    wait
  done | sort -u
}

LINUX_HOSTS=()
WINDOWS_HOSTS=()

if [[ "$INCLUDE_LOCAL" == "true" ]]; then
  LOCAL_NAME="$(hostname)"
  LINUX_HOSTS+=("${LOCAL_NAME}:local")
fi

while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  TYPE="${line%%:*}"
  REST="${line#*:}"
  if [[ "$TYPE" == "linux" ]]; then
    LINUX_HOSTS+=("$REST")
  elif [[ "$TYPE" == "windows" ]]; then
    WINDOWS_HOSTS+=("$REST")
  fi
done < <(discover_hosts)

echo "[INFO] Detected Linux hosts: ${#LINUX_HOSTS[@]}"
for h in "${LINUX_HOSTS[@]}"; do echo "   - ${h}"; done
echo "[INFO] Detected Windows hosts: ${#WINDOWS_HOSTS[@]}"
for h in "${WINDOWS_HOSTS[@]}"; do echo "   - ${h}"; done

# 1. Idempotent deployment on Linux fleet
for entry in "${LINUX_HOSTS[@]}"; do
  NAME="${entry%%:*}"
  IP="${entry##*:}"
  echo ""
  echo ">>> [LINUX] ${NAME} (${IP})"

  if [[ "$IP" == "local" ]]; then
    bash "$LINUX_SCRIPT" "$MANAGER_IP" "$WAZUH_VERSION"
  else
    scp -q "$LINUX_SCRIPT" "${SSH_USER}@${IP}:/tmp/deploy-agent-linux.sh"
    ssh -t "${SSH_USER}@${IP}" "bash /tmp/deploy-agent-linux.sh '${MANAGER_IP}' '${WAZUH_VERSION}'"
  fi
done

# 2. Report / deployment on Windows fleet
if [[ "${#WINDOWS_HOSTS[@]}" -gt 0 ]]; then
  echo ""
  if [[ -f "$WIN_SCRIPT" ]]; then
    for entry in "${WINDOWS_HOSTS[@]}"; do
      NAME="${entry%%:*}"
      IP="${entry##*:}"
      echo ">>> [WINDOWS] ${NAME} (${IP}) - Ready to execute ${WIN_SCRIPT} via WinRM/Ansible"
    done
  else
    echo "[INFO] Windows hosts detected, but ${WIN_SCRIPT} does not exist yet."
    echo "       Add the PowerShell MSI installer script to automate them."
  fi
fi

# 3. Synchronize client.keys and remove orphaned IDs on SIEM01
echo ""
echo ">>> Synchronizing state with SIEM01 (${MANAGER_IP})..."
REGISTERED="$(ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo cat /var/ossec/etc/client.keys" 2>/dev/null | tr -d '\r' || true)"

NEED_RESTART_MANAGER=0
AGENTS_TO_RESTART=()

for entry in "${LINUX_HOSTS[@]}"; do
  NAME="${entry%%:*}"
  IP="${entry##*:}"

  if ! grep -qi " ${NAME} " <<<"$REGISTERED"; then
    echo "[WARN] ${NAME} not found in SIEM01 client.keys. Truncating local key to re-enroll..."
    NEED_RESTART_MANAGER=1
    AGENTS_TO_RESTART+=("${NAME}:${IP}")
    if [[ "$IP" == "local" ]]; then
      sudo truncate -s 0 /var/ossec/etc/client.keys 2>/dev/null || true
    else
      ssh -t "${SSH_USER}@${IP}" "sudo truncate -s 0 /var/ossec/etc/client.keys 2>/dev/null || true"
    fi
  else
    # Marker-based check to avoid false positives from PTY/sudo output over ssh -t
    if [[ "$IP" == "local" ]]; then
      HAS_KEY="$(sudo test -s /var/ossec/etc/client.keys && echo "__HAS_KEY_YES__" || echo "__HAS_KEY_NO__")"
    else
      HAS_KEY="$(ssh -t "${SSH_USER}@${IP}" "sudo test -s /var/ossec/etc/client.keys && echo __HAS_KEY_YES__ || echo __HAS_KEY_NO__" 2>/dev/null | tr -d '\r' || true)"
    fi
    if ! grep -q "__HAS_KEY_YES__" <<<"$HAS_KEY"; then
      OLD_ID="$(awk -v n="$NAME" 'tolower($2)==tolower(n){print $1; exit}' <<<"$REGISTERED")"
      echo "[WARN] ${NAME} (ID ${OLD_ID}) exists on SIEM01 without a local client.keys. Removing orphaned entry..."
      if [[ -n "$OLD_ID" ]]; then
        ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/manage_agents -r ${OLD_ID}" >/dev/null
      fi
      NEED_RESTART_MANAGER=1
      AGENTS_TO_RESTART+=("${NAME}:${IP}")
    fi
  fi
done

if [[ "$NEED_RESTART_MANAGER" -eq 1 ]]; then
  echo "[INFO] Restarting wazuh-manager on SIEM01 to sync authd/remoted..."
  ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo systemctl restart wazuh-manager"
  sleep 5

  for entry in "${AGENTS_TO_RESTART[@]}"; do
    NAME="${entry%%:*}"
    IP="${entry##*:}"
    echo "[INFO] Restarting wazuh-agent on ${NAME} to complete enrollment..."
    if [[ "$IP" == "local" ]]; then
      sudo systemctl restart wazuh-agent
    else
      ssh -t "${SSH_USER}@${IP}" "sudo systemctl restart wazuh-agent"
    fi
  done
  sleep 10
fi

echo ""
echo "=================================================="
echo "  Final verification on SIEM01 (${MANAGER_IP})"
echo "=================================================="
ssh -t "${SSH_USER}@${MANAGER_IP}" "sudo /var/ossec/bin/agent_control -l"
