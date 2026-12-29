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
- **Evidencia WORM inicial (IaC):** `worm-check.txt` (`cc28d2b6-1a56-40ee-aea1-28ddaf460e71`) rechazó `DELETE` con `400 InvalidRequest` (*Object is WORM protected and cannot be overwritten*).

## Despliegue GitOps de Velero & Validación E2E — 2026-12-29

- **Orquestación ArgoCD (`K8S01`):** `Application/velero` (`Synced / Healthy`) desplegando Helm chart `vmware-tanzu/velero` `8.1.0` (`velero:v1.15.0` + `velero-plugin-for-aws:v1.11.0`) y manifiestos declarativos desde `kubernetes/dr-resiliency/` (respaldada en `kubernetes/dr-resiliency/argocd-velero-application.yaml`).
- **Workaround de CRDs en Chart `8.1.0`:** Los CRDs core de Velero (`v1.15.0`) se aplicaron con `kubectl apply --server-side` y se fijó `upgradeCRDs: false` en `valuesObject` para evitar el hook `velero-upgrade-crds` (`docker.io/bitnami/kubectl:1.37` inexistente / URLs de CRDs obsoletas).
- **Salud de componentes (`namespace: velero`):** `deployment/velero` (`1/1 Running`), `daemonset/node-agent` (`1/1 Running`), `BackupStorageLocation/minio-worm-vault` (`Available`, `DEFAULT: true`, prefijo `k8s01-cluster`) y schedules `tier0-control-plane-6h` (`0 */6 * * *`) + `tier1-prod-cde-hourly` (`0 * * * *`) activos.
- **Smoke Test Backup (`smoke-test-worm-01`):** Completado (`Phase: Completed`, `Errors: 0`, expiración `2027-01-28T20:46:22Z`). Artefactos verificados en `k8s01-immutable-backups/k8s01-cluster/backups/smoke-test-worm-01/` (`velero-backup.json` + `.tar.gz`).
- **Prueba de Inmutabilidad WORM (`COMPLIANCE`):** `mc retention info` confirmó `Mode: COMPLIANCE, expiring in 29 days`. El intento de borrado directo con `MINIO_ROOT_USER` sobre el `versionId` real `188a15d4-701f-4761-9d3d-499a476a87a5` fue bloqueado por MinIO (`Object ... is WORM protected and cannot be overwritten`).

## Lessons Learned — Plus-09

- **Endpoint drift:** `10.10.30.20:9000` como default colgaba llamadas de IaC; el túnel a `127.0.0.1:9000` hacia `192.168.0.51` destrabó el ciclo.
- **Compatibilidad MinIO + AWS provider v6.75.0:** evitar `PutBucketEncryption` sin KMS y `PutPublicAccessBlock` en este lab.
- **Velero Helm `8.1.0` + ArgoCD:** deshabilitar `upgradeCRDs: false` tras instalar los CRDs vía `--server-side` evita hooks colgados por tags `bitnami/kubectl` retirados y asegura reconciliación limpia con `selfHeal`.
- **Verificación WORM sin CLI local:** Python con firma SigV4 o `docker exec` sobre el contenedor de MinIO en `LINUX01` permite auditar retención y versionado sin instalar dependencias extra en el clúster.
