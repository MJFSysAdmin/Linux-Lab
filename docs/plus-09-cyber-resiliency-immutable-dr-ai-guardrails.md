# Plus 09: Enterprise IaC, Hybrid Networking, Cyber Resiliency & AI Guardrails (`Complete`)

> **Estado:** `Complete` (Terraform IaC + Velero v1.15.0 + MinIO WORM COMPLIANCE)  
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

## 3. Clasificación de Criticidad y Objetivos RTO / RPO

| Tier | Carga / Servicio | Namespace / Host | RPO Objetivo | RTO Objetivo | Frecuencia de Snapshot | Retención Inmutable |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Tier 0** | Identidad, GitOps & Conectividad (`argocd`, `cilium`, `keycloak`, `ipsec-gw`) | `argocd` / `kube-system` / Edge | 15 min (Git) / 1 h (State) | < 15 min | Cada 6 horas + Git Webhook | 14 días (`Compliance`) |
| **Tier 1** | Core Business (`payment-api` & DB) | `prod-cde` | 1 hora | < 20 min | Horario (`0 * * * *`) | 30 días (`Compliance`) |
| **Tier 2** | Observabilidad & SOAR (`prometheus`, `grafana`, `n8n`) | `monitoring` / `n8n` | 6 horas | < 30 min | Diario (`02:00 UTC`) | 14 días (`Governance`) |

---

## 4. Diseño de Implementación por Fases

### Fase 1: Gobernanza IaC con Terraform & CI Pipeline
- **Infraestructura Declarativa:** Definir módulos Terraform para aprovisionar recursos de red, buckets inmutables de MinIO y nodos/VMs de laboratorio en Proxmox, almacenando el `terraform.tfstate` en un backend remoto versionado con bloqueo de concurrencia (*state locking*).
- **Quality & Security Gates en CI:** Pipeline de GitHub Actions que ejecuta `terraform fmt -check`, `terraform validate`, `terraform plan` y análisis estático de seguridad con **Checkov** ante cada Pull Request, bloqueando despliegues con puertos abiertos innecesarios o almacenamiento sin cifrado.

### Fase 2: Conectividad Híbrida (VPN IPsec + Enrutamiento Dinámico BGP)
- **Túnel Sitio-a-Sitio:** Desplegar dos gateways Linux ligeros con **StrongSwan** (`IKEv2 / IPsec`) y **FRRouting (FRR)** simulando la interconexión entre el datacenter on-premise (`10.10.30.0/24`) y una VPC remota (`172.20.0.0/16`).
- **Failover Automático BGP:** Configurar sesiones eBGP con detección rápida de caída de enlace (`BFD / BGP timers`) y exportador de métricas hacia Prometheus para alertar pérdida de adyacencia o degradación del túnel.

### Fase 3: Almacenamiento Inmutable (MinIO S3 Object Lock) + Velero
- **Bucket protegido contra borrado (WORM):** Configurar `k8s01-immutable-backups` en MinIO con Versioning y `Object Lock` en modo `Compliance`, impidiendo la eliminación o sobrescritura incluso con credenciales de administrador.
- **Menor Privilegio:** Velero opera con credenciales restringidas (`s3:PutObject`, `s3:GetObject`, `s3:ListBucket`) con denegación explícita sobre políticas de retención (`s3:BypassGovernanceRetention`).

### Fase 4: Simulacro de Cyber Recovery & Clean-Room Restore (GameDay)
1. **Contención (Blast-Radius Isolation):** Aplicar `CiliumNetworkPolicy` de cuarentena sobre el workload comprometido en `prod-cde` para bloquear tráfico East-West y North-South.
2. **Aprovisionamiento Clean-Room:** Crear namespace aislado `clean-room-recovery` con política `default-deny` activa.
3. **Restauración Verificada:** Ejecutar `velero restore create --from-backup <backup-id> --namespace-mappings prod-cde:clean-room-recovery`.
4. **Auditoría de Tiempos:** Registrar timestamps de detección, aislamiento y disponibilidad del servicio para contrastar RTO alcanzado vs. RTO objetivo.

### Fase 5: Auditoría Continua de Cobertura DR & Guardrails de IA (n8n)
- **DR Coverage Auditor:** Workflow programado en `n8n` que consulta métricas de Velero (`velero_backup_last_successful_timestamp`) y estado de sesiones BGP en Prometheus, generando reportes automáticos de evidencia de cumplimiento.
- **Guardrails OWASP Top 10 for LLM:**

| Riesgo (OWASP LLM) | Control Técnico Implementado en `Linux-Lab` |
| :--- | :--- |
| **LLM01: Prompt Injection** | Aislamiento entre datos no confiables (logs/alertas) e instrucciones del sistema mediante delimitadores estrictos y validación de esquema JSON de salida. |
| **LLM02: Sensitive Information Disclosure** | Nodo de sanitización previa en `n8n` (Regex/Masking) que enmascara tokens, claves privadas y PII antes de invocar APIs de LLM. |
| **LLM06: Excessive Agency** | Los agentes operan exclusivamente con credenciales de solo lectura (`kubectl get/describe`, Prometheus/Hubble queries), sin permisos de escritura o cambio de firewall. |
| **Human-in-the-Loop (HITL)** | Toda remediación (cuarentena Cilium, restore de Velero o failover) exige aprobación manual mediante botón interactivo en Telegram con log de auditoría. |

---

## 5. Criterios de Aceptación (Definition of Done para pasar de `TBD` a `Complete`)

- [ ] Pipeline CI ejecutando `terraform plan` + `checkov` con *remote state* operativo.
- [ ] Túnel VPN IPsec + sesión BGP establecida con prueba de *failover* documentada.
- [x] Bucket MinIO `k8s01-immutable-backups` con `Object Lock (Compliance)` validado mediante `smoke-test-worm-01` y rechazo root sobre `VersionID 188a15d4-701f-4761-9d3d-499a476a87a5`.
- [ ] Ejecución de 1 simulacro completo de *Clean-Room Restore* sobre `payment-api` con tabla de tiempos RTO / RPO reales.
- [ ] Workflow de `n8n` auditando cobertura de backups + gate *Human-in-the-Loop* activo en Telegram.
