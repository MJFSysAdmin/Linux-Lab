# Apéndice: Lab ++ — Hybrid Cloud (AWS) & Enterprise NGFW (FortiGate-VM)

Extensión paralela e independiente del **Lab Base (`Stages 01–07`)** y del **Lab Plus (`Plus 01–07`)**, enfocada en integrar **nube híbrida AWS** y **seguridad perimetral comercial con Fortinet** sobre **`proxmox01`** (`192.168.0.50`).

## 1. Diferencia de Alcance: Lab Plus vs. Lab ++

| Iniciativa | Documento Maestro | Enfoque Principal | Estado |
| :--- | :--- | :--- | :--- |
| **Lab Plus (`Plus 01–07`)** | `docs/appendix-lab-plus.md` | Infraestructura on-prem (`corp.marcelolab.local`): pfSense, Keycloak/Vault, Wazuh SIEM, GLPI, SOAR `n8n`, Hardening/DR (`BACKUP01`) y Kubernetes SRE/DevSecOps (`K8S01`). | ✅ Completado (`Plus 01–07`) |
| **Lab ++ (`AWS + Fortinet`)** | `docs/appendix-lab-plusplus.md` | Extensión híbrida Cloud + NGFW comercial: **FortiGate-VM** en Proxmox, túneles **VPN IPSec** hacia **AWS VPC** y simulación declarativa de AWS con **LocalStack + Terraform (`AWS-SIM01`)**. | 🟡 Planificado |

## 2. Arquitectura y Componentes del Lab ++

### Track A — Simulación AWS & Hybrid Cloud (`AWS-SIM01` + AWS VPC)
* **Objetivo:** Validar arquitectura AWS (VPC, subredes públicas/privadas, Security Groups, IAM, S3, EC2) 100% con **Terraform** sin costos recurrentes en la nube, dejando el código HCL listo para desplegar tanto contra **LocalStack** (`http://10.10.30.70:4566`) como contra una **VPC real de AWS** (Free Tier).
* **Nodo en Proxmox:** `AWS-SIM01` (`10.10.30.70`, Ubuntu 26.04 LTS + Docker + LocalStack).
* **Código IaC:** `terraform/aws-hybrid/`.

### Track B — Firewall Perimetral Comercial NGFW (`FGT-LAB01`)
* **Objetivo:** Desplegar un firewall empresarial **FortiGate-VM64** sobre KVM en `proxmox01` utilizando la **licencia de evaluación permanente gratuita** de FortiCloud, en paralelo/complemento al perímetro `pfSense` (`FW01`).
* **Capacidades clave:**
  * Políticas NGFW, NAT/VIP y segmentación entre VLANs del laboratorio.
  * Túnel **VPN IPSec Site-to-Site** conectando el segmento on-prem (`10.10.0.0/16`) con la **VPC de AWS** (`172.31.0.0/16`).
  * Exportación de eventos vía **Syslog** hacia `SIEM01` (Wazuh) y automatización de triaje con `n8n` (`LINUX01`).

## 3. Hoja de Ruta de Ejecución (`Lab ++`)

* [ ] **Paso 1 (`AWS-SIM01`):** Aprovisionar VM en `proxmox01` vía Terraform y levantar LocalStack en Docker (`:4566`).
* [ ] **Paso 2 (`Terraform AWS`):** Crear módulo `terraform/aws-hybrid/` (VPC, subredes, Security Groups, bucket S3 e instancia EC2) y ejecutar `terraform apply` contra `AWS-SIM01`.
* [ ] **Paso 3 (`FGT-LAB01`):** Descargar imagen `FGT_VM64_KVM` desde FortiCloud, importar disco en `proxmox01`, activar licencia gratuita de evaluación y configurar interfaces WAN/LAN.
* [ ] **Paso 4 (`VPN IPSec & SIEM`):** Configurar túnel VPN IPSec Site-to-Site hacia AWS VPC y reenvío de logs Syslog de FortiGate hacia `SIEM01` / `LINUX01` (`n8n` + `GLPI`).
