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

---

## 6. Firewall & Seguridad Perimetral (`pfSense`)

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Stateful Firewall** | Redes / Seguridad | Inspecciona el estado completo de cada conexión (tabla de estados), no solo paquetes aislados; permite automáticamente el tráfico de respuesta de sesiones legítimas. | Núcleo de filtrado de `pfSense` entre WAN, LAN y subredes segmentadas. |
| **NAT (Network Address Translation)** | Redes / `pfSense` | Traduce direcciones IP privadas a la IP pública (Outbound NAT) o redirige puertos externos a servicios internos (Port Forward). | Salida a internet de las VMs sin exponer las subredes `10.10.x.0/24`. |
| **Reglas de Firewall (Top-Down)** | `pfSense` | Se evalúan estrictamente de arriba hacia abajo; la primera regla que coincide se aplica (*First Match Wins*). Por defecto todo lo no permitido se bloquea (*Implicit Deny*). | Aislamiento entre `10.10.10.0/24` (AD/Workstations), `10.10.20.0/24` y `10.10.30.0/24` (`SIEM01`). |
| **Alias** | `pfSense` | Variables reutilizables que agrupan IPs, subredes o puertos para mantener reglas legibles y fáciles de actualizar. | Agrupar puertos de Wazuh (`1514`, `1515`) o IPs de servidores. |
| **VLAN (802.1Q)** | Redes / Switching | Etiquetado de tráfico para separar lógicamente múltiples redes sobre una misma interfaz física o virtual. | Segmentación de tráfico de gestión, servidores, endpoints y seguridad. |

---

## 7. Monitoreo de Infraestructura (`Zabbix` / `mon01`)

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Monitoring vs. SIEM** | Observabilidad | *Monitoring* (`Zabbix`) vigila salud, disponibilidad y rendimiento (CPU, RAM, disco, servicios). *SIEM* (`Wazuh`) correlaciona eventos de seguridad, logs y amenazas. | `mon01` (`Zabbix`) para disponibilidad; `SIEM01` (`Wazuh`) para seguridad. |
| **Host / Item / Trigger** | `Zabbix` | *Host*: equipo monitoreado. *Item*: métrica concreta recolectada (ej. `% CPU libre`). *Trigger*: condición lógica que dispara un problema cuando el *Item* cruza un umbral. | Alertar si cae un servicio crítico o si el disco de `SIEM01` supera cierto límite. |
| **Template (Plantilla)** | `Zabbix` | Conjunto predefinido de *Items*, *Triggers*, gráficos y reglas de descubrimiento aplicable a múltiples hosts iguales de una sola vez. | Plantillas Linux/Windows asignadas a los nodos del lab. |
| **Active vs. Passive Checks** | `Zabbix Agent` | *Passive*: el server le pregunta al agente cada X segundos. *Active*: el agente pide la lista de métricas y empuja los datos al server (ideal detrás de NAT/firewall). | Recolección de métricas desde endpoints Windows y Linux hacia `mon01`. |
| **SNMP / ICMP Ping** | Monitoreo / Redes | Protocolos *agentless* para monitorear disponibilidad básica (`ICMP`) o dispositivos de red como firewalls/switches (`SNMP`). | Chequeo de vida de gateways y equipos sin agente Zabbix. |

---

## 8. Gestión de Secretos & IAM (`HashiCorp Vault` / `IAM01`)

| Término / Nomenclatura | Ámbito | Definición técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **IAM (Identity & Access Management)** | Seguridad | Disciplina y stack encargado de gestionar quién es un usuario/servicio (*Autenticación*) y qué tiene permitido hacer (*Autorización*). | Centralizado entre `DC01` (Active Directory) e `IAM01`. |
| **Secrets Management** | `HashiCorp Vault` | Almacenamiento cifrado y centralizado de contraseñas, tokens, claves API y certificados, evitando credenciales en texto plano en scripts o repos Git. | Custodia de secretos y credenciales operativas del lab en `IAM01`. |
| **Seal / Unseal** | `HashiCorp Vault` | Mecanismo de seguridad: al arrancar, `Vault` inicia *sellado* (no puede descifrar sus datos). Necesita las claves de *unseal* para reconstruir la llave maestra en memoria. | Procedimiento de arranque tras reiniciar `IAM01`. |
| **Secret Engine (KV)** | `HashiCorp Vault` | Plugin que almacena o genera secretos. El más común es **KV (Key-Value)** para pares clave/valor versionados. | Guardar credenciales de administración, servicios o playbooks. |
| **Policies (HCL) & Tokens** | `HashiCorp Vault` | *HCL* (*HashiCorp Configuration Language*): sintaxis declarativa para definir permisos de mínimo privilegio (*Least Privilege*) asociados a tokens o roles. | Restringir qué scripts o usuarios pueden leer rutas específicas de secretos. |

