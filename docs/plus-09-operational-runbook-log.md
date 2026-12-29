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
