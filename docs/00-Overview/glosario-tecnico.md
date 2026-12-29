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

## 8.1. Interoperabilidad PowerShell Remoting y OpenSSH (`PSRP`)

| Término / Nomenclatura | Ámbito | Definición Técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **PSRP** (*PowerShell Remoting Protocol*) | PowerShell / SSH | Protocolo de capa de aplicación basado en XML utilizado por PowerShell para sesiones interactivas y ejecución remota (`New-PSSession` / `Enter-PSSession`) sobre WinRM o OpenSSH `stdin`/`stdout` (`-sshs`). | Administración remota sin WinRM desde estaciones Linux hacia nodos Windows Server (`DC01`). |
| **Subsistema SSH** (`Subsystem powershell`) | `sshd_config` | Directiva en `sshd_config` que mapea el nombre lógico `powershell` a `pwsh.exe -sshs -NoLogo`. En OpenSSH para Windows requiere rutas cortas 8.3 (`C:/Progra~1/...`) para evitar fallos de parseo en `CreateProcess`. | Habilitación de transporte SSH nativo para Ansible y administración remota en Windows. |
| **UTF-8 sin BOM** (*Byte Order Mark*) | Codificación / Windows | Codificación de texto que omite los tres bytes iniciales (`EF BB BF`). Cmdlets heredados como `Out-File -Encoding UTF8` agregan BOM por defecto, rompiendo el parseo de `sshd_config` en `sshd.exe`. | Generación limpia de configuración SSH usando `[System.Text.UTF8Encoding]::new($false)`. |
| **Ruido en `stderr` sobre PSRP** | OpenSSH 9.9+/10.x | Comportamiento donde advertencias impresas en `stderr` (avisos de algoritmos no post-cuánticos) interfieren con la negociación XML inicial de PSRP (`The SSH transport process has abruptly terminated`). | Mitigado pasando `-Options @{ LogLevel = 'ERROR' }` en las sesiones remotas. |
| **Confinamiento Snap vs. `.deb` nativo** | Ubuntu / `pwsh` | Aislamiento de sistema de archivos de `snapd` en Ubuntu que impide a `pwsh` leer tickets Kerberos en `/tmp/krb5cc_<uid>` o invocar `/usr/bin/ssh`. | Resuelto mediante instalación nativa vía repositorio `.deb` oficial de Microsoft. |
| **Kerberos TGT y Preautenticación** | Active Directory / GSSAPI | Ticket inicial emitido por el KDC (`krbtgt/REALM`) tras validar identidad (`kinit` o `sssd`). Errores GSSAPI (`Minor Status 100006` / `100007`) se evitan autenticando contra el ticket cacheado del sistema. | Autenticación SSO fluida desde Ubuntu hacia `DC01` mediante `-Authentication Kerberos`. |

## 8.2. Arquitectura e Integración de Aplicaciones

