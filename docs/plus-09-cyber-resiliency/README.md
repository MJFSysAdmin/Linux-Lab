# Plus 09 — Cyber Resiliency, Immutable DR & AI Guardrails

> **Estado:** `Complete` · **Plataforma:** `K8S01` (k3s + ArgoCD + Velero `v1.15.0`) + `LINUX01` (`192.168.0.51:9000` MinIO S3 WORM)

![Flujo End-to-End Velero + MinIO WORM](../assets/plus-09-velero-minio-worm-flow.png)

- **Blueprint & Arquitectura:** [`docs/plus-09-cyber-resiliency-immutable-dr-ai-guardrails.md`](../plus-09-cyber-resiliency-immutable-dr-ai-guardrails.md)
- **Guía Práctica & Evidencia E2E (`lab-plus`):** [`docs/lab-plus-immutable-dr.md`](../lab-plus-immutable-dr.md)
- **Bitácora Operativa:** [`docs/plus-09-operational-runbook-log.md`](../plus-09-operational-runbook-log.md)
- **Manifiesto ArgoCD:** [`kubernetes/dr-resiliency/argocd-velero-application.yaml`](../../kubernetes/dr-resiliency/argocd-velero-application.yaml)
