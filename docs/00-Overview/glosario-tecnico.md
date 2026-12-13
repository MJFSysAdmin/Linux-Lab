# Diccionario Técnico — `Linux-Lab` (Automatización, DNS, SIEM & Detección)

Referencia rápida de términos, nomenclaturas y componentes específicos utilizados en la implementación de automatización (`LINUX01`) y observabilidad (`SIEM01`).

---

## 1. Automatización & Gestión de Configuración (Linux / Ansible)

| Término / Nomenclatura | Ámbito | Qué es | Ejemplo básico en el lab |
| :--- | :--- | :--- | :--- |
| **Control Node** | Ansible | Equipo central desde donde se ejecutan los playbooks y se gestiona el inventario. No requiere agentes en los clientes. | `LINUX01` (`~/ansible-lab/`). |
| **Push vs. Pull** | Automatización | *Push*: el servidor central empuja la config al cliente (ej. Ansible por SSH). *Pull*: el cliente consulta y descarga la config (ej. `curl`/cron o agente Wazuh). | Ansible empujando `marcelolab.conf` a `marce-Latitude-5440`. |
| **Idempotencia** | Ansible | Propiedad de una tarea que, ejecutada 1 o 100 veces, deja el sistema exactamente en el mismo estado sin romper nada ni duplicar cambios. | `changed=3` la primera vez, `changed=0` si volvés a correr el playbook. |
| **Playbook (`.yml`)** | Ansible | Archivo YAML declarativo que define *qué estado* querés lograr en los hosts (no una lista imperativa de comandos bash). | `configure_split_dns.yml`. |
| **Inventory (`inventory.ini`)** | Ansible | Lista de nodos administrados, agrupados y con sus parámetros de conexión (IP, usuario SSH). | Grupo con `marce-Latitude-5440` (`192.168.0.33`). |
| **Become (`-K`)** | Ansible | Mecanismo de elevación de privilegios (equivalente a `sudo`). `-K` (`--ask-become-pass`) pide la contraseña de `sudo` en ejecución. | `ansible-playbook ... -K` usando la clave de `marce`. |
| **Handler** | Ansible | Tarea especial que *solo* se ejecuta cuando otra tarea le avisa (`notify`) que hubo un cambio real. | Reiniciar `systemd-resolved` únicamente si cambió `marcelolab.conf`. |
| **ED25519** | SSH / Linux | Algoritmo moderno de criptografía de curva elíptica para llaves SSH (más corto, rápido y seguro que RSA). | `ssh-keygen -t ed25519` + `ssh-copy-id marce@192.168.0.33`. |

---

## 2. Red & DNS Condicional (Linux / Windows)

| Término / Nomenclatura | Ámbito | Qué es | Ejemplo básico en el lab |
| :--- | :--- | :--- | :--- |
| **Split DNS (DNS Condicional)** | Linux / Redes | Envía consultas de un dominio específico a un DNS interno y deja el resto de internet en el DNS normal del router/ISP. | `corp.marcelolab.local` → `10.10.10.10` (`DC01`). |
| **`systemd-resolved`** | Linux (Ubuntu) | Demonio nativo de Ubuntu que centraliza la resolución DNS y permite drop-in configs modulares en `/etc/systemd/resolved.conf.d/`. | `/etc/systemd/resolved.conf.d/marcelolab.conf`. |
| **`resolvectl`** | Linux (Ubuntu) | CLI para inspeccionar, consultar y limpiar la caché de `systemd-resolved`. | `resolvectl query siem01.corp.marcelolab.local` / `sudo resolvectl flush-caches`. |
| **Registro A (`Add-DnsServerResourceRecordA`)** | Windows Server (DNS) | Mapea un nombre de host (FQDN) a una dirección IPv4 dentro de una zona DNS autoritativa. | `Add-DnsServerResourceRecordA -Name "siem01" -ZoneName "corp.marcelolab.local" -IPv4Address "10.10.30.40"`. |
| **Registro PTR (Zona Reversa)** | Windows / DNS | Mapeo inverso (IP → nombre). El error `WIN32 9715` solo avisa que no existe la zona `30.10.10.in-addr.arpa`. | Opcional; no afecta la resolución directa por nombre. |

---

## 3. Observabilidad & Telemetría (Windows / Sysmon)

