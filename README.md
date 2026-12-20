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
| 05 | Security / vulnerability management | ✅ Complete — `SEC01` OpenVAS (0 Critical/High), TLS 1.2+, HTTPS & RPC hardening |
| Plus | **Lab Plus — Open Source SOC & Ops Expansion** | 🟡 In Progress — ✅ pfSense (`FW01`), ✅ Keycloak, Vault & Guacamole OIDC Bastion (`IAM01`), ✅ CIS Hardening (33%→42%), ✅ Wazuh SIEM/EDR (`SIEM01` + Zabbix `MON01`), ✅ ITSM GLPI + AD, SSO Keycloak & Uptime Kuma (`LINUX01`), ✅ SOAR Wazuh → n8n → GLPI; Pending: Local AI ([Roadmap](docs/00-Overview/roadmap.md)) |
| 06 | Automation | 🟡 In Progress — Ansible SOAR deployment playbook (`deploy_n8n.yaml`) |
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

## Phase 01 Closing Summary / Cierre de Etapa 01

* **Full Closing Report & Architecture:** [docs/lab-phase-01-closing.md](docs/lab-phase-01-closing.md)
* **Stage 04/05 Hardening & Verification Log:** [docs/04-Monitoring-And-Hardening/stage-04-closing-summary.md](docs/04-Monitoring-And-Hardening/stage-04-closing-summary.md)
* **Lab Plus SOC Roadmap:** [docs/appendix-lab-plus.md](docs/appendix-lab-plus.md)

![Enterprise Homelab Architecture — Phase 1](docs/assets/enterprise-homelab-phase1-linkedin.jpg)

## 📖 Documentación de Referencia Rápida

* **[Diccionario Técnico (`glosario-tecnico.md`)](docs/00-Overview/glosario-tecnico.md)** — Nomenclatura, conceptos de arquitectura, automatización (Ansible), Split DNS, Sysmon/ETW y Wazuh/MITRE ATT&CK usados en el lab.
* **[Tuning y Hardening de SIEM (`siem-tuning-and-hardening.md`)](docs/plus-03-siem-wazuh/siem-tuning-and-hardening.md)** — Configuración centralizada de `agent.conf`, despliegue de Sysmon v15.3 y validación end-to-end en `SIEM01`.
* **[Technical Glossary — English (`glosario-tecnico-en.md`)](docs/00-Overview/glosario-tecnico-en.md)** — English mirror covering Proxmox, Ansible, Split DNS, Sysmon/ETW, Wazuh/MITRE ATT&CK, `pfSense`, `Zabbix`, and `HashiCorp Vault`.

- [x] **Plus 06 — Immutable WORM Backups & Centralized Console (`BACKUP01` / `LINUX01` / `IAM01`):** MinIO S3 Object Lock (`COMPLIANCE` 7d) + append-only IAM policy, client-side AES-256 Restic backups via `systemd` timers, pre-backup PostgreSQL `pg_dumpall` hooks, Backrest web console (`:9898`), and verified DR restore drills ([Architecture & Evidence](docs/plus-06-infra-hardening/06-immutable-worm-backups.md)).
