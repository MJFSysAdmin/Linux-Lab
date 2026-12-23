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
