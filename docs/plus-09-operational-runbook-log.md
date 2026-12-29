# Plus 09 — Operational Runbook & Execution Log

**Proyecto:** `MJFSysAdmin/Linux-Lab` | **Operador:** Marcelo Javier Ferrari
**Estándares:** NIST SP 800-34 / CSF 2.0 • CIS Benchmarks • OWASP Top 10 for LLMs

## Matriz de Progreso Operativo

| Fase | Componente | Código | Ejecución en Vivo | Estado |
| :--- | :--- | :---: | :---: | :--- |
| **Fase 1** | Terraform IaC + Checkov CI Gate | ✅ | ⏳ Pendiente `apply` | `In Progress` |
| **Fase 2** | Hybrid VPN IPsec + eBGP (FRR) | ✅ | ⏳ Pendiente despliegue | `In Progress` |
| **Fase 3** | MinIO WORM (Compliance) + Velero | ✅ | ⏳ Pendiente despliegue | `In Progress` |
| **Fase 4** | Clean-Room Recovery + eBPF Cilium | ⏳ | ⏳ Pendiente | `Pending` |
| **Fase 5** | AI Security Guardrails (OWASP LLM) | ⏳ | ⏳ Pendiente | `Pending` |

## Bitácora de Ejecución en Vivo

### [2026-12-29] — Capa Declarativa, CI y Learning Track
* **Fase 1:** `terraform/environments/lab/` + `.github/workflows/terraform-ci.yml` (`Checkov`).
* **Fase 2:** `networking/hybrid-ipsec-bgp/` (`StrongSwan` IKEv2 `vti0` + `FRR` eBGP `3/9s`).
* **Fase 3:** `kubernetes/dr-resiliency/` (`Velero` Tiers 0/1 + `MinIO` WORM Policy + script auditoría).
* **Learning Track:** Handbooks ilustrados `.docx` en `Learning/{Terraform,Hybrid-Networking,Immutable-DR-Velero}/`.

### Fase 3 & Fase 1 — MinIO WORM (`linux01`) + Terraform Apply + Velero (`K8S01`)
* **Comandos:** `curl -sI http://10.10.30.20:9000/minio/health/live` | `terraform apply` | `./verify-worm-immutability.sh`
* **Evidencia:** *(Pendiente de captura)*

### Fase 2 — IPsec Route-Based + eBGP Failover
* **Comandos:** `ipsec statusall` | `vtysh -c "show ip bgp summary"`
* **Evidencia:** *(Pendiente de captura)*

### Fase 4 & Fase 5 — Clean-Room Recovery & AI Guardrails
* **RPO medido:** `TBD` | **RTO medido:** `TBD`

## Registro de ejecución — 2026-12-29 (Commit `3c61a2b`)

- **Estado:** Operativo y verificado en `minio-worm-vault` (`LINUX01` / `192.168.0.51`), bucket `k8s01-immutable-backups`.
- **Transporte Terraform:** Backend S3 (`linux-lab-tfstate`, key `plus-09/terraform.tfstate`) y provider AWS `v6.75.0` apuntados vía túnel local a `http://127.0.0.1:9000` (el endpoint documentado `10.10.30.20:9000` no responde en la red actual).
- **Recursos gestionados en state:** `aws_s3_bucket.velero_immutable`, `aws_s3_bucket_versioning.velero_versioning` y `aws_s3_bucket_object_lock_configuration.velero_worm` (`COMPLIANCE`, `30` días).
- **Exclusiones intencionales por API de MinIO:** `velero_sse` (`501 NotImplemented` sin KMS) y `velero_pab` (`400 MalformedXML`) fuera de la aplicación activa.
- **Evidencia WORM:** `worm-check.txt` (`cc28d2b6-1a56-40ee-aea1-28ddaf460e71`) rechazó `DELETE` con `400 InvalidRequest` (*Object is WORM protected and cannot be overwritten*).

## Registro de ejecución — 2026-12-29 (Commit 3c61a2b)

- **Estado:** Operativo y verificado en `minio-worm-vault` (`LINUX01` / `192.168.0.51`), bucket `k8s01-immutable-backups`.
- **Transporte Terraform:** Backend S3 (`linux-lab-tfstate`, key `plus-09/terraform.tfstate`) y provider AWS `v6.75.0` apuntados vía túnel local a `http://127.0.0.1:9000` (`10.10.30.20:9000` sin respuesta en la red actual).
- **Recursos en state:** `aws_s3_bucket.velero_immutable`, `aws_s3_bucket_versioning.velero_versioning` y `aws_s3_bucket_object_lock_configuration.velero_worm` (`COMPLIANCE`, 30 días).
- **Exclusiones por API de MinIO:** `velero_sse` (`501 NotImplemented` sin KMS) y `velero_pab` (`400 MalformedXML`) fuera de la aplicación activa.
- **Evidencia WORM:** `worm-check.txt` (`cc28d2b6-1a56-40ee-aea1-28ddaf460e71`) rechazó `DELETE` con `400 InvalidRequest` (*Object is WORM protected and cannot be overwritten*).

## Lessons Learned — Plus-09

- **Endpoint drift:** `10.10.30.20:9000` como default colgaba llamadas de IaC; el túnel a `127.0.0.1:9000` hacia `192.168.0.51` destrabó el ciclo.
- **Compatibilidad MinIO + AWS provider v6.75.0:** evitar `PutBucketEncryption` sin KMS y `PutPublicAccessBlock` en este lab.
- **Ediciones HCL:** revisar siempre `diff` antes de `apply` para no perder `velero_worm` del state.
- **Verificación sin CLI:** Python con firma SigV4 cubrió la auditoría sin `aws`, `boto3` ni `minio/mc`.
- **Higiene de backend:** aislar `endpoints` de túnel antes de CI o multi-host.
