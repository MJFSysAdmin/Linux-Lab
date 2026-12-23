# Lab ++ — Bitácora Técnica de Implementación (`AWS-SIM01` & `FGT-LAB01`)

Registro paso a paso de comandos, decisiones de arquitectura y validaciones ejecutadas durante la expansión **Lab ++** sobre `proxmox01`.

---

## Paso 1 — Aprovisionamiento declarativo de `AWS-SIM01` (Terraform + Proxmox)

* **Objetivo:** Crear la máquina virtual que alojará el simulador de APIs de AWS (**LocalStack** en Docker) reutilizando el proveedor `bpg/proxmox` y el template Cloud-Init `9000`.
* **Diseño de red y recursos:** `VMID 3070`, IP estática `10.10.30.70/24` en `vmbr1` (VLAN 30), gateway `10.10.30.1`, DNS interno `10.10.10.10` (`corp.marcelolab.local`), 2 vCPUs, 4 GB RAM y 40 GB en `local-lvm`.
* **Archivo creado:** `terraform/proxmox/aws-sim-node.tf`
* **Validación previa (`terraform plan`):** Verifica contra la API de `proxmox01` que se agregará únicamente el recurso `proxmox_virtual_environment_vm.aws_sim01` sin modificar `K8S01` (`VMID 3060`).
* **Resolución de autenticación:** Se verificó que `iac-token` existía sin expiración (`expire = 0`), pero el secreto en `terraform.tfvars` estaba desincronizado. Se rotó el API Token en `proxmox01` (`pveum user token remove/add terraform@pve iac-token --privsep 0`) y se actualizó `terraform.tfvars` (archivo excluido en `.gitignore`).
* **Control de *drift* y despliegue (`terraform apply -target`):** Al ejecutar `terraform plan`, se detectó un *drift* heredado del template `9000` en `K8S01` (`discard = "on"`, `iothread = true`). Para no alterar la VM productiva de Kubernetes (`VMID 3060`), se ejecutó `terraform apply -target=proxmox_virtual_environment_vm.aws_sim01`, aprovisionando exclusivamente `AWS-SIM01` (`VMID 3070`, IP `10.10.30.70`).
* **Validación SSH (`labadmin`) e instalación de Docker + LocalStack:** Se verificó la cuenta estándar del template (`uid=1000(labadmin)`), se configuró autenticación por llave pública SSH y permisos `sudo`, manteniendo desacoplada la capa de infraestructura (`Terraform` + `Cloud-Init`) de la capa de aplicación (`Docker Compose`). Se instaló `docker.io` y `docker-compose-v2`, desplegando `localstack/localstack:latest` con persistencia en `/opt/localstack/data` y gateway API en `http://10.10.30.70:4566`.
* **Estado del Paso 1:** ✅ Completado (`Container localstack-aws Started` y `_localstack/health` respondiendo en `10.10.30.70:4566`).
* **Incidencia de licencia en LocalStack (`exit code 55`) y migración a Moto Server:** La imagen `localstack/localstack:2026.12.0` exigió `LOCALSTACK_AUTH_TOKEN` obligatorio y rechazó `PERSISTENCE=1` sin suscripción Pro. Para garantizar operación 100% autónoma, reproducible y libre de tokens externos en el lab, se reemplazó el contenedor por `motoserver/moto:latest` (`aws-sim-moto`) mapeando el puerto `4566:5000` sobre `AWS-SIM01` (`10.10.30.70`).
* **Estado del Paso 1:** ✅ Completado (`aws-sim-moto` activo en `http://10.10.30.70:4566`).

---

## Paso 2 — Despliegue de arquitectura híbrida AWS en Moto Server (`terraform/aws-hybrid/`)

