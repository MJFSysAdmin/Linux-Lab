# Apéndice: Lab Plus — Roadmap de Expansión de Ciberseguridad y SOC (Open Source vs. Commercial)

Este apéndice consolida las principales herramientas **Free / Open Source** equivalentes a plataformas comerciales de seguridad empresarial y operaciones SOC, definiendo cómo escalar el entorno **`corp.marcelolab.local`** sobre **`proxmox01`** (`192.168.0.50`) a partir de la base actual de monitoreo con **Zabbix (`MON01`)** y gestión de vulnerabilidades con **OpenVAS (`SEC01`)**.

---

## 1. Matriz Consolidada: Herramientas Comerciales vs. Alternativas Open Source / Free

| Dominio | Soluciones Comerciales | Alternativas Open Source / Free | Rol Técnico Principal |
| :--- | :--- | :--- | :--- |
| **SIEM & Log Management** | Microsoft Sentinel, Splunk | **Elastic Security, Wazuh, Graylog** | Recolección, normalización y correlación centralizada de logs y eventos de seguridad. |
| **EDR** | SentinelOne | **OpenEDR** | Telemetría de procesos, detección por comportamiento y respuesta en endpoints. |
| **Firewall Perimetral** | Check Point | **pfSense** | Filtrado de tráfico, segmentación VLAN, VPN IPsec/WireGuard e IDS/IPS. |
| **Identity & SSO** | Okta | **Keycloak** | Proveedor de identidad (IdP), Single Sign-On (OIDC/SAML) y federación con Active Directory. |
| **Secrets & PAM** | CyberArk | **HashiCorp Vault** | Gestión dinámica de secretos, rotación de credenciales y cifrado como servicio. |
| **Container Security** | Snyk | **Aqua Trivy** | Escaneo de vulnerabilidades (CVE) y malas configuraciones en imágenes y contenedores. |
| **Web App Testing (DAST)** | Burp Suite Professional | **OWASP ZAP** | Proxy de intercepción y análisis dinámico de seguridad en aplicaciones web. |
| **Reverse Engineering** | IDA Pro | **Ghidra** | Desensamblado, decompilación y análisis estático profundo de binarios. |
| **Threat & Sandbox Analysis** | Joe Security, CrowdStrike | **VirusTotal, ANY.RUN** | Análisis dinámico en sandbox y reputación de archivos sospechosos, URLs, IPs y dominios. |
| **Digital Forensics** | Magnet AXIOM | **Autopsy** | Análisis forense de imágenes de disco, recuperación de artefactos y líneas de tiempo. |
| **Threat Intelligence (TIP)** | Palo Alto Networks, CrowdStrike | **MISP, OpenCTI** | Ingesta, correlación y compartición de indicadores de compromiso (IoCs) y feeds de amenazas. |
| **SOAR (Automation & Orchestration)** | Cortex XSOAR, Splunk SOAR | **Shuffle, n8n** | Automatización de playbooks de respuesta y orquestación entre herramientas de seguridad. |
| **Incident & Case Management** | ServiceNow, Jira | **TheHive, Zammad** | Gestión estructurada de alertas, investigación de casos y seguimiento de incidentes. |
| **Metrics, Alerting & Dashboards** | PagerDuty, Slack | **Prometheus, Grafana** | Visualización de métricas operativas/SOC y enrutamiento de alertas multicanal. |
| **LLM & AI Agents Integration** | ChatGPT, Gemini | **Llama 3 (vía Ollama), OpenAI (vía API)** | Asistentes locales o por API para triaje de alertas, resumen de reportes y soporte a decisiones. |

---

## 2. Propuesta de Integración Escalonada en `corp.marcelolab.local`

Para optimizar el consumo de RAM y CPU en **`proxmox01`**, la expansión del laboratorio se organiza en cuatro fases progresivas:

### Fase A — Perímetro y Detección Centralizada (SIEM + EDR)
1. **Firewall Perimetral (`pfSense`):**
   * **Despliegue:** VM dedicada en `proxmox01` entre la red externa (`192.168.0.0/24`) y el segmento interno (`10.10.10.0/24`).
   * **Función:** Control estricto de tráfico inter-VLAN, inspección Suricata y exportación de logs por Syslog.
2. **SIEM (`Wazuh` o `Elastic Security`) + EDR (`OpenEDR`):**
   * **Despliegue:** Nodo dedicado `SIEM01` (`10.10.10.30`), integrando agentes en `DC01`, `MON01`, `SEC01`, `MF000001` y `MF000002`.
   * **Función:** Complementa las métricas de disponibilidad de **Zabbix** y los escaneos periódicos de **OpenVAS** con detección de intrusiones en tiempo real e integridad de archivos (FIM).

### Fase B — Respuesta a Incidentes y Automatización SOC (SOAR + TIP)
3. **Gestión de Casos (`TheHive`) + Threat Intelligence (`MISP` / `OpenCTI`):**
   * **Integración:** Enriquecimiento automático de alertas del SIEM con feeds de IoCs y apertura de casos investigables desde un único panel.
4. **Orquestación (`Shuffle` / `n8n`) + Dashboards (`Grafana`):**
   * **Integración:** Playbooks automatizados para consultar reputación en **VirusTotal**, bloquear IPs maliciosas en `pfSense`, notificar incidentes y unificar métricas de Zabbix y el SIEM en **Grafana**.

### Fase C — Identidad, Secretos y DevSecOps
5. **Identity & SSO (`Keycloak`):**
   * **Integración:** Federación LDAP/Kerberos contra **`DC01` (`corp.marcelolab.local`)** para habilitar autenticación única (OIDC/SAML) y MFA en Proxmox, Zabbix, OpenVAS y Vaultwarden.
