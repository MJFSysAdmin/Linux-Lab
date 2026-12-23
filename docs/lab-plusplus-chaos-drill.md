## Prueba de Resiliencia (Chaos Drill): Caída de Túnel IPSec AWS

### Arquitectura del Flujo Closed-Loop
`FortiGate (FGT-LAB01)` -> `Zabbix 7.0 (MON01)` -> `n8n SOAR + AI Triage` -> `GLPI ITSM`

### Decisiones de Diseño Implementadas
- **Desacoplamiento de Identidad:** Creación de cuenta de servicio local `svc_n8n` en Zabbix (sin dependencia de Active Directory) para garantizar entrega de alertas ante caídas de dominio.
- **Simulación Realista de Corte:** Deshabilitación administrativa de la interfaz lógica `aws-vpn` (`set status down`) para impedir la auto-renegociación inmediata de Fase 2 (`auto-negotiate`) y validar el ciclo completo de detección.
- **Enriquecimiento Contextual:** Payload JSON normalizado desde Zabbix hacia el webhook de n8n, enriquecido automáticamente con análisis técnico y mapeo MITRE ATT&CK antes de la apertura del ticket en GLPI.

### Evidencia de Ejecución (23/12/2026)
- **12:11:00:** Interfaz `aws-vpn` deshabilitada en `FGT-LAB01` (`192.168.0.250`).
- **12:11:48 – 12:11:51:** Detección SNMP en Zabbix (`VPN aws-vpn-p2: Tunnel down` / `Interface aws-vpn(): Link down`) y ejecución en n8n (`4.32s` de latencia end-to-end).
- **12:12:00:** Creación automática de Tickets **#160** y **#161** en GLPI (`192.168.0.51:8080`) con diagnóstico listo para operación.
