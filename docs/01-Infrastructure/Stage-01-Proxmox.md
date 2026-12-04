# Stage 01 — Proxmox Foundation / Fundación Proxmox

**Author:** Marcelo Ferrari · **Role:** Senior IT Operations & Service Delivery Leader
**Date started:** 2026-12-03 · **Status:** 🟡 In progress / En curso

---

## Executive Summary / Resumen ejecutivo

🇬🇧 This stage establishes the virtualization platform that hosts the whole lab: a Proxmox VE node, a verified ISO repository and a reusable Linux VM template with cloud-init and SSH-key authentication.

🇪🇸 Esta etapa establece la plataforma de virtualización que aloja todo el laboratorio: un nodo Proxmox VE, un repositorio de ISOs verificadas y un template Linux reutilizable con cloud-init y autenticación por clave SSH.

## Business requirements / Requisitos

The platform must support: Active Directory, Windows Servers and clients, Linux servers, monitoring, vulnerability management, documentation and ITSM systems.

## Hardware and software / Plataforma

| Item | Value |
|---|---|
| Host | `PROXMOX01` — Dell Pro Max |
| CPU | AMD Ryzen AI — 16 threads reported by Proxmox |
| RAM | 64 GB installed (61.98 GiB usable as reported) |
| Storage | NVMe, 442.75 GiB reported in Datacenter summary |
| Hypervisor | Proxmox VE **9.3.1** (Debian 13 "trixie") |
| Kernel after update | `7.0.14-30-pve` |
| Admin workstation | Dell Latitude 5440, Ubuntu (Wi-Fi) |
| Installer media | Ventoy 1.1.18 USB (Proxmox + Ubuntu ISOs) |

## Network / Red

| Item | Value |
|---|---|
| Subnet | 192.168.0.0/24 |
| Gateway / DNS | 192.168.0.1 |
| PROXMOX01 | 192.168.0.50 (static, set in installer) |
| Management UI | `https://192.168.0.50:8006` |
| Uplink | Wired Ethernet (Proxmox does not support Wi-Fi in practice) |

> Adaptation: the original plan used `192.168.100.0/24`. It was changed to match the real LAN. Before choosing `.50`, the address was verified as free (`ping` → *Destination Host Unreachable*). Recommended: exclude `.50`+ from the router's DHCP pool.

---

## Implementation log / Registro de implementación

### Day 1 — Installation media and install / Medios e instalación

**EN**
1. Downloaded the Proxmox VE ISO installer and a Ubuntu ISO.
2. Created a multi-boot USB with **Ventoy** so several ISOs coexist (copy `.iso` files to the `Ventoy` partition).
3. BIOS (F2): Virtualization/SVM **Enabled**, Secure Boot **Disabled**, UEFI mode. Boot menu with F12.
4. Installed Proxmox with FQDN `proxmox01.marcelolab.local`, IP `192.168.0.50/24`, gateway/DNS `192.168.0.1`, default ext4 on the internal NVMe.
5. Logged in at `https://192.168.0.50:8006` (realm *Linux PAM*).

**ES**
1. Se descargaron la ISO de Proxmox VE y una de Ubuntu.
2. Se creó un USB multi-boot con **Ventoy** para que convivan varias ISOs (se copian los `.iso` a la partición `Ventoy`).
3. BIOS (F2): Virtualización/SVM **habilitada**, Secure Boot **deshabilitado**, modo UEFI. Menú de arranque con F12.
4. Se instaló Proxmox con FQDN `proxmox01.marcelolab.local`, IP `192.168.0.50/24`, gateway/DNS `192.168.0.1`, ext4 por defecto en el NVMe interno.
5. Acceso en `https://192.168.0.50:8006` (realm *Linux PAM*).

**Ventoy commands used (on the admin workstation)**

```bash
lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINT      # identify the USB (TRAN=usb), never the system disk
sudo umount /dev/sdX1                          # release the USB
sudo sh Ventoy2Disk.sh -i /dev/sdX             # whole disk, destructive
sudo mount /dev/sdX1 /mnt/ventoy               # data partition (exFAT)
sudo cp *.iso /mnt/ventoy/ && sync
sudo umount /mnt/ventoy
```

> ⚠️ Ventoy needs the **whole disk** (`/dev/sdX`), not a partition (`/dev/sdX1`).

### Day 2 — Laptop-as-server tuning / Ajustes de notebook

The host is a laptop, so closing the lid must not suspend it.

```bash
sed -i 's/^#\?HandleLidSwitch=.*/HandleLidSwitch=ignore/' /etc/systemd/logind.conf
sed -i 's/^#\?HandleLidSwitchExternalPower=.*/HandleLidSwitchExternalPower=ignore/' /etc/systemd/logind.conf
systemctl restart systemd-logind
grep HandleLidSwitch /etc/systemd/logind.conf
```

Verified: both lines show `=ignore`. Script: `scripts/proxmox/01-laptop-lid-ignore.sh`.

### Day 3 — Repositories and updates / Repositorios y actualización

**EN** The default install enables the *enterprise* repositories, which require a subscription (`401 Unauthorized` on `apt update`). Fix, via **Node → Updates → Repositories**:

- Disabled `pve-enterprise` and `ceph-tentacle` (enterprise).
- Added **No-Subscription** (`pve-no-subscription`).
- Kept Debian `main`/`updates`/`security` enabled.
- Ran *Refresh* + `apt full-upgrade`, then rebooted.

**ES** La instalación por defecto habilita los repos *enterprise* (requieren suscripción y dan `401`). Se deshabilitaron `pve-enterprise` y `ceph-tentacle`, se agregó **No-Subscription**, se actualizó con `apt full-upgrade` y se reinició.

