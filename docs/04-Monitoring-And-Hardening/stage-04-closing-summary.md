# Stage 04 — Cierre de Etapa: Monitoreo Centralizado (Zabbix), Gestión de Vulnerabilidades (OpenVAS) y Hardening

**Dominio:** `corp.marcelolab.local`  
**Infraestructura Base:** `proxmox01` (`192.168.0.50`)  
**Estado:** Completado

---

## 1. Inventario Monitoreado en Zabbix (`MON01` — `10.10.10.20`)

Se integraron los **7 hosts** del laboratorio con recolección activa (ICMP y Zabbix Agent / Agent 2):

| Hostname / IP | Rol | Método de Recolección | Estado |
| :--- | :--- | :--- | :--- |
| `proxmox01` (`192.168.0.50`) | Hipervisor Proxmox VE | Zabbix Agent + ICMP | Operativo |
| `DC01.corp.marcelolab.local` (`10.10.10.10`) | Active Directory Domain Controller | Zabbix Agent 2 + ICMP | Operativo |
| `MON01.corp.marcelolab.local` (`10.10.10.20`) | Servidor Zabbix | Zabbix Agent 2 + ICMP | Operativo |
| `SEC01.corp.marcelolab.local` (`10.10.10.21`) | Escáner OpenVAS / GVM | Zabbix Agent 2 + ICMP | Operativo |
| `MF000001.corp.marcelolab.local` (`192.168.0.124`) | Endpoint Windows 11 Enterprise Eval (Físico) | Zabbix Agent 2 + ICMP | Operativo (121+ items) |
| `MF000002.corp.marcelolab.local` (`10.10.10.100`) | Endpoint Windows 11 Enterprise Eval (VM) | Zabbix Agent 2 + ICMP | Operativo |
| `192.168.0.51` | Host de red auxiliar | ICMP Ping (Agentless) | Operativo |

### Ajustes Técnicos Relevantes
* **Tráfico NAT hacia `MF000001` (`192.168.0.124`):** Las consultas pasivas originadas desde `MON01` (`10.10.10.20`) atraviesan el NAT de `proxmox01` (`192.168.0.50`). Se actualizó `Server=127.0.0.1,10.10.10.20,192.168.0.50` en `zabbix_agent2.conf` y se alineó el `Host name` en Zabbix Server con `MF000001.corp.marcelolab.local` para habilitar *active* y *passive checks*.

---

## 2. Escaneo de Vulnerabilidades (`SEC01` — `10.10.10.21`) y Hardening Aplicado

Se ejecutó la tarea **`Full Lab Scan (7 Hosts) - Marcelo Lab`** en OpenVAS (v28.8.1), obteniendo **0 hallazgos Critical** y **0 High** en toda la infraestructura.

### Evolución del Escaneo y Remediaciones
* **Escaneo Inicial (03:25 UTC):** `5 Medium`, `15 Low`, `157 Log`.
* **Acciones de Remediación Aplicadas:**
  1. **Deshabilitación de TLS 1.0 y TLS 1.1 (`DC01`, `MF000001`, `MF000002`):** Bloqueo de protocolos obsoletos en `SCHANNEL\Protocols` (Server y Client) y estandarización en **TLS 1.2+**, eliminando la vulnerabilidad en RDP (`3389/tcp`) de `DC01`.
  2. **Cifrado HTTPS en Zabbix Frontend (`MON01`):** Generación de certificado X.509 (`zabbix.corp.marcelolab.local`), activación de SSL/TLS 1.2+ en Apache2 (`443/tcp`), cabecera `Strict-Transport-Security` (HSTS) y redirección desde `80/tcp`, eliminando la transmisión HTTP en claro.
  3. **Restricción de Enumeración RPC (`DC01`, `MF000001`, `MF000002`):** Configuración de `RestrictRemoteClients = 1` en `HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Rpc` y reglas de firewall acotadas en endpoints.
* **Escaneo de Verificación (04:37 UTC):** `2 Medium`, `15 Low`, `182 Log`.
  * Los **2 hallazgos `Medium` residuales** corresponden exclusivamente a `DCE/RPC and MSRPC Services Enumeration Reporting` (`135/tcp`), servicio requerido operativamente en `DC01` para Active Directory, GPO y replicación.

---

## 3. Documentación Complementaria
* **`docs/appendix-lab-plus.md`:** Matriz consolidada sin duplicados de 15 dominios de herramientas de ciberseguridad y operaciones SOC (SIEM, EDR, SOAR, TIP, IAM, Secrets, DAST, Forensics, AI Agents) mapeando soluciones comerciales frente a alternativas Open Source / Free para futuras fases del laboratorio.
