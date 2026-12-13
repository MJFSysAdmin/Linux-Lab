# Diccionario Técnico — `Linux-Lab`

Referencia técnica y nomenclatura clave de **Infraestructura, Redes, Automatización, Identidad, Observabilidad y SIEM** utilizada en este laboratorio.

> **Índice rápido:** [1. Virtualización & Redes](#1-virtualización--redes) · [2. Automatización (Ansible & SSH)](#2-automatización-ansible--ssh) · [3. DNS Condicional & Active Directory](#3-dns-condicional--active-directory) · [4. Telemetría Windows (Sysmon & ETW)](#4-telemetría-windows-sysmon--etw) · [5. SIEM, Detección & Hardening (Wazuh)](#5-siem-detección--hardening-wazuh)

---

## 1. Virtualización & Redes

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **`vmbr0` / `vmbr1`** | Linux / Proxmox | Puentes de red virtuales (*Linux Bridges*). Conectan las interfaces virtuales de las VMs a la red física (`vmbr0`) o a una red interna aislada/segmentada (`vmbr1`). | Segmentación en `proxmox01` entre subredes `10.10.10.0/24` (AD/Workstations), `10.10.20.0/24` y `10.10.30.0/24` (SIEM). |
| **Segmentación / Subredes (`/24`)** | Redes | División lógica de una red para aislar tráfico, aplicar políticas de firewall y limitar movimiento lateral en caso de compromiso. | `DC01` (`10.10.10.10`), `MF000002` (`10.10.10.100`), `SIEM01` (`10.10.30.40`). |
| **Static Routing (Ruta estática)** | Linux / Redes | Regla manual en la tabla de enrutamiento que indica por qué *gateway* o interfaz enviar paquetes hacia una subred que no está directamente conectada. | Configurado en `proxmox01` para enrutar entre VLANs/bridges. |
| **FQDN** | Redes / DNS | *Fully Qualified Domain Name*: nombre DNS completo e inequívoco de un host (hostname + dominio). | `siem01.corp.marcelolab.local`, `mf000002.corp.marcelolab.local`. |

---

## 2. Automatización (Ansible & SSH)

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Control Node** | Ansible | Servidor central desde donde se ejecutan playbooks y se administra el inventario. **Agentless** (no requiere instalar agentes en los clientes Linux). | `LINUX01` (`~/ansible-lab/`). |
| **Push vs. Pull** | Arquitectura | *Push*: el servidor central empuja la configuración por SSH (Ansible). *Pull*: el agente cliente consulta y descarga su config desde el servidor (Wazuh `agent.conf`). | Ansible empuja `marcelolab.conf`; Wazuh empuja/sirve `windows/agent.conf`. |
| **Idempotencia** | Ansible | Propiedad de una tarea que, ejecutada 1 o 100 veces, converge al mismo estado final sin duplicar líneas ni romper el sistema. | `changed=3` en la primera corrida, `changed=0` al re-ejecutar `configure_split_dns.yml`. |
| **Playbook (`.yml`)** | Ansible | Archivo YAML **declarativo** que describe el *estado deseado* de los equipos, en lugar de una secuencia imperativa de comandos bash. | `~/ansible-lab/configure_split_dns.yml`. |
| **Inventory (`inventory.ini`)** | Ansible | Archivo INI/YAML que define los hosts administrados, grupos e IP/usuario de conexión. | Incluye `marce-Latitude-5440` (`192.168.0.33`). |
| **Gathering Facts** | Ansible | Fase inicial donde Ansible recolecta variables del sistema remoto (SO, Python, red, hostname) antes de aplicar tareas. | Detectó `/usr/bin/python3.14` en `marce-Latitude-5440`. |
| **Become (`-K`)** | Ansible | Elevación de privilegios remota (equivalente a `sudo`). `-K` (`--ask-become-pass`) solicita la contraseña de `sudo` de forma interactiva. | `ansible-playbook -i inventory.ini configure_split_dns.yml -K`. |
| **Handler** | Ansible | Tarea especial que solo se dispara si otra tarea emite una notificación (`notify`) tras detectar un cambio real. | Reiniciar `systemd-resolved` y hacer *flush* de caché DNS solo cuando cambia `marcelolab.conf`. |
| **ED25519** | SSH / Criptografía | Algoritmo moderno de curva elíptica para llaves SSH. Más corto, rápido y seguro que RSA 2048/4096. | `ssh-keygen -t ed25519` + `ssh-copy-id marce@192.168.0.33`. |

---

## 3. DNS Condicional & Active Directory

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Split DNS (DNS Condicional)** | Linux / Redes | Redirige las consultas de un dominio privado específico hacia un DNS interno, manteniendo el resto de internet en el DNS del router/ISP. | `corp.marcelolab.local` → `10.10.10.10` (`DC01`). |
| **`systemd-resolved`** | Linux (Ubuntu) | Demonio nativo de Ubuntu que gestiona la resolución DNS y admite *drop-in files* modulares en `/etc/systemd/resolved.conf.d/`. | `/etc/systemd/resolved.conf.d/marcelolab.conf`. |
| **Drop-in config (`.conf.d/`)** | Linux (`systemd`) | Convención que permite agregar o pisar parámetros sin modificar el archivo base del sistema (ideal para Ansible y upgrades). | Desplegado por Ansible sin tocar `/etc/systemd/resolved.conf`. |
| **`resolvectl`** | Linux (Ubuntu) | Herramienta CLI para consultar, auditar por interfaz (`link`) y vaciar la caché de `systemd-resolved`. | `resolvectl query siem01.corp.marcelolab.local` / `sudo resolvectl flush-caches`. |
| **Registro A** | DNS / Windows Server | Mapeo directo de un nombre de host a una dirección IPv4 dentro de una zona autoritativa. | `Add-DnsServerResourceRecordA -Name "siem01" -ZoneName "corp.marcelolab.local" -IPv4Address "10.10.30.40"`. |
| **Registro PTR / Zona Reversa** | DNS / Windows Server | Mapeo inverso (IP → FQDN) dentro de `in-addr.arpa`. Si no existe la zona, PowerShell devuelve `WIN32 9715` al usar `-CreatePtr`. | El registro `A` de `siem01` se creó igual y funciona sin zona reversa. |

---

## 4. Telemetría Windows (Sysmon & ETW)

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Sysmon (`Sysmon64` / `SysmonDrv`)** | Windows (Sysinternals) | Servicio de usuario + **driver de kernel** que registra actividad de procesos, red, hashes, registro y drivers en el Visor de Eventos. | v15.3 instalado como `Running` / `Automatic` en `DC01` y `MF000002`. |
| **Event ID 1 (`Process Create`)** | Sysmon | Registra cada creación de proceso con `CommandLine`, `ParentImage`, `ParentCommandLine`, `User` y `Hashes` completos. | Capturó la cadena `powershell.exe` → `cmd.exe` → `whoami.exe`. |
| **Event ID 4104** | Windows (`PowerShell`) | *Script Block Logging*: almacena el contenido real de bloques de scripts PowerShell ejecutados (incluso ofuscados). | Ingestado desde `Microsoft-Windows-PowerShell/Operational`. |
| **Event ID 7045** | Windows (`System`) | Evento del *Service Control Manager* emitido al instalar cualquier servicio o driver nuevo. Clave para detectar persistencia. | Regla Wazuh `61138` disparada al instalarse `Sysmon64` y `SysmonDrv`. |
| **ETW** | Windows (Kernel) | *Event Tracing for Windows*: infraestructura del kernel que enruta telemetría de alto rendimiento desde drivers/apps hacia los canales de eventos. | Manifiesto registrado por Sysmon al instalarse. |
| **`wevtutil`** | Windows CLI | Utilidad para administrar canales de eventos y manifiestos ETW (`im` = install manifest, `um` = uninstall, `sl` = set log). | El fallo `exit 4201` se destrabó deshabilitando el canal y reiniciando `EventLog`. |
| **IMPHASH** | Forense / Sysmon | *Import Hash*: hash calculado sobre la tabla de importaciones (IAT) de un binario PE. Sirve para correlacionar variantes de malware aunque cambie su SHA256. | Incluido automáticamente en `win.eventdata.hashes`. |
| **`IntegrityLevel`** | Windows Security | Nivel de privilegio efectivo del token del proceso (`Untrusted`, `Low`, `Medium`, `High`, `System`). | `High` en consola admin; `System` en `ossec-agent`. |
| **SwiftOnSecurity `sysmon-config`** | Comunidad / Blue Team | Configuración XML curada (estándar de facto) que filtra ruido operativo del SO y prioriza eventos relevantes para detección. | `sysmonconfig-export.xml` (Schema `4.50`). |

---

## 5. SIEM, Detección & Hardening (Wazuh)

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Grupos & `agent.conf`** | Wazuh Manager | Configuración centralizada por grupo (ej. `windows`) que el manager distribuye automáticamente a cada agente suscripto. | `/var/ossec/etc/shared/windows/agent.conf` (validado con `verify-agent-conf`). |
| **`eventchannel`** | Wazuh (Windows) | Modo de lectura nativo para canales modernos de Windows (`Applications and Services Logs`), preservando XML/campos estructurados. | `<location>Microsoft-Windows-Sysmon/Operational</location>`. |
| **`alerts.json`** | Wazuh Manager | Log en formato **NDJSON** (un JSON por línea) donde se escriben todas las alertas con nivel ≥ `log_alert_level` (por defecto `3`). | `/var/ossec/logs/alerts/alerts.json`. |
| **`wazuh-analysisd -t`** | Wazuh Manager | Validación en seco (*dry-run*) del motor de reglas y decoders para evitar que un XML mal formado tire abajo el servicio. | `sudo /var/ossec/bin/wazuh-analysisd -t`. |
| **FIM (File Integrity Monitoring)** | Wazuh / `syscheck` | Monitoreo de integridad de archivos (hashes, permisos, dueño, contenido) en tiempo real para detectar cambios no autorizados. | Vigilancia en tiempo real sobre `/etc` en Linux. |
| **SCA** | Wazuh | *Security Configuration Assessment*: escáner automático que evalúa endpoints contra estándares de hardening (ej. **CIS Benchmarks**). | Auditoría CIS Windows 11 en `MF000001` / `MF000002`. |
| **Tuning / Whitelisting** | SOC / SIEM | Ajuste de reglas para silenciar falsos positivos (actividad legítima del sistema o herramientas de admin) sin cegar la detección. | Pendiente excluir `ossec-agent` → `SecEdit.exe` en la regla `92066`. |
| **MITRE ATT&CK** | Ciberseguridad | Base de conocimiento estándar de tácticas y técnicas de adversarios (*MITRE Corporation*). Permite clasificar alertas con códigos universales. | `T1059.003` (*Windows Command Shell*), `T1087` (*Account Discovery*), `T1543.003` (*Windows Service*). |