Result: `pve-manager/9.3.1`, kernel `7.0.14-30-pve`, `apt update` clean, later "All packages are up to date".

> The "no-subscription repository is not recommended for production" banner is expected in a lab.

### Day 4 — ISO repository / Repositorio de ISOs

Stored in `local` → `/var/lib/vz/template/iso/`.

| ISO | Size | Notes |
|---|---|---|
| `ubuntu-26.04.1-live-server-amd64.iso` | 2.8 GB | **SHA-256 verified** against the official `SHA256SUMS` → `OK` |
| `virtio-win-0.1.302.iso` | 837 MB | Windows VirtIO drivers (needed for Windows VMs) |

```bash
# Verify against the official checksum list
cd /tmp && wget https://releases.ubuntu.com/26.04.1/SHA256SUMS
cd /var/lib/vz/template/iso && sha256sum -c /tmp/SHA256SUMS --ignore-missing
# ubuntu-26.04.1-live-server-amd64.iso: OK
```

> The GUI *Download from URL* failed on the VirtIO URL with `301 Moved Permanently` (redirect not followed). Solution: `wget --content-disposition <url>` directly into the ISO directory.

### Day 5 — Linux template / Template Linux

**VM 9000 `tpl-ubuntu-2604`**

| Setting | Value |
|---|---|
| BIOS / Machine | SeaBIOS / i440fx |
| CPU | 2 cores, type `host` |
| Memory | 4 GiB |
| SCSI controller | VirtIO SCSI single |
| Disk | `scsi0`, 32 GiB, discard on, iothread on, on `local-lvm` |
| Network | VirtIO on `vmbr0` |
| QEMU Guest Agent | Enabled |
| Cloud-Init drive | `ide0` on `local-lvm` |

**Preparation inside the VM**

```bash
sudo apt update && sudo apt full-upgrade -y
sudo apt install -y qemu-guest-agent cloud-init
```

Notes:
- On Ubuntu the guest-agent unit is `static`; it starts when Proxmox presents the virtio channel, so a **full shutdown/start from Proxmox** is required (an in-guest reboot is not enough).
- Confirmed: agent `active (running)` and the VM IP visible in Proxmox *Summary*.

**Generalization before converting** (script: `scripts/templates/prepare-linux-template.sh`)

```bash
sudo cloud-init clean --logs
sudo truncate -s 0 /etc/machine-id
sudo rm -f /var/lib/dbus/machine-id
sudo ln -s /etc/machine-id /var/lib/dbus/machine-id
sudo apt clean
cat /dev/null > ~/.bash_history && history -c
sudo shutdown -h now
```

The empty `machine-id` gives every clone its own identity (important for DHCP and for Zabbix later). **Do not boot the template after this step**, or the ID is regenerated.

**Authentication:** ed25519 SSH key (public key placed in the Cloud-Init *SSH public key* field; private key stays on the admin workstation). Password kept only for console access.

**Clone test — VM 101 `LINUX01`:** full clone, Cloud-Init user `labadmin` + SSH key. Result: SSH login **without password** succeeded, hostname applied by cloud-init (`labadmin@LINUX01`).

> The clone received `192.168.0.81` by DHCP. For servers that will be monitored, set a static IP in Cloud-Init (`ip=192.168.0.51/24,gw=192.168.0.1`).

---

## Success criteria / Criterios de éxito

- [x] Proxmox installed
- [x] Management IP configured
- [x] Administration interface accessible
- [x] Repositories fixed (no-subscription) and system updated
- [x] ISO repository ready (Ubuntu Server verified, VirtIO)
- [x] Linux template created and tested via clone
- [x] Laptop lid-switch handling configured
- [ ] SSH from workstation to the Proxmox host documented/hardened *(pending)*
- [ ] Clone `machine-id` verified different from the template *(pending verification)*
- [ ] Backup job created and tested *(pending)*
- [ ] Windows template created *(pending — needs Windows Server 2022 ISO)*

## Planned: backup job / Backup planificado

| Field | Value |
|---|---|
| Schedule | `sun 03:00` |
| Mode | Snapshot |
| Compression | ZSTD |
| Retention | Keep last 4 |
| Storage | `local` (same disk) |

> Risk: backups on the same NVMe protect against mistakes, not disk failure. Add an external target (USB/NAS/network share) later.

---

## Lessons Learned / Lecciones aprendidas

- **Verify where you are before running destructive commands.** Template cleanup (`truncate /etc/machine-id`) was first pasted on the admin laptop instead of the VM. Check `hostname` first.
- **Ventoy needs the whole disk**, and a file manager (Nautilus) can keep the mount busy (`lsof` revealed it).
- **Enterprise repos need a subscription:** switch to no-subscription on lab nodes.
- **GUI "Download from URL" does not follow redirects;** use `wget` on the node.
- **Always verify ISO checksums** against the vendor's published list.
- **Adapt the plan to the real network** and document the deviation.
- Guest-agent changes require a full power cycle from the hypervisor.

## Business Value / Valor de negocio

Reusable, standardized templates cut provisioning from hours to minutes, remove configuration drift between servers, and make every VM identifiable. Verified media and documented change history are the basis of an auditable build process.

## Interview Talking Points / Puntos para entrevistas

- Built a Proxmox-based enterprise lab with template-driven provisioning (cloud-init, guest agent, unique machine IDs).
- Replaced password-only access with SSH key authentication.
- Verified installation media integrity with checksums against vendor lists.
- Diagnosed network, repository and redirect issues methodically and recorded root causes.

## Portfolio Evidence / Evidencia

Place redacted screenshots in `portfolio/screenshots/`: Datacenter summary, repositories (enterprise disabled / no-subscription enabled), ISO images, template in the tree, `LINUX01` running with IP, backup job.
