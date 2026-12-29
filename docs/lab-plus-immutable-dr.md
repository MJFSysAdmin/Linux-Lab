# Lab Plus — Immutable Disaster Recovery & Ransomware Resiliency (Velero + MinIO WORM)

Implementación y validación E2E del respaldo inmutable de `K8S01` hacia `LINUX01` (`192.168.0.51:9000`) con Terraform IaC y ArgoCD GitOps.

## 1. Flujo (`marce-Latitude-5440 ↔ K8S01 ↔ LINUX01`)
- **Workstation (`marce-Latitude-5440`):** Terraform (`AWS v6.75.0`) vía túnel `127.0.0.1:9000 -> 192.168.0.51:9000` y GitOps (`MJFSysAdmin/Linux-Lab`).
- **Clúster (`K8S01`):** ArgoCD (`Synced/Healthy`) + Velero `v1.15.0` (`upgradeCRDs: false`) + `node-agent` (`1/1 Running`).
- **Vault S3 (`LINUX01` - `192.168.0.51:9000`):** MinIO bucket `k8s01-immutable-backups` con Object Lock `COMPLIANCE` (30 días).

## 2. Evidencia de Inmutabilidad WORM (`smoke-test-worm-01`)
- Backup `smoke-test-worm-01`: `Phase: Completed` (`Errors: 0`, expiración `2027-01-28T20:46:22Z`).
- Prueba destructiva con `MINIO_ROOT_USER` sobre `VersionID 188a15d4-701f-4761-9d3d-499a476a87a5` rechazada con `Object ... is WORM protected and cannot be overwritten`.
- Bitácora completa: [`docs/plus-09-operational-runbook-log.md`](plus-09-operational-runbook-log.md).
