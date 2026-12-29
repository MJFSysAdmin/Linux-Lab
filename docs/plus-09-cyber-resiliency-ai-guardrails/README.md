# Plus 09: Enterprise IaC, Hybrid Networking, Cyber Resiliency & AI Guardrails (`TBD`)

> **Estado:** `TBD` (Blueprint & Architecture Design)  
> **Entorno Objetivo:** `K8S01` (`10.10.30.60` - k3s + Cilium CNI + Hubble + ArgoCD), `proxmox01` & `linux01.corp.marcelolab.local` (`n8n` SOAR)  
> **Estándares de Referencia:** NIST SP 800-34 (Contingency Planning), NIST CSF 2.0 (Recover), CIS Benchmarks, OWASP Top 10 for LLM Applications  

---

## 1. Objetivo y Alcance

Consolidar las capacidades de **gobierno de infraestructura enterprise y resiliencia operativa** en `Linux-Lab`, cerrando la brecha entre la operación híbrida tradicional y los estándares exigidos en posiciones de liderazgo de infraestructura y arquitectura cloud.

El módulo integra seis pilares técnicos sobre el laboratorio existente:
1. **Gobernanza IaC con Terraform & CI:** Aprovisionamiento declarativo con *remote state*, revisión por Pull Request y escaneo estático de seguridad (`checkov` / `tflint`).
2. **Conectividad Híbrida (VPN IPsec + BGP):** Interconexión cifrada sitio-a-sitio con enrutamiento dinámico y *failover* automático simulando enlace On-Premise ↔ Cloud.
3. **Backups Inmutables (WORM):** Almacenamiento S3 compatible con `Object Lock` (`Compliance Mode`) integrado con **Velero** en `K8S01`.
4. **Aislamiento y Clean-Room Recovery:** Contención eBPF con Cilium y restauración verificada en namespace aislado con medición real de **RTO** y **RPO**.
5. **Auditoría Continua de Cobertura DR:** Verificación automatizada de respaldos y recolección de evidencia vía `n8n` + Prometheus.
6. **Guardrails para IA Operativa:** Controles contra *Prompt Injection*, fuga de datos y *Excessive Agency* con aprobación humana (*Human-in-the-Loop*).

---

## 2. Arquitectura de Referencia

```mermaid
flowchart TB
    subgraph IAC["1. IaC & Hybrid Network Layer (proxmox01 / linux01)"]
        TF["Terraform + GitHub Actions CI\n(Remote State + Checkov Security Gate)"]
        NET["Hybrid Edge Gateways\n(StrongSwan IPsec VPN + FRR BGP Failover)"]
    end

    subgraph K8S01["2. Cluster K8S01 (10.10.30.60 - k3s + Cilium)"]
        PROD["Namespace: prod-cde\n(payment-api / Stateful Workloads)"]
        VELERO["Velero Controller\n(Scheduled & On-Demand Snapshots)"]
        QUAR["CiliumNetworkPolicy\n(Quarantine / Blast-Radius Isolation)"]
        CLEAN["Namespace: clean-room-recovery\n(Isolated Restore & Forensics)"]
        PROM["Prometheus + Hubble Metrics\n(Backup & BGP/DR Telemetry)"]
    end

    subgraph STORAGE["3. Immutable Backup Vault (linux01 / NAS)"]
        MINIO["MinIO S3 Storage\n(Versioning + Object Lock WORM)"]
    end

    subgraph SOAR["4. Automation & AI Guardrails (n8n)"]
        AUDIT["n8n DR & Drift Auditor\n(RPO Compliance & Coverage Check)"]
        GUARD["AI Guardrail Layer\n(PII Redaction + JSON Schema + RBAC)"]
        HITL["Telegram Approval Gate\n(Human-in-the-Loop)"]
    end

    TF -->|Provisioning & Drift Control| NET
    NET <-->|Encrypted BGP Tunnel| K8S01
    PROD -->|Backup PVC & Manifests| VELERO
    VELERO -->|S3 API + Object Lock| MINIO
    PROD -.->|Compromise / Incident| QUAR
    MINIO -->|Clean-Room Restore| CLEAN
    VELERO --> PROM
    PROM -->|Scrape Metrics| AUDIT
    AUDIT --> GUARD
    GUARD -->|Approval Required| HITL
```

---

## 3. Matriz de Controles y Métricas Objetivo (SLO / Governance)

| Pilar | Control Técnico | Stack en Laboratorio | Criterio de Aceptación / SLO |
| :--- | :--- | :--- | :--- |
| **IaC Governance** | Remote State & Static Security Gate | `Terraform` + `Checkov` / `tflint` en GitHub Actions | `0` recursos críticos sin escaneo previo al merge |
| **Hybrid BGP** | Dynamic Routing & Tunnel Failover | `StrongSwan IPsec` + `FRR BGP` (`proxmox01` ↔ `K8S01`) | Convergencia de ruta automática ante caída de enlace |
| **Immutable DR** | S3 Object Lock (`Compliance Mode`) | `Velero` + `MinIO` WORM Vault (`linux01`) | `0` snapshots modificables/eliminables; **RPO <= 15m** |
| **Clean-Room eBPF** | Blast-Radius Isolation & Forensics | `CiliumNetworkPolicy` + namespace `clean-room-recovery` | Aislamiento L3/L4/L7 en **< 2s**; **RTO <= 5m** |
| **AI Governance** | OWASP LLM01/02/05/06 & HITL Gate | Redacción PII/RFC1918 + JSON Schema + Telegram Gate | `0` acciones destructivas sin aprobación humana |