6. **Secrets & PAM (`HashiCorp Vault`) + Container Security (`Aqua Trivy`):**
   * **Integración:** Rotación automatizada de credenciales/tokens junto a **Vaultwarden** y auditoría de imágenes Docker/LXC desde `SEC01` o `marce-Latitude-5440`.

### Fase D — Sandboxes de Análisis e IA Local
7. **Estación de Análisis Aislada (`OWASP ZAP`, `Ghidra`, `Autopsy`, `ANY.RUN`):**
   * **Despliegue:** VM dedicada sin rutas hacia `DC01` para pruebas DAST, análisis forense y revisión controlada de muestras.
8. **Soporte con IA Local (`Llama 3` vía `Ollama`):**
   * **Integración:** Despliegue local conectado mediante **n8n** o **Shuffle** para resumir hallazgos de **OpenVAS** y eventos críticos del SIEM sin exponer datos internos del laboratorio.

---

## Módulo Complementario: ITSM, CMDB & Service Operations (Sin Redundancias)

Integración de gestión de servicios IT (ITSM) articulada con **Zabbix (`MON01`)**, **Active Directory (`DC01`)** y el stack **SOC/SOAR** (descartando herramientas ya cubiertas como monitoreo base o motores de automatización duplicados):

| Dominio | Referencia Comercial | Solución Open Source (`Lab Plus`) | Integración en `corp.marcelolab.local` |
| :--- | :--- | :--- | :--- |
| **ITSM Suite, CMDB & IT Assets** | ServiceNow / BMC Helix / Asset Panda | **GLPI** (+ GLPI Agent) | Gestión de Incidentes, Problemas, Cambios, SLAs e inventario CMDB desplegado por GPO en endpoints Windows 11, con creación automática de tickets desde **Zabbix (`MON01`)**. |
| **Knowledge Management** | Confluence | **BookStack** | Base de conocimiento interna para runbooks operativos, arquitectura y procedimientos de contingencia. |
| **On-Call & Escalation** | PagerDuty | **GoAlert** | Guardias y escalamiento automático de alertas críticas provenientes de **Zabbix** y **Wazuh SIEM**. |
| **Status Pages & TLS Check** | Atlassian Statuspage | **Uptime Kuma** | Monitoreo liviano de disponibilidad de servicios y alerta temprana de expiración de certificados X.509 internos. |

---

## Módulo Complementario: ITSM, CMDB & Service Operations (Sin Redundancias)

Integración de gestión de servicios IT (ITSM) articulada con **Zabbix (`MON01`)**, **Active Directory (`DC01`)** y el stack **SOC/SOAR** (descartando herramientas ya cubiertas como monitoreo base o motores de automatización duplicados):

| Dominio | Referencia Comercial | Solución Open Source (`Lab Plus`) | Integración en `corp.marcelolab.local` |
| :--- | :--- | :--- | :--- |
| **ITSM Suite, CMDB & IT Assets** | ServiceNow / BMC Helix / Asset Panda | **GLPI** (+ GLPI Agent) | Gestión de Incidentes, Problemas, Cambios, SLAs e inventario CMDB desplegado por GPO en endpoints Windows 11, con creación automática de tickets desde **Zabbix (`MON01`)**. |
| **Knowledge Management** | Confluence | **BookStack** | Base de conocimiento interna para runbooks operativos, arquitectura y procedimientos de contingencia. |
| **On-Call & Escalation** | PagerDuty | **GoAlert** | Guardias y escalamiento automático de alertas críticas provenientes de **Zabbix** y **Wazuh SIEM**. |
| **Status Pages & TLS Check** | Atlassian Statuspage | **Uptime Kuma** | Monitoreo liviano de disponibilidad de servicios y alerta temprana de expiración de certificados X.509 internos. |

---

## Plan de Ejecución por Stages (`Lab Plus`)

1. **`docs/plus-01-network-segmentation/`**: Segmentación de red con **pfSense** (`FW01`) y aislamiento por VLANs en `proxmox01`.
2. **`docs/plus-02-iam-and-secrets/`**: Identidad centralizada SSO con **Keycloak** y gestión de secretos/PKI con **HashiCorp Vault** (`IAM01`).
3. **`docs/plus-03-siem-edr/`**: Despliegue de **Wazuh SIEM/EDR** (`SIEM01`), Sysmon en endpoints y *authenticated scans* en OpenVAS (`SEC01`).
4. **`docs/plus-04-itsm-and-ops/`**: Operaciones IT con **GLPI**, **BookStack**, **GoAlert** y **Uptime Kuma** (`ITSM01`) integrados a Zabbix (`MON01`).
5. **`docs/plus-05-soar-tip-ai/`**: Automatización SOC con **Shuffle**, **TheHive**, **MISP** y **Ollama (Llama 3)** (`SOAR01`).

---

## Bitácora de Ejecución — Stage 5 (`docs/plus-05-soar-tip-ai/`)

* **Motor SOAR desplegado (`n8n` en `LINUX01`):** Implementado en `http://linux01.corp.marcelolab.local:5678` mediante playbook reproducible de Ansible (`ansible/soar/deploy_n8n.yaml`) y definición declarativa en `services/n8n/compose.yaml` (con persistencia SQLite en `/opt/n8n/data`, llave `N8N_ENCRYPTION_KEY` autogenerada y límite de memoria de `1024 MB`).
* **Integración ITSM (`GLPI REST API`):** Habilitación de API REST en `http://linux01.corp.marcelolab.local:8080/apirest.php` para automatizar la apertura de tickets desde alertas de seguridad (`Wazuh SIEM01`) y disponibilidad (`Zabbix MON01` / `Uptime Kuma`).
