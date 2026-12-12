# Troubleshooting de Monitoreo y Conectividad (Bash & PowerShell)

Guía de diagnóstico automatizado para **Linux-Lab** (`Stage-02`), diseñada para validar el estado de **Zabbix Server (`MON01`)**, los agentes Windows/Linux, el tráfico ICMP entre subredes y el acceso **SMB (`445/TCP`)** sin inspecciones manuales repetitivas.

## 1. Topología y Parámetros de Referencia

| Host / Componente | IP / FQDN | Rol / Red | Notas de Firewall / NAT |
| :--- | :--- | :--- | :--- |
| **`MON01`** | `10.10.10.20` | Zabbix Server (`LAN`) | Monitorea hosts en `10.10.10.x` y `192.168.0.x` |
| **`FW01`** | `10.10.10.1` (LAN) / `192.168.0.147` (WAN) | pfSense Firewall / NAT | Aplica NAT saliente (`10.10.10.x` → `192.168.0.147`) |
| **`DC01`** | `10.10.10.10` (`DC01.corp.marcelolab.local`) | Domain Controller (`LAN`) | `Server=10.10.10.20` en `zabbix_agent2.conf` |
| **`MF000001`** | `192.168.0.124` (`MF000001.corp.marcelolab.local`) | Host Windows (`WAN`) | Requiere `192.168.0.147` en `Server=` por NAT |
| **`marce-Latitude-5440`** | `192.168.0.33` | Host Linux (`WAN`) | Agente Zabbix puerto `10050/TCP` |
| **`WAN-Router`** | `192.168.0.1` | Gateway / Router ISP | Monitoreo ICMP (no desconectar si Proxmox cuelga de su LAN) |
| **Targets ICMP adicionales** | `10.10.10.21`, `192.168.0.50`, `192.168.0.51` | Nodos de red / Discovery | Chequeo de disponibilidad básica |

## 2. Automatización en Linux (`MON01`) — `monitoring-health.sh`

- **Ubicación:** `/usr/local/bin/monitoring-health.sh`
- **Ejecución:** `sudo /usr/local/bin/monitoring-health.sh`
- **Importante:** Ejecutar siempre con `sudo` para poder leer `/etc/zabbix/zabbix_server.conf` y `/var/log/zabbix/zabbix_server.log` (sin `sudo` marca `[WARN]` y baja el score).
- **Qué valida:** servicio `zabbix-server`, lectura de config/log, puerto `10050/TCP` en `marce-Latitude-5440` (`192.168.0.33`), `DC01` (`10.10.10.10`) y `MF000001` (`192.168.0.124`), ICMP en `WAN-Router` (`192.168.0.1`), `10.10.10.21`, `192.168.0.50` y `192.168.0.51`, y Health Score final (`10 OK | 0 WARN | 0 FAIL — 100%`).

## 3. Automatización en Windows (`DC01` / `MF000001`) — `monitoring-health.ps1`

- **Ubicación:** `C:\Lab\monitoring-health.ps1`
- **Ejecución (PowerShell 5.1+ como Administrador):** `.\monitoring-health.ps1`
- **Nota:** Guardar en **UTF-8 with BOM** para evitar caracteres mal codificados en PowerShell 5.1.
- **Qué valida:** servicio `Zabbix Agent*`, línea `Server=` (incluyendo `192.168.0.147` en `MF000001`), regla de firewall entrante `10050/TCP`, ICMP hacia `MON01` (`10.10.10.20`), y conectividad **SMB `445/TCP`** entre `DC01` y `MF000001` (`5 OK | 0 WARN | 0 FAIL — 100%`).

## 4. Guía Rápida de Resolución según Síntomas

| Síntoma / Alerta | Causa Raíz | Acción Correctiva | Verificación |
| :--- | :--- | :--- | :--- |
| `ZBX` rojo en `MF000001` con `10050/TCP` abierto | NAT de `FW01` usa `192.168.0.147` | Agregar `192.168.0.147` en `Server=` y `Restart-Service "Zabbix Agent*"` | Log sin `rejected`; `ZBX` verde |
| `i/o timeout` hacia `10.10.10.20:10051` | Sin regla WAN en `FW01` para *active checks* | Permitir `TCP 10051` en `FW01` o comentar `# ServerActive=` | Log limpio de errores `10051` |
| `[FAIL] SMB 445/TCP` en `DC01` hacia `MF000001` | Perfil *Public* o *File and Printer Sharing* deshabilitado | `Enable-NetFirewallRule -DisplayGroup "File and Printer Sharing"` en `MF000001` | `.\monitoring-health.ps1` en `DC01` da `100%` |
| `Get-Credential` falla en PS 5.1 | Sesión no interactiva / sin GUI | Usar `Read-Host` + `New-Object System.Management.Automation.PSCredential` | Variable `$cred` creada |
| `Enter-PSSession` / `WinRM` rechazado | Perfil `Public` bloquea WinRM entre subredes | `Enable-PSRemoting -Force -SkipNetworkProfileCheck` en `MF000001` local | Conecta por `Enter-PSSession` |

## 5. Comandos Rápidos de Inspección Puntual

- **Desde `MON01` (Linux):** `nc -zv -w 3 192.168.0.124 10050` y `zabbix_get -s 192.168.0.124 -k agent.ping`
- **Desde `DC01` / `MF000001` (PowerShell):** `Get-Content "C:\Program Files\Zabbix Agent 2\zabbix_agent2.log" -Tail 20`, `Test-NetConnection -ComputerName 192.168.0.124 -Port 445` y `net view \\192.168.0.124`