## Interoperabilidad PowerShell Remoting y OpenSSH

* **PSRP (PowerShell Remoting Protocol):** Protocolo de capa de aplicación basado en XML utilizado por PowerShell para sesiones interactivas y ejecución remota (`New-PSSession` / `Enter-PSSession`). Puede transportarse sobre WinRM (HTTP/HTTPS) o sobre `stdin`/`stdout` de OpenSSH (`-sshs`).
* **Subsistema SSH (`Subsystem powershell`):** Directiva en `sshd_config` que mapea el nombre lógico `powershell` a un ejecutable (`pwsh.exe -sshs -NoLogo`). En OpenSSH para Windows requiere rutas en formato corto 8.3 (`C:/Progra~1/...`) para evitar fallos de parseo de espacios en `CreateProcess`.
* **UTF-8 sin BOM (Byte Order Mark):** Codificación de texto que omite los tres bytes iniciales (`EF BB BF`). En Windows, cmdlets heredados como `Out-File -Encoding UTF8` agregan BOM por defecto, rompiendo el parseo de `sshd_config` en `sshd.exe`. Se evita mediante `[System.Text.UTF8Encoding]::new($false)`.
* **Ruido en `stderr` sobre PSRP:** Comportamiento en OpenSSH 9.9+/10.x donde advertencias impresas en `stderr` (como avisos de algoritmos no post-cuánticos) interfieren con la negociación XML inicial de PSRP, causando `The SSH transport process has abruptly terminated`. Se mitiga con `-Options @{ LogLevel = 'ERROR' }`.
* **Confinamiento Snap vs. `.deb` nativo:** Aislamiento de sistema de archivos de `snapd` en Ubuntu que impide a `pwsh` leer tickets Kerberos en `/tmp/krb5cc_<uid>` o invocar `/usr/bin/ssh`. Requiere instalación nativa vía repositorio `.deb` de Microsoft.
* **Kerberos TGT (Ticket Granting Ticket) y Preautenticación:** Ticket inicial emitido por el KDC (`krbtgt/REALM`) tras validar la identidad del usuario (`kinit` o `sssd`). Errores GSSAPI (`Minor Status 100006` / `100007`) al pasar credenciales explícitas se resuelven autenticando directamente contra el ticket cacheado del sistema (`-Authentication Kerberos`).

## Arquitectura e Integración de Aplicaciones

* **API REST (Application Programming Interface — Representational State Transfer):** Interfaz de comunicación entre sistemas basada en el protocolo HTTP estándar. Permite que una aplicación externa (como n8n) consulte, cree, modifique o elimine recursos en otra plataforma (como GLPI) mediante direcciones URL específicas (*endpoints*), verbos HTTP (`GET`, `POST`, `PUT`, `DELETE`), encabezados de autenticación (*Headers*) y cargas de datos estructuradas en formato JSON, sin requerir interfaz gráfica.
* **Endpoint:** Ruta URL específica expuesta por una API REST que identifica un recurso o acción concreta dentro del servicio (por ejemplo, `/apirest.php/Ticket` en GLPI).
* **Payload / Carga Útil (JSON):** Bloque de datos estructurados en formato texto clave-valor (`JavaScript Object Notation`) que se envía dentro del cuerpo (*body*) de una petición HTTP o Webhook para transmitir información entre sistemas.

---

## Infraestructura como Código (IaC), Kubernetes, Observabilidad SRE y Resiliencia (Plus 06 & Plus 07)