* **Objetivo:** Aprovisionar de forma declarativa una VPC híbrida (`172.31.0.0/16`), subredes pública/privada, Security Group *stateful*, bucket S3 de auditoría y una instancia EC2 (`172.31.2.10`) apuntando al gateway simulado `http://10.10.30.70:4566`.
* **Validación de reglas AWS (`terraform plan`):** El provider `hashicorp/aws` rechazó `name = "sg-hybrid-internal"` porque el prefijo `sg-` está reservado por AWS para IDs de sistema. Se corrigió a `marcelolab-hybrid-internal-sg` para cumplir con la política de nomenclatura de AWS EC2.
* **Despliegue ejecutado (`terraform apply`):** Se aprovisionaron 6 recursos en el entorno simulado (`aws-sim-moto` en `10.10.30.70:4566`): VPC `marcelolab-hybrid-vpc` (`vpc-11df09d0303c9e133`, CIDR `172.31.0.0/16`), subred pública (`172.31.1.0/24`), subred privada (`172.31.2.0/24`), Security Group `marcelolab-hybrid-internal-sg` (ingress SSH/HTTPS/ICMP desde `10.10.0.0/16`), bucket S3 `marcelolab-hybrid-audit-logs` e instancia EC2 `aws-app-node01` (`172.31.2.10`).
* **Estado del Paso 2:** ✅ Completado (`terraform state` aislado en `terraform/aws-hybrid/`).

---

## Punto de Control Git — Versionado de Pasos 1 y 2

* **Auditoría `.gitignore`:** Se verificó la exclusión de `*.tfstate`, `*.tfvars` y directorios `.terraform/` antes de confirmar cambios en el repositorio `MJFSysAdmin/Linux-Lab`.
* **Artefactos versionados:** `terraform/proxmox/aws-sim-node.tf`, `terraform/aws-hybrid/providers.tf`, `terraform/aws-hybrid/main.tf`, `.terraform.lock.hcl` y `docs/lab-plusplus-runbook.md`.
* **Creación del appliance `FGT-LAB01` (`VMID 3080`):** Se descargó `FGT_VM64_KVM-v7.4.14.M-build2949` desde FortiCloud (*VM Images* → *KVM*), se importó `fortios.qcow2` en `local-lvm` (`scsi0`), se aprovisionó un segundo disco dedicado de `30 GB` (`scsi1`) como `logdisk` y se configuraron las interfaces VirtIO (`port1` en `vmbr0` WAN y `port2` en `vmbr1` LAN trunk) con consola serial habilitada.
* **Saneamiento de disco (`ref: 16`), licencia FGVMEV y acceso SSH por llave pública (`FGT-LAB01`):** Se ejecutó `execute disk scan 16` sobre `/dev/sdb` (`30.0 GiB`), se activó la licencia gratuita *FGVMEV License* (`FGVMEVOJEWWVRB5F`) en FortiOS `v7.4.14 build2949` (`1 vCPU`, `2 GiB RAM`) y se validó acceso SSH sin contraseña (`ssh-public-key1` `marce-lab`).
* **Estado del Paso 3:** ✅ Completado (`FGT-LAB01` operativo, licenciado y con presupuesto libre de 1 interfaz, 2 rutas y 3 políticas).
- **Túnel IPSec Site-to-Site (`FGT-LAB01` ↔ `AWS-SIM01` / `172.31.0.0/16`):** Se desplegó el gateway VPN `aws-vgw-ipsec` (`strongSwan` sobre Docker en `10.10.30.70` con `auto=start`, interfaz dummy `vpc-gw0` en `172.31.0.1/16`, `rp_filter=0` y reglas XFRM en `DOCKER-USER`) y su contraparte `aws-vpn` en `FGT-LAB01` (`port2` en `10.10.30.254/24` como concentrador VPN dedicado coexistiendo con pfSense en `10.10.30.1`) calibrada al cifrado *low-encryption* de la licencia `FGVMEV` (`des-sha1`, DH Group 2, IKEv1 PSK, `npu-offload disable`). Se validó estado `UP` (`selectors: 1/1`) y conectividad ICMP end-to-end desde `10.10.30.30` hacia `172.31.0.1` (`0% packet loss`, `ttl=63`).
- **Estado del Paso 4:** ✅ Completado (conectividad híbrida LAN-Lab ↔ AWS VPC operativa).

---

## Paso 5 — Persistencia de Enrutamiento, Hardening Granular y Observabilidad Híbrida