| Término / Nomenclatura | Ámbito | Definición Técnica | Uso en `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Endpoint** | Integración / APIs | Ruta URL específica expuesta por una API REST que identifica un recurso o acción concreta dentro del servicio. | Rutas `/apirest.php/initSession` y `/apirest.php/Ticket` consumidas en **GLPI**. |
| **Payload / Carga Útil (JSON)** | Integración / Webhooks | Bloque de datos estructurados clave-valor (`JavaScript Object Notation`) enviado en el cuerpo (*body*) de una petición HTTP o Webhook. | Estructura de alertas disparada por Alertmanager hacia el webhook de `n8n`. |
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
| **Pod** | Kubernetes / Contenedores | Unidad mínima de ejecución y despliegue en Kubernetes (`k3s`) que agrupa uno o más contenedores con red y almacenamiento compartidos. | Pods de `kube-prometheus-stack` y contenedores efímeros `curl` de prueba en `K8S01` (`monitoring`). |
| **Webhook** | Integración / Automatización | Mecanismo HTTP `POST` en tiempo real mediante el cual un sistema envía un payload JSON a una URL destino ante un evento, sin *polling*. | Alertmanager dispara un webhook hacia `http://192.168.0.51:5678/webhook/soar-alert-to-glpi` en `n8n`. |
| **Trivy** | DevSecOps / Seguridad IaC | Escáner *open-source* de Aqua Security para detectar vulnerabilidades (CVE) en imágenes y malas configuraciones en código IaC (Terraform/Kubernetes). | Ejecutado en el pipeline de GitHub Actions (`trivy config`) auditando `terraform/` y `kubernetes/`. |
| **Pipeline (CI/CD)** | DevOps / Automatización | Secuencia automatizada de *jobs* y *steps* disparada por eventos Git (`push`/`PR`) para validar, auditar o desplegar código sin intervención manual. | Workflow `.github/workflows/devsecops-iac-scan.yml` validando HCL y manifiestos en cada commit a `main`. |
| **HCL (*HashiCorp Configuration Language*)** | Infrastructure as Code | Lenguaje declarativo legible por humanos usado por Terraform para definir infraestructura (VMs, redes, reglas) en archivos `.tf`. | Código fuente de infraestructura en `terraform/proxmox/` usado para provisionar `K8S01`. |
| **API REST** | Integración / APIs | Interfaz estándar basada en HTTP (`GET`, `POST`, `PUT`, `DELETE`) para intercambiar datos JSON y ejecutar acciones entre sistemas. | Consumida por `n8n` contra `http://192.168.0.51:8080/apirest.php` para crear incidentes en **GLPI**. |
| **K3s** | Kubernetes / Orquestación | Distribución ligera de Kubernetes certificada por CNCF, empaquetada en un binario único con `containerd` embebido. | Clúster single-node corriendo en la VM `K8S01` (`10.10.30.60`). |
| **Control Plane** | Kubernetes / Arquitectura | Componentes centrales que mantienen el estado deseado del clúster (API Server, Scheduler, Controller Manager, datastore). | Gestiona el agendamiento de cargas y reconciliación en `K8S01`. |
| **Kubelet** | Kubernetes / Agente de Nodo | Agente principal en cada nodo Linux que asegura la ejecución de los contenedores y monitorea disco y memoria del host. | Ajustado en `/etc/rancher/k3s/config.yaml` (`eviction-hard` al `2%`). |
| **Scheduler** | Kubernetes / Control Plane | Componente encargado de asignar Pods nuevos (`Pending`) a nodos saludables según capacidad disponible y *taints*. | Bloqueado hasta limpiar el taint `DiskPressure` en `K8S01`. |
| **CoreDNS** | Kubernetes / Networking | Servidor DNS interno del clúster encargado de resolver nombres de servicios (`kubernetes.default.svc.cluster.local`). | Corre en `kube-system` brindando descubrimiento de servicios entre namespaces. |
| **Namespace** | Kubernetes / Aislamiento | Partición lógica del clúster que aísla cargas de trabajo, permisos RBAC y políticas de red por dominio de cumplimiento. | Separa `prod-cde` (alcance PCI DSS), `argocd` y `monitoring`. |
| **Pod** | Kubernetes / Cómputo | Unidad mínima desplegable que encapsula uno o más contenedores compartiendo IP de red y almacenamiento. | Ejecuta `payment-api` en `prod-cde` y los controladores en `argocd`. |
| **Deployment** | Kubernetes / Cargas | Controlador declarativo que gestiona réplicas de Pods *stateless* y actualizaciones progresivas. | Gestiona `argocd-server`, `argocd-repo-server` y `payment-api`. |
| **StatefulSet** | Kubernetes / Cargas | Controlador para aplicaciones con estado persistente e identidad de red fija. | Ejecuta `argocd-application-controller-0` en `argocd`. |
| **CRD** (*Custom Resource Definition*) | Kubernetes / Extensibilidad | Mecanismo de extensión de la API de Kubernetes para registrar objetos personalizados como nativos. | Habilita `Application` (`argoproj.io`) y `CiliumNetworkPolicy` (`cilium.io`). |
| **Eviction (`Evicted`)** | Kubernetes / Resiliencia | Desalojo forzoso de Pods por parte de Kubelet cuando la memoria o almacenamiento efímero caen bajo el umbral crítico. | Ocurrió en `K8S01` antes de escalar RAM a `12 GiB` y ajustar `eviction-hard`. |
| **Taint & Toleration** | Kubernetes / Agendamiento | Mecanismo de restricción que impide agendar Pods nuevos en nodos enfermos salvo tolerancia explícita. | `node.kubernetes.io/disk-pressure:NoSchedule` aisló a `K8S01` durante presión de disco. |
| **MemoryPressure / DiskPressure** | Kubernetes / Salud del Nodo | Condiciones reportadas por Kubelet cuando la RAM libre o el espacio en disco caen bajo los umbrales de seguridad. | Diagnosticadas vía `kubectl describe node k8s01` durante el despliegue de ArgoCD. |
| **Inodes (Inodos)** | Linux / Filesystem | Estructuras del sistema de archivos que almacenan metadatos; su agotamiento impide crear archivos aun con GB libres. | Auditados con `df -ih /` (`11%` usado) para descartar saturación de metadatos. |
| **CNI** (*Container Network Interface*) | Kubernetes / Networking | Framework de plugins que asigna IPs a los Pods y aplica el enrutamiento y filtrado de red del clúster. | Implementado mediante **Cilium** reemplazando `flannel` en `K8S01`. |
| **eBPF** (*Extended Berkeley Packet Filter*) | Linux / Seguridad Kernel | Motor de ejecución de programas aislados en el kernel Linux para red, seguridad y observabilidad sin `iptables`. | Impulsa el filtrado de paquetes de Cilium y flujos de Hubble en `K8S01`. |
| **Cilium** | Seguridad Cloud-Native / CNI | CNI basado en eBPF que provee microsegmentación L3–L7, balanceo de carga y políticas basadas en identidad. | Aplica `default-deny-all` y `allow-dns-egress` en `prod-cde`. |
| **Hubble** | Observabilidad / eBPF | Capa de observabilidad distribuida sobre Cilium y eBPF para inspeccionar tráfico entre Pods en tiempo real (`ALLOW`/`DROP`). | Desplegado en `kube-system` (`hubble-relay`, `hubble-ui`). |
| **NetworkPolicy (`netpol`)** | Kubernetes / Zero Trust | Recurso firewall nativo de Kubernetes (`networking.k8s.io/v1`) que filtra tráfico L3/L4 de entrada y salida en Pods. | Aplicada desde `gitops/k8s01/security/default-deny-cde.yaml` en `prod-cde`. |
| **CiliumNetworkPolicy (`cnp`)** | Seguridad Cloud-Native / CNI | CRD extendido de Cilium (`cilium.io/v2`) que habilita reglas de firewall L7 (HTTP, DNS, Kafka) e identidad. | Consultado vía `kubectl get cnp -A` para políticas avanzadas de capa 7. |
| **Default Deny All** | Arquitectura Seguridad / PCI DSS | Línea base *Zero Trust* que bloquea todo tráfico entrante y saliente por defecto, habilitando solo flujos autorizados. | Aplicada en `prod-cde` para aislar cargas del entorno de datos de tarjetas. |
| **GitOps** | DevSecOps / Operaciones | Modelo operativo donde Git actúa como única fuente de verdad (*Single Source of Truth*) para infraestructura y seguridad. | Implementado en `K8S01` sincronizando `MJFSysAdmin/Linux-Lab` (`main`). |
| **ArgoCD** | GitOps / Entrega Continua | Controlador declarativo que reconcilia continuamente los manifiestos de Git contra el estado real del clúster. | Application `k8s01-security` sincronizando `gitops/k8s01` automáticamente. |
| **Configuration Drift** | Gobernanza / Cumplimiento | Desviación manual o no autorizada entre el estado en ejecución del clúster y la configuración declarada en Git. | Simulado eliminando manualmente `netpol/default-deny-all` en `prod-cde`. |
| **Self-Healing (`selfHeal`)** | GitOps / Remediación | Capacidad automática de ArgoCD para detectar *drift* y revertir los recursos vivos al estado definido en Git. | Recreó `default-deny-all` en menos de 15 segundos tras el borrado manual. |
| **Prune (`prune`)** | GitOps / Ciclo de Vida | Política de sincronización de ArgoCD que elimina del clúster los recursos cuyos manifiestos fueron borrados de Git. | Habilitada en `k8s01-security` junto con `selfHeal: true`. |

