# Plus 06 (Deliverable D) — Full-Stack Disaster Recovery Drill & RTO/RPO Validation

> **Backup Source:** `BACKUP01` (`10.10.50.10`) — MinIO S3 Object Lock (`COMPLIANCE`, 7d WORM) + Restic Repo `82f1f12c`  
> **Recovery Target:** `DR-TARGET01` (`10.10.50.99`, clean Ubuntu VM on Storage VLAN `10.10.50.0/24`)  
> **Verified Snapshot:** `cd851e73` (`2026-12-20 02:57:44 UTC`, `3,603` files/dirs, `87.535 MiB`)

## 1. Objective / Objetivo
Validate bare-VM reconstruction of `IAM01` (`Keycloak 26.1`, `HashiCorp Vault 1.18`, `Apache Guacamole 1.5.5`, `PostgreSQL 16`, `Nginx 1.27 TLS`) onto a clean VM (`DR-TARGET01`) without disrupting production `IAM01`, measuring real **RTO**, **RPO**, and transactional dump integrity.

## 2. Measured RTO & RPO Metrics

| Phase | Action Executed | Elapsed |
| :--- | :--- | :---: |
| **Phase 1: Base OS & TLS Trust** | Docker Engine + Restic + MinIO CA import on clean VM | **29 s** |
| **Phase 2: WORM Vault Restore** | AES-256 download & decryption of snapshot `cd851e73` (`87.5 MiB`) | **1 s** |
| **Phase 3: DB & App Recovery** | Image pulls (6 images), PostgreSQL 16 SQL restores & 7 containers up | **59 s** |
| **Net Technical RTO** | Pure automated execution time (excluding manual DNS fix) | **1 min 29 s (89 s)** |
| **Total End-to-End RTO** | Including live Netplan DNS diagnosis and remediation | **9 min 18 s (558 s)** |
| **RPO** | Maximum data window under daily `systemd` WORM schedule | **24 h (0 loss in snapshot)** |

## 3. End-to-End Validation & Live RCA
- **Keycloak (`https://sso.corp.marcelolab.local`):** Realm `marcelolab-corp` and OIDC clients (`guacamole-bastion`, `glpi-itsm`) restored intact.
- **Apache Guacamole (`https://bastion.corp.marcelolab.local`):** OIDC login verified (`adm-marcef`) with full session history from `guacamole_db`.
- **HashiCorp Vault (`https://vault.corp.marcelolab.local`):** `/v1/sys/health` verified (`HTTP 503` — *Initialized + Sealed*), confirming intact encrypted `./vault/data` volume.
- **RCA — Netplan DNS:** Cloned template `9000` retained `192.168.0.1` in `50-cloud-init.yaml`; fixed persistently to `10.10.10.10` (`DC01`).
- **RCA — JGroups Singleton:** Keycloak Infinispan timed out joining old node `IAM01` (`20s`) and cleanly promoted itself to singleton leader.
- **Automated Runbook:** [`scripts/linux/dr-restore-iam01.sh`](../../scripts/linux/dr-restore-iam01.sh)