* **IaC (Infrastructure as Code):** Práctica de aprovisionar y gestionar infraestructura (VMs, redes, almacenamiento, permisos) mediante archivos declarativos versionados en Git, reemplazando la configuración manual en consolas web.
* **Terraform (`HCL` - HashiCorp Configuration Language):** Herramienta declarativa de aprovisionamiento que compara el estado deseado definido en código (`.tf`) contra el estado real (`terraform.tfstate`) y ejecuta únicamente los cambios necesarios (`plan` → `apply`).
* **Provider (`bpg/proxmox`):** Plugin que traduce bloques HCL de Terraform en llamadas HTTPS contra la API REST de Proxmox VE para clonar templates, configurar Cloud-Init y asignar hardware virtual.
* **`.terraform.lock.hcl`:** Archivo de bloqueo versionado en Git que fija la versión exacta y el hash criptográfico de los *providers* para garantizar despliegues reproducibles en cualquier entorno.
* **Privilegio Mínimo / RBAC en API (`pveum`):** Modelo de seguridad donde la automatización se autentica con un API Token dedicado (`terraform@pve!iac-token`) acotado a un rol personalizado (`TerraformProv`) propagado mediante ACLs, evitando el uso de `root@pam`.
* **Kubernetes (`k3s`):** Distribución ligera de Kubernetes certificada por CNCF, empaquetada en un único binario con `containerd`, `CoreDNS`, `Traefik` (Ingress) y `local-path-provisioner` listos para nodos edge o laboratorios SRE.
* **`kubeconfig`:** Archivo de credenciales y endpoints (`~/.kube/config`) que permite a `kubectl` y `helm` autenticarse remotamente contra la API del clúster (`10.10.30.60:6443`) sin iniciar sesión SSH en el nodo.
* **Helm:** Gestor de paquetes para Kubernetes que empaqueta manifiestos complejos (Deployments, Services, CRDs, RBAC) en *Charts* parametrizables mediante archivos `values.yaml`.
* **NodePort:** Tipo de `Service` en Kubernetes que expone una aplicación interna en un puerto estático (`30000–32767`) sobre la IP del nodo físico o virtual (ej. Grafana en `10.10.30.60:30300`).
* **Requests vs. Limits (Gestión de Recursos):** Los *Requests* garantizan la cuota mínima de CPU/RAM que Kubernetes reserva para programar un pod; los *Limits* fijan el techo máximo (en CPU se suele omitir el *limit* para evitar *throttling* artificial, mientras que en RAM previene `OOMKill`).
* **Prometheus:** Sistema de monitoreo basado en series temporales que recolecta métricas (*scraping*) periódicamente desde *exporters* (`node-exporter`, `kube-state-metrics`) y evalúa reglas de alerta.
* **Grafana:** Plataforma de visualización y análisis que consulta métricas en Prometheus (u otras fuentes) para construir paneles operativos en tiempo real y correlacionar eventos de infraestructura.
* **Alertmanager:** Componente encargado de recibir alertas disparadas por Prometheus, agruparlas, deduplicarlas, silenciarlas en ventanas de mantenimiento y enrutarlas hacia canales externos (Webhooks, `n8n`, Slack/Email).
* **SLI (Service Level Indicator):** Métrica cuantitativa directa que mide el comportamiento real de un servicio o nodo (ej. `sli:node_memory_utilization:ratio` o tasa de reinicios de contenedores).
* **SLO (Service Level Objective):** Objetivo de confiabilidad acordado para un SLI en una ventana de tiempo (ej. disponibilidad del 99.9%).
* **Error Budget (Presupuesto de Error):** Margen máximo de degradación o indisponibilidad tolerable antes de violar un SLO (`100% - SLO`). Permite tomar decisiones objetivas entre lanzar nuevas funcionalidades o priorizar estabilidad.
* **CRD / `PrometheusRule`:** *Custom Resource Definition* del Prometheus Operator que permite definir reglas de grabación (*recording rules*) y alertas SLI/SLO como objetos nativos de Kubernetes gestionados por Git.
* **Inmutabilidad WORM (*Write Once, Read Many*):** Política de almacenamiento (implementada vía **MinIO S3 Object Lock** en modo `COMPLIANCE`) que impide modificar o eliminar respaldos durante el período de retención, incluso para cuentas administrativas o atacantes con acceso root.
* **Restic + Backrest:** Motor de respaldo incremental cifrado en cliente (`AES-256`) y deduplicado, orquestado por `systemd timers` y auditado desde consola web.
* **RTO (*Recovery Time Objective*) vs. RPO (*Recovery Point Objective*):** El **RTO** es el tiempo máximo tolerable para restaurar un servicio tras una caída; el **RPO** es la pérdida máxima de datos aceptable medida en tiempo desde el último backup válido.
* **DR Drill (Simulacro de Recuperación ante Desastres):** Prueba controlada de restauración sobre un entorno aislado para validar integridad de datos, tiempos reales de recuperación (RTO) y detectar fallos de configuración antes de un incidente real.

