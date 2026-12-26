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
- [x] Agregar carpeta `policy/` con reglas Rego (`policy/security_guardrails.rego`).
- [x] Incorporar la matriz **STRIDE** en la documentación de `Linux-Lab`.
- [x] Crear carpeta `docs/adr/` e incluir `ADR-001-ipsec-vault-integration.md` como línea base de gobierno técnico.
- [ ] Integrar `conftest test` en el workflow de GitHub Actions (`.github/workflows/policy-check.yml`).
```

**Resumen de Flujos:**
1. **Ingress (Norte -> Sur):** Entra por 10.10.30.60:<NodePort>, Cilium aplica DNAT hacia ClusterIP (10.43.x.x) y Pod (10.42.x.x).
2. **Este-Oeste (Pod -> Pod):** Sin NetworkPolicy en prod-cde, Cilium bloquea el paquete (DROPPED) en el kernel y lo registra en Hubble.
3. **Egress (Sur -> Norte):** Al salir hacia Internet o AWS (172.31.0.0/16), Cilium hace SNAT ocultando 10.42.x.x tras 10.10.30.60.

### 4.6 Evidencia de Prueba de Segmentación PCI DSS (2026-12-26)
- **Cluster:** k8s01 (10.10.30.60, k3s v1.37.4+k3s1, Cilium CNI + Hubble eBPF).
- **Resultado:** Pod attacker (non-cde) resolvió DNS, pero el tráfico TCP SYN hacia payment-api (prod-cde:80) fue bloqueado en kernel:

```text
Dec 26 22:12:33.074: non-cde/attacker:46076 (ID:41558) <> prod-cde/payment-api-7bdf44b678-bgg2b:80 (ID:22920) policy-verdict:none INGRESS DENIED (TCP Flags: SYN)
Dec 26 22:12:33.074: non-cde/attacker:46076 (ID:41558) <> prod-cde/payment-api-7bdf44b678-bgg2b:80 (ID:22920) Policy denied DROPPED (TCP Flags: SYN)
```
```
