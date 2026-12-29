# Plus 09 — Cyber Resiliency, Immutable DR & AI Guardrails

> **Estado:** `Complete` · **Plataforma:** `K8S01` (k3s + ArgoCD + Velero `v1.15.0`) + `LINUX01` (`192.168.0.51:9000` MinIO S3 WORM)

![Flujo End-to-End Velero + MinIO WORM](../assets/plus-09-velero-minio-worm-flow.png)

- **Blueprint & Arquitectura:** [`docs/plus-09-cyber-resiliency-immutable-dr-ai-guardrails.md`](../plus-09-cyber-resiliency-immutable-dr-ai-guardrails.md)
- **Guía Práctica & Evidencia E2E (`lab-plus`):** [`docs/lab-plus-immutable-dr.md`](../lab-plus-immutable-dr.md)
- **Bitácora Operativa:** [`docs/plus-09-operational-runbook-log.md`](../plus-09-operational-runbook-log.md)
- **Manifiesto ArgoCD:** [`kubernetes/dr-resiliency/argocd-velero-application.yaml`](../../kubernetes/dr-resiliency/argocd-velero-application.yaml)

---

## Technical Glossary (EN) / Glosario Técnico (ES)

### 1. Immutable Storage & Cyber Resiliency (MinIO / S3)
- **WORM (*Write Once, Read Many*):** Storage model where written data cannot be altered or deleted during its retention window, preventing ransomware tampering. / *Modelo de almacenamiento donde un dato escrito no puede modificarse ni eliminarse durante su ventana de retención.*
- **S3 Object Lock (`COMPLIANCE` Mode):** Enforces version-level immutability on `k8s01-immutable-backups` (30 days) where not even `MINIO_ROOT_USER` can purge or overwrite protected objects (`VersionID 188a15d4-701f-4761-9d3d-499a476a87a5`). / *Bloqueo inmutable a nivel de versión donde ni siquiera el usuario root del almacenamiento puede borrar o sobrescribir artefactos protegidos.*
- **Delete Marker:** S3 versioning marker created on standard `DELETE` requests that hides an object from default listings while preserving the locked version underneath. / *Marcador superficial generado al borrar sin `VersionID` que oculta el archivo sin destruir la versión protegida.*

### 2. Backup, DR & Continuity (Velero `v1.15.0`)
- **BSL (*BackupStorageLocation*):** Custom resource (`minio-worm-vault`) binding Velero on `K8S01` to MinIO on `LINUX01` (`192.168.0.51:9000`, prefix `k8s01-cluster`). / *Recurso que vincula Velero en `K8S01` con el vault MinIO en `LINUX01`.*
- **Node Agent (`DaemonSet`):** Pod-level filesystem backup agent running across cluster nodes. / *Agente por nodo encargado de respaldar volúmenes montados a nivel de sistema de archivos.*
- **RPO / RTO:** Recovery Point Objective (`6h` Control Plane / `1h` Critical CDE workloads) and Recovery Time Objective targets. / *Objetivo de punto de recuperación (`6h` / `1h`) y tiempo objetivo de restauración.*
- **Clean-Room Restore:** Isolated recovery workflow (`CiliumNetworkPolicy` quarantine) to validate backup integrity before production cutover. / *Restauración en namespace aislado bajo cuarentena eBPF para auditar integridad antes de volver a producción.*

### 3. GitOps, Kubernetes & IaC (ArgoCD / Helm / Terraform)
- **Endpoint Drift Remediation:** Aligning Terraform S3 backend and BSL targets from stale `10.10.30.20:9000` to active `192.168.0.51:9000`. / *Corrección de desviación de red redirigiendo Terraform y Velero hacia `LINUX01`.*
- **Server-Side Apply & `upgradeCRDs: false`:** Installing Velero `v1.15.0` CRDs server-side and disabling Helm chart `8.1.0` upgrade hooks (`bitnami/kubectl:1.37`) so ArgoCD reconciles cleanly (`Synced / Healthy`). / *Instalación server-side de CRDs y desactivación del hook de Helm para lograr sincronización limpia en ArgoCD.*
- **OWASP LLM & HITL Guardrails:** Blueprint controls (`LLM01` Prompt Injection, `LLM02` PII/Token masking, `LLM06` least-privilege read-only agents, and Telegram Human-in-the-Loop approval gates). / *Controles de seguridad para flujos con IA y aprobación humana obligatoria (HITL) antes de ejecutar remediaciones.*