## 11. Ciber-Resiliencia, DR Inmutable y Guardrails de IA (Plus 09)

| Término / Nomenclatura | Ámbito | Definición Técnica | Implementación en el Lab |
| :--- | :--- | :--- | :--- |
| **WORM (*Write Once, Read Many*)** | Almacenamiento Inmutable / Cumplimiento | Modelo de almacenamiento donde los datos escritos no pueden modificarse, sobrescribirse ni eliminarse durante el período de retención configurado. | Aplicado en el bucket MinIO `k8s01-immutable-backups` en `LINUX01` (`192.168.0.51:9000`) por 30 días. |
| **S3 Object Lock (Modo `COMPLIANCE`)** | Storage Cloud / Defensa Ransomware | Nivel máximo de bloqueo S3 que impide borrar versiones o acortar la retención incluso para administradores `root` hasta su vencimiento. | Validado con `mc rm --version-id` usando `MINIO_ROOT_USER` rechazado (`WORM protected and cannot be overwritten`). |
| **Delete Marker** | Versionado S3 | Marcador generado al ejecutar un `DELETE` sin `VersionID` que oculta el objeto en listados normales preservando intacta la versión protegida. | Verificado (`0ad5ea9e-...`) y purgado manteniendo íntegro el `VersionID 188a15d4-701f-4761-9d3d-499a476a87a5`. |
| **Velero** | Kubernetes / Disaster Recovery | Herramienta *open-source* para respaldar, restaurar y migrar recursos de la API de Kubernetes y volúmenes persistentes hacia storage S3. | Desplegado en `K8S01` (`v1.15.0` + `velero-plugin-for-aws:v1.11.0`) vía ArgoCD GitOps (`Synced / Healthy`). |
| **BSL (*BackupStorageLocation*)** | Kubernetes / CRD Velero | Recurso personalizado que vincula Velero con un bucket y prefijo S3 destino para almacenar los artefactos de respaldo. | Configurado como `minio-worm-vault` (`Available`, prefijo `k8s01-cluster`) apuntando a `192.168.0.51:9000`. |
| **Node Agent (`node-agent`)** | Kubernetes / DaemonSet Velero | Agente ejecutado en cada nodo encargado de respaldar a nivel de sistema de archivos los volúmenes montados en Pods. | Activo (`1/1`) en `K8S01` junto al pod controlador principal `velero`. |
| **Server-Side Apply & `upgradeCRDs: false`** | Kubernetes / Helm y ArgoCD | Aplicación de CRDs extensos directamente en el API Server y desactivación de hooks de actualización de Helm para evitar imágenes obsoletas. | CRDs de Velero `v1.15.0` aplicados con `--server-side` y `upgradeCRDs: false` evitando el hook `bitnami/kubectl:1.37`. |
| **Endpoint Drift** | Networking / Gobernanza IaC | Desviación entre direcciones IP declaradas en manifiestos y los endpoints reales accesibles en la infraestructura. | Corregidas referencias obsoletas `10.10.30.20:9000` hacia el endpoint activo `LINUX01` (`192.168.0.51:9000`). |
| **Clean-Room Restore** | Ciber-Recuperación / GameDay | Restauración de backups en un namespace aislado (`default-deny`) para auditar integridad antes de reincorporar servicios a producción. | Diseñado como simulacro Fase 4 aislando workloads recuperados mediante `CiliumNetworkPolicy`. |
| **HITL (*Human-in-the-Loop*) y OWASP LLM** | Seguridad IA / Gobernanza SOAR | Controles de seguridad (`LLM01`, `LLM02`, `LLM06`) que exigen aprobación humana explícita antes de ejecutar remediaciones automatizadas. | Diseñado en flujos SOAR con `n8n` mediante aprobaciones interactivas en Telegram y sanitización de tokens/PII. |
