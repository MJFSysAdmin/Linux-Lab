# Plus 08 — Hybrid Cloud & Perimeter Security (`AWS-SIM01` + `FGT-LAB01`)

Expansión **Lab ++** sobre `proxmox01` orientada a validar arquitectura híbrida AWS mediante Infrastructure-as-Code (Terraform + LocalStack) y seguridad perimetral empresarial con FortiGate NGFW.

## Arquitectura Planeada

| Nodo | IP / Segmento | Stack | Objetivo Técnico |
| :--- | :--- | :--- | :--- |
| **`AWS-SIM01`** | `10.10.30.70` (VLAN 30) | Ubuntu 26.04 + Docker + LocalStack | Simulación local de servicios AWS (VPC, EC2, S3, IAM) gestionados 100% con Terraform (`aws` provider). |
| **`FGT-LAB01`** | WAN `192.168.0.x` / LAN `10.10.x.x` | FortiGate VM64 KVM (Eval) | Firewall de próxima generación (NGFW), segmentación inter-VLAN, políticas UTM y Syslog hacia `SIEM01`/`LINUX01`. |

## Checklist de Implementación

- [ ] **Bloque A (`AWS-SIM01`):** Aprovisionar VM en `proxmox01` vía Terraform y levantar LocalStack en Docker (`:4566`).
- [ ] **Bloque A (IaC AWS):** Crear módulo `terraform/aws-localstack/` con VPC, subred pública/privada, Security Group, bucket S3 y EC2 simulada.
- [ ] **Bloque B (`FGT-LAB01`):** Importar imagen KVM de FortiGate en `proxmox01`, configurar interfaces WAN/LAN y acceso HTTPS/SSH.
- [ ] **Bloque B (Telemetría & SOAR):** Configurar envío de logs de seguridad de FortiGate hacia `SIEM01` / `n8n` y documentar evidencias.
