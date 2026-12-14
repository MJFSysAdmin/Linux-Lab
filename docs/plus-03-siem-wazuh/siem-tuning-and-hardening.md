
## 1. Tuning de Falsos Positivos en SIEM01 (`local_rules.xml`)

- **Backup:** `/var/ossec/etc/rules/local_rules.xml.bak`
- **Regla `100101` (`level="0"` sobre `52002`):** Suprime únicamente `apparmor="DENIED"` generado por `profile="who"` al leer `/etc/nsswitch.conf` o `/etc/passwd` (ruido recurrente en `mon01` y `marce-Latitude-5440`). El resto de las alertas de AppArmor siguen activas.
- **Regla `100102` (`level="0"` sobre `510`):** Suprime el falso positivo conocido de `rootcheck` sobre `/bin/diff`. El resto de los chequeos de `rootcheck` siguen activos.
- **Validación:** `sudo /var/ossec/bin/wazuh-analysisd -t` + `sudo systemctl restart wazuh-manager`.

## 2. FIM en Tiempo Real (`/etc`) para Agentes Linux (`agent.conf`)

- **Grupo dedicado:** Se creó el grupo `linux` en `SIEM01` (`/var/ossec/etc/shared/linux/agent.conf`) para aislar la configuración de los endpoints Windows (`DC01`, `MF000001`, `MF000002`).
- **Configuración aplicada:** `<directories realtime="yes" check_all="yes">/etc</directories>` bajo `<agent_config os="Linux">`.
- **Validación:** `sudo /var/ossec/bin/verify-agent-conf -f /var/ossec/etc/shared/linux/agent.conf`.

## 3. PowerShell Script Block Logging (`Event ID 4104`) en Windows

- **Grupo dedicado en `SIEM01`:** `/var/ossec/etc/shared/windows/agent.conf` asignado a `005` (`DC01`), `006` (`MF000002`) y `007` (`MF000001`).
- **Configuración centralizada:** Ingesta de `Microsoft-Windows-PowerShell/Operational` vía `eventchannel` filtrando `EventID=4104`.
- **Habilitación en endpoints:**
  - Registro: `HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging` → `EnableScriptBlockLogging = 1` (DWORD).
  - `DC01` (`005`): Habilitado y verificado (`12/13/2026 12:07:35 PM`).
  - `MF000002` (`006`): Habilitado y verificado (`12/13/2026 12:22:12 PM`).
  - `MF000001` (`007`): Pendiente (agente actualmente *Disconnected*).
- **RDP en `MF000002` (`10.10.10.100`):** Verificado puerto `3389` abierto y reglas `RemoteDesktop-UserMode-In-TCP/UDP` habilitadas en perfil `DomainAuthenticated`.

## 4. Automatización de Split DNS para Clientes Ubuntu (`LINUX01` + Ansible)

- **Control node:** `LINUX01` (`~/ansible-lab/`).
- **Inventario:** `inventory.ini` con el grupo `[ubuntu_clients]` (inicialmente `marce-Latitude-5440` en `192.168.0.33`).
- **Playbook:** `configure_split_dns.yml` despliega `/etc/systemd/resolved.conf.d/marcelolab.conf` (`DNS=10.10.10.10`, `Domains=~corp.marcelolab.local`), reinicia `systemd-resolved` y ejecuta `resolvectl flush-caches` mediante handlers idempotentes.

### Prerrequisito en clientes Ubuntu nuevos (Bootstrap SSH)
Antes de que `LINUX01` pueda gestionar el equipo con Ansible, el cliente debe tener `openssh-server` activo:
`sudo apt update && sudo apt install -y openssh-server && sudo systemctl enable --now ssh`
*(En entornos corporativos reales, este paso ya viene resuelto en la imagen base de Ubuntu / Cloud-Init / MDT / Kickstart).*

### Validación End-to-End (Sysmon → `SIEM01`)
- **Canal confirmado:** `Microsoft-Windows-Sysmon/Operational` (`eventchannel`).
- **Prueba ejecutada:** `cmd.exe /c "whoami"` desde PowerShell en `DC01` (`005`) y `MF000002` (`006`).
- **Alertas capturadas en `/var/ossec/logs/alerts/alerts.json`:**
  - Regla `92004` (Nivel 4, MITRE `T1059.003`): *Powershell process spawned Windows command shell instance*.
  - Regla `92032` (Nivel 3, MITRE `T1087`, `T1059.003`): *Suspicious Windows cmd shell execution* (`whoami.exe`).
- **Observación de tuning:** Regla `92066` (Nivel 4) disparó sobre `ossec-agent` ejecutando `SecEdit.exe` durante el escaneo SCA (candidato a exclusión/whitelist en `local_rules.xml`).

## Tuning de Falsos Positivos (`local_rules.xml`)

* **Regla `100102` (level 0):** Exclusión de falso positivo de `rootcheck` (regla `510`) en `/bin/diff`.
* **Regla `100103` (level 0):** Exclusión de `SecEdit.exe` ejecutado por `NT AUTHORITY\SYSTEM` desde `ossec-agent` durante auditorías SCA (regla padre `92066`).
* **Validación:** `wazuh-analysisd -t` sin advertencias ni errores de ID duplicado, servicio `wazuh-manager` reiniciado.
