# Lab Plus CloudSec & Governance: Policy-as-Code, STRIDE y ADRs

> **Origen del módulo:** Brechas técnicas detectadas en búsquedas de arquitectura y seguridad en la nube (*Cloud Security* / *Gobierno de Arquitectura*).  
> **Objetivo:** Incorporar práctica real en validación preventiva de configuraciones (*Guardrails*), modelado formal de amenazas y trazabilidad de decisiones arquitectónicas sobre la topología híbrida existente (`Proxmox` / `FGT-LAB01` $\leftrightarrow$ `AWS-SIM01`).

---

## 1. Policy-as-Code & Guardrails (`OPA / Rego` + `Conftest`)

En entornos modernos de Cloud Security y DevSecOps, las políticas de seguridad no se auditan únicamente después del despliegue; se codifican como reglas automáticas (*Policy-as-Code*) que bloquean cambios inseguros directamente en el pipeline de CI/CD antes de llegar a producción.

### Conceptos Clave
* **Open Policy Agent (OPA):** Motor de políticas de propósito general que desacopla la toma de decisiones de seguridad del código de la aplicación o infraestructura.
* **Rego:** Lenguaje declarativo de OPA diseñado para consultar y validar estructuras de datos jerárquicas (JSON, YAML, HCL de Terraform).
* **Conftest:** Herramienta CLI que ejecuta políticas Rego sobre archivos de configuración estáticos (`docker-compose.yml`, manifiestos de Kubernetes, archivos `.tf`) dentro de GitHub Actions.

### Laboratorio Práctico: Guardrails en GitHub Actions
Validar automáticamente los manifiestos de despliegue de `aws-internal-app` antes de aplicar cambios en `AWS-SIM01` usando `policy/security_guardrails.rego` y `conftest test docker-compose.yml -p policy/`.

---

## 2. Threat Modeling Estructurado (`STRIDE`)

El modelado de amenazas permite identificar vectores de ataque en el diseño antes de que ocurra un incidente, evaluando cada componente y flujo de datos bajo seis categorías (**S**poofing, **T**ampering, **R**epudiation, **I**nformation Disclosure, **D**enial of Service, **E**levation of Privilege).

### Matriz STRIDE Aplicada: Túnel Híbrido `FGT-LAB01` $\leftrightarrow$ `AWS-SIM01`

| Componente / Flujo | Categoría STRIDE | Amenaza Identificada | Mitigación Implementada / Planificada |
| :--- | :--- | :--- | :--- |
| **Túnel IPSec Site-to-Site** (`FGT-LAB01` $\leftrightarrow$ `AWS-SIM01`) | **Tampering / Spoofing** | Interceptación o suplantación del extremo VPN en tránsito por Internet. | Cifrado fuerte (AES-256 / SHA-256), PSK robusta almacenada en **HashiCorp Vault** y validación de identidad por IP/Peer ID. |
| **Tráfico interno hacia `aws-internal-app`** (`172.31.1.10:8080`) | **Elevation of Privilege** | Movimiento lateral hacia administración SSH (`TCP/22`) desde la red on-premise. | Políticas de firewall restrictivas en `FGT-LAB01` y *Security Groups* permitiendo únicamente `ICMP` y `TCP/8080`. |
| **Automatización SOAR / Triaje IA** (`svc_n8n` $\rightarrow$ `GLPI` / `FortiGate`) | **Elevation of Privilege / Tampering** | Compromiso del webhook o alucinación de IA ejecutando bloqueos destructivos masivos. | Cuenta de servicio desacoplada (`svc_n8n`) con principio de mínimo privilegio + compuerta *Human-in-the-Loop* para cambios críticos. |
| **Logs de Seguridad y Auditoría** (`Wazuh` / `Zabbix`) | **Repudiation** | Borrado o alteración de evidencia local tras un compromiso en `AWS-SIM01`. | Envío centralizado en tiempo real hacia el servidor Wazuh/SIEM en Proxmox con retención e integridad verificada. |

---

## 3. Architecture Decision Records (`ADRs`)

Un **ADR** es un documento breve e inmutable que registra una decisión arquitectónica relevante, su contexto operativo, las alternativas evaluadas y sus consecuencias técnicas. Ver línea base en [ADR-001-ipsec-vault-integration.md](adr/ADR-001-ipsec-vault-integration.md).

---

## Checklist de Implementación en `MJFSysAdmin/Linux-Lab`

### 4.1 Red Interna k8s01 (eBPF)
```mermaid
flowchart TB
FGT[FGT-LAB01 10.10.30.254]
MON[MON01/SEC01 10.10.30.x]
AWS[AWS VPC 172.31.0.0/16]
NP[k8s01 NodePort :30080]
ATT[attacker non-cde ID:41558]
SVC[payment-api 10.43.242.66:8080]
POD[payment-api prod-cde ID:22920]
MON-->NP-->SVC-->POD
ATT x--x|DROPPED eBPF|SVC
POD-->|SNAT 10.10.30.60|FGT<-->|IPSec|AWS
```

## Fase 3: GitOps & Self-Healing con ArgoCD

- **Application:** `k8s01-security` (`MJFSysAdmin/Linux-Lab`, ruta `gitops/k8s01`, `recurse: true`)

## Fase 3: GitOps & Self-Healing con ArgoCD

- **Application:** `k8s01-security` (`MJFSysAdmin/Linux-Lab`, ruta `gitops/k8s01`, `recurse: true`)
- **Prueba de Self-Healing:** Eliminación manual de `netpol/default-deny-all` en `prod-cde`; ArgoCD detectó el drift y la recreó automáticamente (`Synced` / `Healthy`).

## Fase 3: GitOps & Self-Healing con ArgoCD

### Arquitectura y Configuración
* **Control Plane GitOps:** ArgoCD desplegado en el namespace `argocd` sobre `k8s01` (`10.10.30.60`), optimizado para homelab escalando a 0 réplicas los componentes no requeridos (`argocd-dex-server`, `argocd-notifications-controller`, `argocd-applicationset-controller`).
* **Application Declarativa:** `k8s01-security` monitoreando `https://github.com/MJFSysAdmin/Linux-Lab.git` (rama `main`, ruta `gitops/k8s01` con `directory.recurse: true`).
* **Política de Reconciliación:** Sincronización automática (`automated`) con `prune: true` (elimina recursos huérfanos) y `selfHeal: true` (revierte cambios manuales no autorizados).

### Hardening y Resiliencia del Nodo (`k8s01`)
* **Capacidad Física:** Memoria RAM ampliada de `8 GiB` a `12 GiB` en Proxmox (`proxmox01`) para evitar episodios de `MemoryPressure` bajo carga simultánea de K3s, Cilium, Hubble, Prometheus y ArgoCD.
* **Umbrales de Eyección (Kubelet):** Ajuste de `eviction-hard=imagefs.available<2%,nodefs.available<2%` en `/etc/rancher/k3s/config.yaml` para evitar falsos positivos de `DiskPressure` sobre almacenamiento efímero.

### Validación de Self-Healing (Chaos Drift Test)
1. **Estado inicial:** `NetworkPolicy/default-deny-all` y `NetworkPolicy/allow-dns-egress` activas en `prod-cde` (`Synced` / `Healthy`).
2. **Inyección de drift:** Eliminación manual de la política (`kubectl delete netpol default-deny-all -n prod-cde`).
3. **Remediación automática:** En menos de 15 segundos, `argocd-application-controller` detectó la desviación respecto al manifiesto `gitops/k8s01/security/default-deny-cde.yaml` y recreó el objeto automáticamente, restaurando el estado `Synced` y `Healthy`.
