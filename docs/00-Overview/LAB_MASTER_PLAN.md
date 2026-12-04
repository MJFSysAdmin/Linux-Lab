# Lab Master Plan / Plan Maestro del Laboratorio

**Author:** Marcelo Ferrari · **Target profile:** Senior IT Operations & Service Delivery Leader

## 1. Objective / Objetivo

🇬🇧 Build a modern IT Operations and Service Delivery lab simulating a medium-to-large corporate infrastructure, to maintain skills, practice automation and compliance workflows, create portfolio projects and support consulting.

🇪🇸 Construir un laboratorio de operaciones IT y service delivery que simule una infraestructura corporativa mediana/grande, para mantener skills, practicar automatización y compliance, crear proyectos de portfolio y respaldar consultoría.

## 2. Technology stack / Stack tecnológico

| Area | Technology |
|---|---|
| Virtualization | Proxmox VE |
| Infrastructure | Windows Server 2022, Active Directory, DNS, DHCP |
| Endpoint management | Intune, Entra ID, Autopilot (M365 Developer tenant), SCCM concepts |
| Monitoring | Zabbix, Grafana |
| Security | OpenVAS / Greenbone |
| Automation | PowerShell, Python |
| ITSM | GLPI |
| Documentation | BookStack |

## 3. Phase roadmap / Hoja de ruta

1. Infrastructure foundation (Proxmox, networking, storage, templates)
2. Identity services (AD DS, DNS, DHCP, GPO, OUs)
3. Endpoint management
4. Monitoring
5. Security
6. Automation
7. Portfolio development

## 4. Planned VM inventory / Inventario planificado

| VM | Role | RAM |
|---|---|---|
| DC01 | Windows Server 2022: AD DS, DNS, DHCP, NTP | 4 GB |
| MGMT01 | Windows Server 2022: RSAT, Admin Center, PowerShell, WSUS (optional) | 4 GB |
| LINUX01 | Ubuntu Server: Docker, Portainer, BookStack | 4 GB |
| MON01 | Ubuntu Server: Zabbix, Grafana | 4 GB |
| SEC01 | Ubuntu Server: OpenVAS / Greenbone | 6 GB |
| WIN11-01 / WIN11-02 | Windows 11 clients | 8 GB each |
| Linux client | Ubuntu Desktop | 4 GB |

## 5. Network / Red

| Item | Original plan | Actual (adapted) |
|---|---|---|
| Management subnet | 192.168.100.0/24 | **192.168.0.0/24** (matches the real home LAN) |
| Gateway | 192.168.100.1 | **192.168.0.1** |
| Proxmox host | 192.168.100.10 | **192.168.0.50** |

🇬🇧 The plan assumed a dedicated subnet; the real router uses 192.168.0.0/24, so the plan was adapted. Future option: an isolated internal bridge (`vmbr1`) with NAT, so the `corp.marcelolab.local` domain does not interfere with the home network.

🇪🇸 El plan asumía una subred dedicada; el router real usa 192.168.0.0/24, así que se adaptó. Opción futura: un bridge interno aislado (`vmbr1`) con NAT para que el dominio `corp.marcelolab.local` no interfiera con la red hogareña.

Future VLAN design (not implemented): VLAN10 Management · VLAN20 Servers · VLAN30 Clients · VLAN40 Security · VLAN50 Monitoring.

## 6. Naming convention / Nomenclatura

Corporate-style names, uppercase for hosts: `PROXMOX01`, `DC01`, `MGMT01`, `FS01`, `MON01`, `SEC01`, `WIN11-01`, `WIN11-02`, `LINUX01`. Templates use VM IDs from 9000 (`tpl-<os>`).

## 7. Documentation standard / Estándar de documentación

Every stage ends with: **Lessons Learned · Business Value · Interview Talking Points · Portfolio Evidence**.
