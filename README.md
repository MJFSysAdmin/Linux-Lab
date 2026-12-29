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
| 06 | Automation | ✅ Complete — Ansible SOAR deployment playbook ([`deploy_n8n.yaml`](ansible/soar/deploy_n8n.yaml)) with Vault/idempotent `.env`, cron backups & `/healthz` check |
| 07 | Portfolio | ✅ Complete — Executive architecture summary, Grafana Zero-Trust dashboard & runbooks |
| **Plus 01–05** | **Network Segmentation, IAM, SIEM, ITSM & SOAR** | ✅ Complete — [pfSense](docs/plus-01-network-segmentation/README.md) (`FW01`), [Keycloak/Vault/Guacamole](docs/plus-02-iam-secrets/README.md) (`IAM01`), [Wazuh](docs/plus-03-siem-wazuh/README.md) (`SIEM01`), [GLPI + Kuma](docs/plus-04-itsm-and-ops/glpi-itsm.md) (`LINUX01`), [SOAR n8n](docs/plus-05-soar-tip-ai/README.md) |
| **Plus 06** | **Hardening, S3 WORM Backups & DR Drill** | ✅ Complete — [CIS + LAPS + gMSA (33%→42%)](docs/plus-06-infra-hardening/README.md), [WORM & Backrest](docs/plus-06-infra-hardening/06-immutable-worm-backups.md) (`BACKUP01`), [DR Drill (`RTO: 89s` / `RPO: 24h`)](docs/plus-06-infra-hardening/07-disaster-recovery-drill.md) |
| **Plus 07** | **SRE, CloudSec & GitOps Engineering** | ✅ Complete — [k3s](docs/plus-07-sre-platform/README.md) (`K8S01`), Prometheus/Grafana, [Cilium eBPF + Hubble + ArgoCD (`selfHeal`)](docs/lab-plus-cloudsec-governance.md), SLI/SLO, Alertmanager → `n8n` → `GLPI` & GitHub Actions CI |
| **Plus 08** | **Hybrid Cloud & Perimeter Security (Lab ++)** | ✅ Complete — [FortiGate NGFW (`FGT-LAB01`) ↔ AWS VPC (`172.31.0.0/16`)](docs/plus-08-hybrid-cloud/README.md) & [AWS LocalStack IaC](docs/lab-plus-aws.md) |
| **Lab ++** | **Hybrid Cloud (AWS) & FortiGate NGFW** | ✅ Complete — [FortiGate (`FGT-LAB01`) ↔ AWS VPC IPSec VPN & Closed-Loop Chaos Drill](docs/lab-plusplus-chaos-drill.md) (Zabbix → n8n → GLPI) |
| **Plus 09** | **Enterprise IaC, Hybrid Networking, Cyber Resiliency & AI Guardrails** | ✅ Complete — [Cyber Resiliency](docs/plus-09-cyber-resiliency/README.md), [Immutable DR](docs/lab-plus-immutable-dr.md) & [Runbook](docs/plus-09-operational-runbook-log.md) (`Terraform` IaC, `Velero v1.15.0` GitOps + `MinIO` Object Lock `COMPLIANCE`) |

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
  linux/dr-restore-iam01.sh        # Automated Bare-VM DR restore (RTO: 89s)
  linux/dr-restore-iam01.sh        # Automated Bare-VM DR restore (RTO: 89s)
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

| Phase 1 — Core Infrastructure & Monitoring (Stages 01–05) | Phase 2 — Lab Plus: Zero-Trust SOC, SOAR & DR (Plus 01–06) |
| :---: | :---: |
| ![Enterprise Homelab Architecture — Phase 1](docs/assets/enterprise-homelab-phase1-linkedin.jpg) | ![Enterprise Homelab Architecture — Lab Plus](docs/assets/enterprise-homelab-phase2-plus.png) |

| Phase 3 — Lab Plus: Cloud-Native SRE, Zero-Trust CNI & GitOps (Plus 07) |
| :---: |
| **CLOUD-NATIVE & GITOPS ARCHITECTURE** <br> `PLUS 07: K3S (K8S01) • CILIUM EBPF • ARGOCD SELF-HEAL` |
| ![Cloud-Native & GitOps Architecture](docs/assets/enterprise-homelab-phase3-cloudnative.png) |
| ✅ **Status:** Operational (`default-deny-all` enforced in `prod-cde`, ArgoCD `selfHeal: true`, Stage 06 `deploy_n8n.yaml` hardened) · [Runbook](docs/k8s-troubleshooting-runbook.md) |

| Phase 3 — Lab Plus: Hybrid Cloud & IPSec VPN (Plus 07–08) |
| :---: |
| **HYBRID CLOUD NETWORK TOPOLOGY** <br> `PLUS 08: FORTIGATE FGT-LAB01 ↔ AWS VPC (172.31.0.0/16)` |
| ![Hybrid Cloud Network Topology](docs/plus-08-hybrid-cloud/network-topology.png) |
| ✅ **Status:** Operational (`IKEv1/ESP` Tunnel `UP`, `selectors 1/1`, `0% packet loss` `10.10.30.30` ↔ `172.31.0.1`) · [Architecture & Routing Doc](docs/plus-08-hybrid-cloud/arquitectura_y_topolog_a_de_red_lan_lab_fortigate_aws_vpc.md) |

### Lab Plus++ — Closed-Loop Incident Response & Chaos Engineering (VPN Failover)