- **Objetivo:** Garantizar la persistencia del enrutamiento estático en los nodos Linux de VLAN 30, desplegar un workload privado dentro de la VPC simulada (`172.31.1.10:8080`), restringir las políticas de `FGT-LAB01` bajo el principio de mínimo privilegio y monitorear continuamente el túnel IPSec desde Kubernetes (`k8s01`).
- **Persistencia de ruta estática (`10.10.30.30` y `10.10.30.60` $\rightarrow$ `FGT-LAB01`):**
  - *Problema resuelto:* Los nodos Ubuntu tenían `10.10.30.1` (`pfSense`) como *default gateway*, por lo que sin una ruta específica enviaban el tráfico destinado a `172.31.0.0/16` hacia Internet/pfSense en lugar de hacia el concentrador VPN (`10.10.30.254`). Además, `cloud-init` sobreescribía Netplan al reiniciar.
  - *Acción ejecutada:* Se creó `/etc/cloud/cloud.cfg.d/99-disable-network-config.cfg` (`network: {config: disabled}`) y se agregó `172.31.0.0/16 via 10.10.30.254` en `/etc/netplan/50-cloud-init.yaml` aplicado con `netplan apply` en el host cliente (`10.10.30.30`) y en el nodo Kubernetes (`10.10.30.60`).
- **Workload privado en VPC (`AWS-SIM01` — `10.10.30.70` / `vpc-gw0`):**
  - *Acción ejecutada:* Se asignó la IP secundaria `172.31.1.10/16` a la interfaz dummy `vpc-gw0` y se levantó el contenedor `aws-internal-app` (`python:3.12-alpine` con `--network host`) escuchando en `172.31.1.10:8080` y respondiendo `{"service": "aws-vpc-internal-api", "vpc_cidr": "172.31.0.0/16", "status": "healthy"}`.
  - *Flujo de red:* `10.10.30.30` (HTTP GET) $\rightarrow$ `10.10.30.254` (`FGT-LAB01 port2`) $\rightarrow$ encapsulación IPSec ESP (`aws-vpn`) $\rightarrow$ `10.10.30.70` (`aws-vgw-ipsec` desencapsula XFRM) $\rightarrow$ `172.31.1.10:8080`.
- **Hardening de mínimo privilegio en FortiGate (`FGT-LAB01` — `192.168.0.250`):**
  - *Acción ejecutada:* Se creó el servicio personalizado `TCP-8080` (`config firewall service custom`) y se actualizó la política `ID 1` (`VLAN30-to-AWS-VPC`) reemplazando `service "ALL"` por `set service "PING" "TCP-8080"` con `set logtraffic all` en las políticas `1` y `2`.
  - *Validación (`10.10.30.30` $\rightarrow$ `172.31.1.10`):* `curl http://172.31.1.10:8080` devuelve `200 OK` (`healthy`), mientras que `nc -zv -w 3 172.31.1.10 22` expira por *timeout* al ser descartado (`DROP`) por la política implícita de `FGT-LAB01` antes de entrar al túnel IPSec.
- **Observabilidad Híbrida (`k8s01` `10.10.30.60` $\rightarrow$ `AWS-SIM01` `172.31.1.10:8080`):**
  - *Artefacto creado:* `docs/plus-08-hybrid-cloud/aws-vpc-hybrid-observability.yaml`
  - *Componentes desplegados en namespace `monitoring`:* `Deployment` + `Service` `blackbox-exporter` (`prom/blackbox-exporter:v0.25.0`), `ServiceMonitor` `aws-vpc-hybrid-probe` (sondeo HTTP cada `15s` hacia `http://172.31.1.10:8080`) y `PrometheusRule` `aws-vpn-tunnel-alerts` (alerta crítica `AwsVpcTunnelDown` si `probe_success == 0` durante `1m`).
  - *Validación:* Consulta a la API de Prometheus (`/api/v1/query?query=probe_success`) confirmando `probe_success = 1` en tiempo real a través del túnel IPSec.
- **Estado del Paso 5:** ✅ Completado (enrutamiento persistente, firewall endurecido y monitoreo activo en Prometheus).
