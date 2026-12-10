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

### Criterios de Auditoría y Verificación de Handshake TLS
* **Alcance del escaneo OpenVAS (`SEC01`):** Las ejecuciones de la Fase 01 corresponden a auditorías **de red sin credenciales (*unauthenticated scans*)**, orientadas a evaluar la exposición lateral y la negociación criptográfica visible en la LAN (`3389/tcp`, `80/tcp`, `443/tcp`, `135/tcp`). La incorporación de *authenticated scans* (SSH y WinRM/SMB con cuentas de solo lectura) queda planificada dentro de **Lab Plus**.
* **Validación negativa de protocolos obsoletos (más allá de `curl -k`):**
  * **Control de configuración:** Verificación remota por PowerShell (`Invoke-Command`) de claves `Enabled = 0` en `SCHANNEL\Protocols\TLS 1.0` y `TLS 1.1` en `DC01`, `MF000001` y `MF000002`, y directiva `SSLProtocol all -SSLv3 -TLSv1 -TLSv1.1` en Apache (`MON01`).
  * **Prueba de rechazo de handshake:** Validación explícita desde consola mediante `openssl s_client -connect <IP>:<PUERTO> -tls1_1` (rechazo por `protocol version`) y `curl --tlsv1.2 --tls-max 1.2 -Iks https://10.10.10.20/zabbix/`, confirmada luego por la desaparición de los NVTs de TLS deprecado en OpenVAS.

### Criterios de Auditoría y Verificación Empírica de Handshake TLS
* **Alcance del escaneo OpenVAS (`SEC01`):** Las ejecuciones de la Fase 01 corresponden a auditorías **de red sin credenciales (*unauthenticated scans*)**, orientadas a evaluar la superficie de exposición lateral y la negociación criptográfica visible en la LAN (`3389/tcp`, `80/tcp`, `443/tcp`, `135/tcp`). La incorporación de *authenticated scans* (SSH y WinRM/SMB con cuentas de solo lectura) queda planificada dentro de **Lab Plus**.
* **Validación negativa de protocolos obsoletos (más allá de `curl -k`):**
  * **Control de configuración:** Verificación remota por PowerShell (`Invoke-Command`) de claves `Enabled = 0` en `SCHANNEL\Protocols\TLS 1.0` y `TLS 1.1` en `DC01`, `MF000001` y `MF000002`, y directiva `SSLProtocol all -SSLv3 -TLSv1 -TLSv1.1` en Apache (`MON01`).
  * **Prueba de rechazo de handshake en red:** Forzando el envío del *ClientHello* en TLS 1.1 desde OpenSSL (`-tls1_1 -cipher DEFAULT@SECLEVEL=0` para evitar el bloqueo local `SECLEVEL=2` del cliente):
    * `MON01` (`10.10.10.20:443`): responde con `tlsv1 alert protocol version` (`SSL alert number 70`, `Cipher: 0000`).
    * `DC01` (`10.10.10.10:3389`): corta la negociación inmediatamente (`write:errno=104`, `Cipher: 0000`).
    * Negociación estricta con TLS 1.2 (`curl --tlsv1.2 --tls-max 1.2 -Iks https://10.10.10.20/zabbix/`): responde `HTTP/1.1 200 OK`.
