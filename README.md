# Linux-Lab — Enterprise IT Operations Lab

**Author:** Marcelo Ferrari · Senior IT Operations & Service Delivery Leader
**Platform:** Proxmox VE 9.3.1 on Dell Pro Max (AMD Ryzen, 16 threads, 64 GB RAM)

> 🇬🇧 A virtualized enterprise IT operations lab built and documented like a client engagement.
> 🇪🇸 Laboratorio virtualizado de operaciones IT empresariales, construido y documentado como un proyecto para un cliente.

## Objective / Objetivo

Simulate a medium-to-large corporate environment to practice and demonstrate: Active Directory, endpoint management (Intune/Entra ID), PowerShell automation, monitoring (Zabbix/Grafana), vulnerability management (OpenVAS/Greenbone), ITSM (GLPI) and documentation (BookStack).

## Status / Estado

| Stage | Topic | Status |
|---|---|---|
| 01 | Proxmox foundation (Linux scope) | ✅ Complete — Windows template moved to Stage 02 |
| 02 | Identity (AD, DNS, DHCP, GPO) | ✅ Complete |
| 03 | Endpoint management | ✅ Complete — `MF000001` & `MF000002` WinRM & GPO verified |
| 04 | Monitoring | ✅ Complete — Zabbix 7.0.32 (`MON01`), WinRM agents & multi-subnet auto-discovery |
| 05 | Security / vulnerability management | 🔄 In Progress — `SEC01` (OpenVAS / Greenbone) provisioning |
| 06 | Automation | ⚪ Planned |
| 07 | Portfolio | ⚪ Planned |

## Repository layout / Estructura

```
docs/
  00-Overview/LAB_MASTER_PLAN.md
  01-Infrastructure/
    Stage-01-Proxmox.md          # main document (EN/ES)
    Troubleshooting-Log.md       # incidents and fixes
scripts/
  proxmox/pve-create-vm.sh         # interactive VM builder (flagship)
  proxmox/01-laptop-lid-ignore.sh
  proxmox/README.md
  windows/                         # AD structure, GPOs, DHCP (PowerShell)
  linux/install-docker-ubuntu.sh   # Docker Engine from the official apt repo
  templates/prepare-linux-template.sh
services/
  vaultwarden/                     # password manager: Docker + Caddy + backup script
portfolio/screenshots/           # redact before committing
```

## Security notes / Notas de seguridad

- No passwords, private keys or tokens are stored in this repo.
- Only the **public** SSH key is ever shared; the private key stays on the admin workstation.
- Screenshots must be reviewed for credentials and Cloud-Init fields before committing.