| Término / Nomenclatura | Ámbito | Qué es | Ejemplo básico en el lab |
| :--- | :--- | :--- | :--- |
| **Sysmon (`Sysmon64` / `SysmonDrv`)** | Windows (Sysinternals) | Servicio + driver de kernel que registra telemetría detallada de procesos, red, hashes y registro en el Visor de Eventos. | `Sysmon64.exe -accepteula -i sysmonconfig.xml`. |
| **Event ID 1 (`Process Create`)** | Sysmon | Registra cada proceso creado con línea de comandos completa, proceso padre (`ParentImage`), usuario e hashes (`MD5`/`SHA256`/`IMPHASH`). | Detección de `powershell.exe` → `cmd.exe` → `whoami.exe`. |
| **ETW (`wevtutil`)** | Windows | *Event Tracing for Windows*: subsistema del kernel que transporta eventos. `wevtutil` gestiona manifiestos y canales. | El error `exit 4201` se resolvió limpiando el canal y reiniciando `EventLog`. |
| **IMPHASH** | Forense / Sysmon | Hash calculado sobre las funciones importadas (IAT) de un ejecutable; sirve para agrupar variantes de un mismo binario/malware. | Presente en el campo `hashes` de los eventos de Sysmon. |
| **`IntegrityLevel`** | Windows | Nivel de privilegio del token de un proceso (`Low`, `Medium`, `High`, `System`). | `High` al ejecutar PowerShell/cmd como Administrador; `System` en `ossec-agent`. |
| **SwiftOnSecurity `sysmon-config`** | Comunidad / Sysmon | Plantilla XML estándar de la industria para filtrar el ruido de Sysmon y dejar solo eventos con valor de seguridad. | `sysmonconfig-export.xml` (Schema 4.50). |
| **Event ID 7045** | Windows (`System`) | Evento nativo del *Service Control Manager* que se dispara cada vez que se instala un nuevo servicio o driver. | Disparado al instalarse `Sysmon64` y `SysmonDrv`. |
| **Event ID 4104** | Windows (`PowerShell`) | *Script Block Logging*: guarda el contenido real de los bloques de script de PowerShell ejecutados. | Ingestado vía `Microsoft-Windows-PowerShell/Operational`. |

---

## 4. SIEM, Detección & Tuning (Wazuh / `SIEM01`)

| Término / Nomenclatura | Ámbito | Qué es | Ejemplo básico en el lab |
| :--- | :--- | :--- | :--- |
| **Grupos & `agent.conf`** | Wazuh | Configuración centralizada en el manager que se empuja automáticamente a los agentes de un grupo (ej. `windows`). | `/var/ossec/etc/shared/windows/agent.conf` (validado con `verify-agent-conf`). |
| **`eventchannel`** | Wazuh (Windows) | Formato de lectura nativo en `ossec.conf` / `agent.conf` para canales modernos de Windows (`Applications and Services Logs`). | `<location>Microsoft-Windows-Sysmon/Operational</location>`. |
| **`alerts.json`** | Wazuh Manager | Archivo NDJSON donde `SIEM01` escribe todas las alertas que superan el umbral mínimo (`log_alert_level`, por defecto `3`). | `/var/ossec/logs/alerts/alerts.json`. |
| **`wazuh-analysisd -t`** | Wazuh Manager | Modo *test* del motor de análisis para validar la sintaxis de reglas (`local_rules.xml`) antes de reiniciar el servicio. | `sudo /var/ossec/bin/wazuh-analysisd -t`. |
| **SCA (Security Configuration Assessment)** | Wazuh | Módulo que audita endpoints contra benchmarks (ej. CIS Windows 11). | Escaneo `CIS` que disparó el falso positivo `92066` con `SecEdit.exe`. |
| **Tuning / Whitelisting** | SOC / SIEM | Proceso de ajustar o silenciar falsos positivos (reglas que disparan sobre actividad legítima) sin apagar la detección real. | Excluir `ossec-agent` de la regla `92066` en `local_rules.xml`. |
| **MITRE ATT&CK** | Ciberseguridad | Catálogo estándar de tácticas y técnicas de atacantes (de *MITRE Corporation*, no del prócer). Cada alerta Wazuh mapea a un ID. | `T1059.003` (*Windows Command Shell*), `T1087` (*Account Discovery*), `T1543.003` (*Windows Service*). |
