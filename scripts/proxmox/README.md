# Proxmox scripts

## `pve-create-vm.sh` — interactive VM builder (flagship script)

🇬🇧 Asks for the VM resources step by step, prints a **brief**, asks for **confirmation** and then runs `qm create` on the hypervisor. It is the standard way this lab creates VMs, so every VM is built the same way and every build is logged.

🇪🇸 Pide los recursos de la VM paso a paso, muestra un **resumen (brief)**, pide **confirmación** y recién entonces ejecuta `qm create` en el hypervisor. Es la forma estándar de crear VMs en este lab: todas se construyen igual y cada creación queda registrada.

### Usage / Uso

```bash
# From the admin workstation (SSH to the node)
./pve-create-vm.sh --host 192.168.0.50

# Preview only: shows the exact command, creates nothing
./pve-create-vm.sh --host 192.168.0.50 --dry-run

# On the Proxmox node itself (auto-detected, no SSH)
./pve-create-vm.sh
```

| Option | Meaning |
|---|---|
| `--host IP` | Node address (default `$PVE_HOST` or `192.168.0.50`) |
| `--user USER` | SSH user (default `$PVE_USER` or `root`) |
| `--dry-run` | Print the command, do not create anything |
| `--remote` | Force SSH mode even if `qm` exists locally |

Requirements: Bash 4+, SSH access to the node (the connection is opened once and reused, so you type the password a single time; `ssh-copy-id root@192.168.0.50` removes even that).

### Flow / Flujo

1. Connects and reads the **node inventory**: next free VM ID, storages that accept disks, ISOs, bridges.
2. Pick a **profile** (defaults only, everything stays editable):

| Profile | OS type | Machine / BIOS | Cores | RAM | Disk | TPM |
|---|---|---|---|---|---|---|
| Windows Server | `win11` | q35 / OVMF | 4 | 6144 MiB | 60 GiB | no |
| Windows 11 client | `win11` | q35 / OVMF | 4 | 8192 MiB | 64 GiB | yes |
| Linux server | `l26` | i440fx / SeaBIOS | 2 | 4096 MiB | 32 GiB | no (Cloud-Init yes) |
| Custom | `l26` | i440fx / SeaBIOS | 2 | 2048 MiB | 32 GiB | no |

3. Answers: ID, name, tags, OS type, machine, firmware, CPU type (menu), cores, memory, storage, disk size, bridge, VLAN, guest agent, TPM, Cloud-Init, installer ISO, VirtIO ISO, start after create.
4. Prints the **brief** and the exact `qm create` command.
5. `y` creates, `r` re-enters values (previous answers become the defaults), anything else cancels.
6. After creation it prints `qm config` as evidence, optionally starts the VM, and logs the command to `~/pve-create-vm.log`.

### Example: the Windows Server 2025 template (VM 9001)

Accepting the *Windows Server* profile defaults, choosing the Windows ISO and `virtio-win`, produces:

```bash
qm create 9001 \
  --name tpl-win2025 \
  --ostype win11 \
  --machine q35 \
  --bios ovmf \
  --cpu host \
  --sockets 1 \
  --cores 4 \
  --memory 6144 \
  --scsihw virtio-scsi-single \
  --scsi0 local-lvm:60,discard=on,ssd=1,iothread=1 \
  --net0 virtio,bridge=vmbr0 \
  --agent enabled=1 \
  --tags lab,windows \
  --efidisk0 local-lvm:1,efitype=4m,pre-enrolled-keys=1 \
  --ide2 local:iso/<windows-server-2025>.iso,media=cdrom \
  --ide0 local:iso/virtio-win-0.1.302.iso,media=cdrom \
  --boot 'order=ide2;scsi0'
```

### Safety / Seguridad

- It only runs `qm create` (plus read-only queries, `qm config` and, if you ask, `qm start`). It never deletes or modifies existing VMs.
- Every free-text value is validated (name, tags, numbers, VLAN) and every argument is shell-quoted, so input like `a;rm -rf /` is rejected.
- It refuses an ID that is already used by a VM or container.
- Warnings (not errors) if the requested RAM exceeds the node total or the disk exceeds the free space of the storage.

### Known limits

- One NIC, one socket, one data disk. Extra hardware is added afterwards in the GUI or with `qm set`.
- Cloud-Init is added as a drive only; user, SSH key and IP are set in the VM's Cloud-Init tab.
- Disk options are fixed (VirtIO SCSI single, discard, SSD emulation, iothread).

### Changelog

- **1.0.2** — the default installer ISO now follows the profile (*Windows Server* prefers an ISO named `server`, *Windows 11 client* one named `client`); before, both Windows profiles pre-selected the first Windows ISO, which was the Server one.
- **1.0.1** — CPU type is now a menu (typing `1` in a free-text field produced `--cpu 1`); helper bridges created by Proxmox for firewalled NICs (`fwbr*`, `fwpr*`, `fwln*`, `tap*`) are no longer offered as network bridges.
- **1.0.0** — first version.

### Test status

Tested with simulated `qm`, `pvesm`, `pvesh`, `ip` and `ssh` commands: input validation, injection attempt, ID already in use, re-enter, cancel, dry-run, real-run path and the SSH path. **Dry-run validated against the real node** (connection, inventory, ISO detection); the actual `qm create` is the remaining step to confirm. Use `--dry-run` first. If `qm` rejects an option, nothing else is changed; check `qm list` for a leftover and remove it with `qm destroy <id>`.

---

## `01-laptop-lid-ignore.sh`

Keeps a laptop-based Proxmox host running when the lid is closed. Run as root on the node.

---

## Host hardening files (installed on the node)

| File | Install path | Purpose |
|---|---|---|
| `lab-nat.service` | `/etc/systemd/system/lab-nat.service` | NAT (`MASQUERADE`) for the isolated lab network `10.10.10.0/24` through `vmbr0` |
| `99-lab-forward.conf` | `/etc/sysctl.d/99-lab-forward.conf` | Persistent IPv4 forwarding |
| `acwatch.sh` | `/usr/local/sbin/acwatch.sh` | Logs AC loss every minute (cron) and shuts the node down cleanly at 20% battery |

```bash
install -m 644 lab-nat.service /etc/systemd/system/
install -m 644 99-lab-forward.conf /etc/sysctl.d/
install -m 755 acwatch.sh /usr/local/sbin/
echo '* * * * * root /usr/local/sbin/acwatch.sh' > /etc/cron.d/lab-acwatch
sysctl --system && systemctl daemon-reload && systemctl enable --now lab-nat.service
```

Why they exist: the first attempt put the NAT rules as `post-up` lines inside `/etc/network/interfaces`; after a reboot the `vmbr1` block had lost them (the file had been rewritten), so the isolated network stopped reaching the LAN. A systemd unit and a `sysctl.d` file do not depend on that file.

`acwatch.sh` test without unplugging anything (logs the decision but does not shut down):

```bash
echo 0 > /tmp/fakeac
DRY=1 LOW=100 AC_FILE=/tmp/fakeac /usr/local/sbin/acwatch.sh
journalctl -t acwatch -n 3 --no-pager; rm /tmp/fakeac
```