- **Runbook & Execution Evidence:** [docs/lab-plusplus-chaos-drill.md](docs/lab-plusplus-chaos-drill.md)
- **Video Demo (Narrated & Subtitled):** [English (`en-US`)](docs/assets/vpn-chaos-drill-demo-EN.mp4) · [Español (`es-AR`)](docs/assets/vpn-chaos-drill-demo-ES.mp4)
- **Closed-Loop Flow:** `FortiGate (FGT-LAB01)` ──[`SNMPv2`]──▶ `Zabbix 7.0 (MON01)` ──[`Webhook (svc_n8n)`]──▶ `n8n SOAR + AI Triage` ──[`REST API`]──▶ `GLPI ITSM`
- **Validated Metrics:** End-to-end automated triage in **4.3s**, decoupled local service account (`svc_n8n`), and auto-created GLPI tickets (**#160 / #161**) with MITRE ATT&CK & remediation context.

| Phase 3 — Lab Plus: Cyber Resiliency & Immutable DR (Plus 09) |
| :---: |
| **IMMUTABLE DISASTER RECOVERY & RANSOMWARE RESILIENCY** <br> `PLUS 09: VELERO V1.15.0 • ARGOCD GITOPS • MINIO S3 OBJECT LOCK (WORM COMPLIANCE)` |
| ![Immutable DR Architecture](docs/assets/plus-09-velero-minio-worm-flow.png) |
| ✅ **Status:** Operational (`COMPLIANCE` 30d verified on `LINUX01` `192.168.0.51:9000`, `smoke-test-worm-01` root deletion blocked) · [Landing](docs/plus-09-cyber-resiliency/README.md) · [Guide](docs/lab-plus-immutable-dr.md) · [Runbook](docs/plus-09-operational-runbook-log.md) |

## 📖 Documentación de Referencia Rápida

### Diccionarios & Glosarios Técnicos
- **[Diccionario Técnico — Español (`glosario-tecnico.md`)](docs/00-Overview/glosario-tecnico.md)** — Nomenclatura de arquitectura, automatización, seguridad, Kubernetes y DR inmutable (Secciones 1–11).
- **[Technical Glossary — English (`glosario-tecnico-en.md`)](docs/00-Overview/glosario-tecnico-en.md)** — English mirror covering virtualization, SIEM, Kubernetes, GitOps, and WORM Object Lock (Sections 1–11).

### Guías de Arquitectura & Implementación (`Lab Plus` & `Lab Plus++`)
- **[Lab Plus — AWS Hybrid Cloud (`lab-plus-aws.md`)](docs/lab-plus-aws.md)** — Mapa de servicios AWS (`VPC`, `IAM`, `EC2`, `S3`, `CloudWatch`, `SNS/SQS`, `Lambda`, `DynamoDB`, `API Gateway`) bajo controles FinOps y Zero-Trust.
- **[Lab Plus — SRE, GitOps & Auto-remediación (`lab-plus-sre.md`)](docs/lab-plus-sre.md)** — Despliegue declarativo en `K8S01` (`ArgoCD`), observabilidad SLIs/SLOs, auto-remediación (`n8n` + `Ansible`) y [plantilla de Postmortem Blameless](sre/postmortems/TEMPLATE-blameless-postmortem.md).
- **[Lab Plus — CloudSec & Governance (`lab-plus-cloudsec-governance.md`)](docs/lab-plus-cloudsec-governance.md)** — Policy-as-Code (`OPA/Rego` + `Conftest` en [policy/security_guardrails.rego](policy/security_guardrails.rego)), Threat Modeling **STRIDE** y registros de decisión ([ADR-001](docs/adr/ADR-001-ipsec-vault-integration.md)).
- **[Lab Plus — Immutable DR & Ransomware Resiliency (`lab-plus-immutable-dr.md`)](docs/lab-plus-immutable-dr.md)** — Respaldo inmutable de `K8S01` hacia `LINUX01` (`Velero v1.15.0` GitOps + `MinIO` Object Lock `COMPLIANCE` 30 días).
- **[Lab Plus++ — Chaos Drill: VPN Failover (`lab-plusplus-chaos-drill.md`)](docs/lab-plusplus-chaos-drill.md)** — Caída controlada de túnel IPsec AWS, detección SNMP en Zabbix, triaje IA en `n8n` (`4.3s`) y ticket automático en GLPI.

### Runbooks Operativos & Observabilidad
- **[Plus 09 — Cyber Resiliency & Immutable DR (`plus-09-cyber-resiliency/README.md`)](docs/plus-09-cyber-resiliency/README.md)** — Índice del módulo (`Workstation ↔ K8S01 ↔ LINUX01`), [Blueprint completo](docs/plus-09-cyber-resiliency-immutable-dr-ai-guardrails.md) y [Bitácora operativa WORM](docs/plus-09-operational-runbook-log.md).
- **[Grafana Zero-Trust & SRE Observability (`grafana-zero-trust-observability-runbook.md`)](docs/grafana-zero-trust-observability-runbook.md)** — Dashboard JSON y aprovisionamiento declarativo via ConfigMap en `K8S01`.
- **[K3s & GitOps Troubleshooting Runbook (`k8s-troubleshooting-runbook.md`)](docs/k8s-troubleshooting-runbook.md)** — Metodología descendente (*Top-Down*) de 4 capas para diagnosticar `Pending`/`Evicted`, presión de recursos y CNI Cilium.
- **[Tuning y Hardening de SIEM (`siem-tuning-and-hardening.md`)](docs/plus-03-siem-wazuh/siem-tuning-and-hardening.md)** — Configuración centralizada de `agent.conf`, despliegue de Sysmon v15.3 y validación E2E en `SIEM01`.
