# Enterprise Homelab (`corp.marcelolab.local`) — Cierre de Fase 1: Infraestructura, Monitoreo y Hardening

**Repositorio:** [MJFSysAdmin/Linux-Lab](https://github.com/MJFSysAdmin/Linux-Lab)  
**Hipervisor Base:** Proxmox VE (`proxmox01` — `192.168.0.50`)  
**Estado:** Fase 1 Completada (0 Critical / 0 High en OpenVAS)

![Enterprise Homelab Architecture — Phase 1](assets/enterprise-homelab-phase1-linkedin.jpg)

---

## 1. Resumen Ejecutivo

La primera etapa del proyecto consistió en diseñar, desplegar, monitorear y endurecer un entorno empresarial híbrido bajo el dominio **`corp.marcelolab.local`**. El objetivo técnico fue consolidar una base de infraestructura sobre **Proxmox VE** con administración centralizada mediante **Active Directory**, visibilidad operativa en tiempo real con **Zabbix 7.0** y validación continua de seguridad mediante **OpenVAS GVM**, documentando cada hito como código y runbook reproducible.

---

## 2. Arquitectura e Inventario Desplegado (`7/7` Hosts Activos)

| Host / FQDN | Dirección IP | Sistema Operativo | Rol en la Infraestructura |
| :--- | :--- | :--- | :--- |
| `proxmox01` | `192.168.0.50` | Debian / Proxmox VE | Hipervisor principal, enrutamiento NAT y puente de red. |
| `DC01.corp.marcelolab.local` | `10.10.10.10` | Windows Server | Controlador de Dominio (AD DS), DNS interno, GPO y WinRM. |
| `MON01.corp.marcelolab.local` | `10.10.10.20` | Ubuntu Server | Servidor **Zabbix 7.0** con frontend Apache2 bajo HTTPS/HSTS. |
| `SEC01.corp.marcelolab.local` | `10.10.10.21` | Ubuntu Server | Escáner de vulnerabilidades **OpenVAS / GVM v28.8.1**. |
| `MF000001.corp.marcelolab.local` | `192.168.0.124` | Windows 11 Enterprise Eval | Endpoint físico unido al dominio (121+ métricas activas). |
| `MF000002.corp.marcelolab.local` | `10.10.10.100` | Windows 11 Enterprise Eval | Endpoint virtualizado en `proxmox01` unido al dominio. |
| `aux-node-01` | `192.168.0.51` | Linux | Nodo auxiliar monitoreado por disponibilidad ICMP. |

---

## 3. Hitos Técnicos Completados (Stages 01 – 04)

### Stage 01 & 02 — Virtualización, Red e Identidad (`proxmox01` & `DC01`)
* Despliegue de red interna segmentada (`10.10.10.0/24`) conectada mediante NAT/bridge en `proxmox01` hacia la red local (`192.168.0.0/24`).
* Implementación de **Active Directory Domain Services** en `DC01`, unión de equipos Windows 11 (`MF000001`, `MF000002`) y habilitación de administración remota segura vía **PowerShell Remoting / WinRM**.

### Stage 03 — Monitoreo Centralizado (`MON01` — Zabbix 7.0)
* Integración del **100 % de los hosts (7/7)** utilizando **Zabbix Agent / Agent 2** (checks activos y pasivos) y monitoreo ICMP.
* Resolución de conectividad NAT entre segmentos (`10.10.10.20` -> `192.168.0.50` -> `192.168.0.124`) mediante ajuste de `Server` y `ServerActive` en `zabbix_agent2.conf` y alineación de FQDNs.

### Stage 04 — Auditoría de Vulnerabilidades (`SEC01`) y Hardening
* Ejecución de escaneo integral **`Full Lab Scan (7 Hosts) - Marcelo Lab`** en OpenVAS GVM, alcanzando **0 hallazgos Critical y 0 High**.
* **Remediaciones aplicadas:**
  1. **Estandarización TLS 1.2+:** Deshabilitación de `TLS 1.0` y `TLS 1.1` (Server y Client) en `SCHANNEL\Protocols` en `DC01`, `MF000001` y `MF000002`, mitigando alertas en RDP (`3389/tcp`).
  2. **Cifrado de Transporte en Zabbix Web (`MON01`):** Generación de certificado X.509 (`zabbix.corp.marcelolab.local`), configuración de VirtualHost SSL/TLS 1.2+ (`443/tcp`), cabecera `Strict-Transport-Security` (HSTS) y redirección desde `80/tcp`.
  3. **Hardening RPC:** Configuración de `RestrictRemoteClients = 1` en `HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Rpc` y reglas de firewall acotadas para reducir la superficie de enumeración DCE/RPC (`135/tcp`).

---

## 4. Documentación Relacionada y Próxima Fase (`Lab Plus`)

* **Detalle Técnico Stage 04:** [`docs/04-Monitoring-And-Hardening/stage-04-closing-summary.md`](04-Monitoring-And-Hardening/stage-04-closing-summary.md)
* **Roadmap de Expansión SOC (`Lab Plus`):** [`docs/appendix-lab-plus.md`](appendix-lab-plus.md) — Matriz consolidada de 15 dominios (SIEM con Wazuh/Elastic, EDR con OpenEDR, Firewall con pfSense, SOAR con Shuffle/n8n e IAM con Keycloak) para la Fase 2 del laboratorio.