---

## 9. Resiliencia, Backups Inmutables y Disaster Recovery (`MinIO` / `Restic`)

| Término / Nomenclatura | Ámbito | Definición Técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Inmutabilidad WORM** (*Write Once, Read Many*) | `MinIO` / S3 | Política de retención que impide modificar o borrar objetos durante el plazo configurado, incluso para usuarios administrativos o `root`. | Configurada vía **S3 Object Lock** en modo `COMPLIANCE` (7 días) sobre buckets en `BACKUP01`. |
| **Restic + Backrest** | Backup / Linux | Motor de respaldo incremental cifrado en cliente (`AES-256`) y deduplicado, orquestado por `systemd timers` y gestionado vía web. | Snapshots automatizados de bases de datos (`pg_dumpall`) y archivos en `LINUX01` e `IAM01`. |
| **RTO vs. RPO** | Continuidad Operativa | **RTO** (*Recovery Time Objective*): tiempo máximo tolerable para restaurar servicio. **RPO** (*Recovery Point Objective*): pérdida máxima de datos tolerable en tiempo. | Métricas validadas durante los simulacros de recuperación del bloque **Plus 06**. |
| **DR Drill** (*Disaster Recovery Drill*) | SRE / Operaciones | Prueba controlada de restauración desde cero en un entorno aislado para verificar integridad de datos, tiempos reales y brechas de configuración. | Simulacro ejecutado en **Plus 06** validando restauración completa de infraestructura y DBs. |

## 10. Infraestructura como Código (IaC), Kubernetes & Observabilidad SRE

| Término / Nomenclatura | Ámbito | Definición Técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **IaC** (*Infrastructure as Code*) | `Terraform` / `Proxmox` | Aprovisionamiento y gestión de infraestructura mediante archivos declarativos en Git, reemplazando cambios manuales en consola web. | Creación declarativa de la VM `K8S01` (`VMID 3060`) sobre `proxmox01` mediante código HCL. |
| **Terraform (`HCL`) & `.terraform.lock.hcl`** | `Terraform` | Motor que compara estado deseado (`.tf`) vs. estado real (`tfstate`) y aplica cambios; el *lockfile* fija versiones y hashes de los providers. | Despliegue reproducible con `bpg/proxmox v0.69.1` autenticado por API Token (`terraform@pve!iac-token`). |
| **Privilegio Mínimo / RBAC (`pveum`)** | Seguridad / `Proxmox` | Modelo de control de acceso que otorga únicamente los permisos estrictamente necesarios a un rol o token de automatización. | Rol personalizado `TerraformProv` propagado por ACL sobre `/` evitando el uso de `root@pam`. |
| **Kubernetes (`k3s`)** | Orquestación | Distribución ligera de Kubernetes certificada por CNCF empaquetada en un binario único con `containerd`, `CoreDNS`, `Traefik` y almacenamiento local. | Clúster single-node desplegado en `K8S01` (`10.10.30.60`, VLAN 30) para cargas SRE y telemetría. |
| **`kubeconfig` & `Helm`** | `Kubernetes` | `kubeconfig` guarda credenciales API para gestión remota; **Helm** gestiona despliegues complejos mediante *Charts* parametrizados con `values.yaml`. | Administración remota desde Ubuntu (`kubectl` / `helm`) y despliegue de `kube-prometheus-stack`. |
| **`NodePort` & Requests/Limits** | `Kubernetes` | `NodePort` expone servicios en un puerto estático (`30000–32767`) del nodo; *Requests* reservan recursos mínimos y *Limits* fijan techo (`OOMKill`). | Grafana expuesto en `10.10.30.60:30300` con cuotas ajustadas a los 8 GB de RAM de `K8S01`. |
| **Prometheus, Grafana & Alertmanager** | Observabilidad | **Prometheus** recolecta métricas de series temporales; **Grafana** las visualiza en dashboards; **Alertmanager** enruta alertas hacia webhooks. | Stack desplegado en el namespace `monitoring` vigilando nodo y pods en tiempo real. |
| **SLI, SLO & Error Budget** | SRE | **SLI**: métrica real de servicio; **SLO**: objetivo de confiabilidad acordado (`99.9%`); **Error Budget**: margen tolerable de fallo antes de violar el SLO. | Definidos mediante reglas nativas `PrometheusRule` (`sre-lab-slo-rules`) cargadas por el Operator. |
