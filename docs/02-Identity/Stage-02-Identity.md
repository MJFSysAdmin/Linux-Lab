# STAGE 02 — IDENTITY, GROUP POLICY & INTERNAL NETWORK SERVICES
# ETAPA 02 — IDENTIDAD, POLÍTICAS DE GRUPO Y SERVICIOS DE RED INTERNA

- **Author / Autor:** Marcelo Ferrari — Senior IT Operations & Service Delivery Leader
- **Platform / Plataforma:** Proxmox VE 9.3.1 (`proxmox01` · Dell Pro Max, AMD Ryzen, 64 GB RAM)
- **Domain / Dominio:** `corp.marcelolab.local` (NetBIOS: `CORP`)
- **Status / Estado:** Completed & Verified / Completado y Verificado

---

## 1. Executive Summary / Resumen Ejecutivo

🇬🇧 This stage establishes the enterprise identity and internal network foundation for the lab. Active Directory Domain Services (AD DS), DNS, Group Policy Objects (GPO), and DHCP were deployed on `DC01` (Windows Server 2025 Evaluation) over an isolated internal virtual bridge (`vmbr1` · `10.10.10.0/24`) with NAT outbound access. Organizational Units (OUs), role-based security groups, baseline GPOs, privileged account separation (`marcef` vs. `adm-marcef`), and automated PowerShell provisioning scripts were implemented and verified end-to-end against both virtual (`WIN11-01`) and physical (`MF000001 & MF000002`) Windows 11 Enterprise clients.

🇪🇸 Esta etapa establece la base de identidad corporativa y servicios de red interna del laboratorio. Se desplegaron Active Directory Domain Services (AD DS), DNS, Directivas de Grupo (GPO) y DHCP en `DC01` (Windows Server 2025 Evaluation) sobre un puente virtual interno aislado (`vmbr1` · `10.10.10.0/24`) con salida NAT. Se implementaron Unidades Organizativas (OUs), grupos de seguridad por departamento, GPOs base, separación de cuentas privilegiadas (`marcef` vs. `adm-marcef`) y scripts idempotentes en PowerShell, verificados de punta a punta en clientes Windows 11 Enterprise tanto virtuales (`WIN11-01`) como físicos (`MF000001 & MF000002`).

---

## 2. Architecture & Network Design / Diseño de Arquitectura y Red

| Component / Componente | Hostname / ID | Network / IP | Role & Details / Rol y Detalles |
|---|---|---|---|
| **Hypervisor** | `proxmox01` | `192.168.0.50` (`vmbr0`) / `10.10.10.1` (`vmbr1`) | Proxmox VE 9.3.1, persistent IP forwarding & NAT (`lab-nat.service`) |
| **Domain Controller** | `DC01` (VM 110) | `10.10.10.10/24` (`vmbr1`) | Windows Server 2025 Eval · AD DS, DNS, DHCP (`Lab-10.10.10`) |
| **Linux Services** | `LINUX01` (VM 101) | `192.168.0.51/24` (`vmbr0`) | Ubuntu 26.04.1 LTS · Docker Engine, Vaultwarden + Caddy TLS |
| **Virtual Client** | `WIN11-01` (VM 100) | DHCP (`10.10.10.100–200`) | Windows 11 Enterprise Eval · Domain joined (`OU=Workstations`) |
| **Physical Clients** | `MF000001` & `MF000002` (Latitude 5420) | Lab network | Windows 11 Enterprise Eval · Domain joined (`OU=Workstations`) |

### Key Architectural Decisions / Decisiones Clave de Diseño
- **Isolated Lab Subnet (`vmbr1`):** DHCP runs exclusively on `vmbr1` (no physical NIC attached), preventing any DHCP conflict with the home/office LAN router while providing outbound internet access via `POSTROUTING MASQUERADE` on `proxmox01`.
- **Colocated DHCP + Dedicated DNS Credential:** Running DHCP on a Domain Controller is avoided in large production environments; here it was accepted to optimize VM footprint and mitigated by configuring a dedicated non-privileged service account (`CORP\svc-dhcp`) for dynamic DNS registration.
- **Tiered Administrative Access:** Separated daily operational identity (`marcef` in `GG-IT`) from nominal administrative identity (`adm-marcef` in `Domain Admins`) to prevent credential exposure on workstations.

---

## 3. Active Directory & Policy Implementation / Implementación de AD y GPOs

All provisioning scripts were built to be **idempotent**, support `-DryRun`, and avoid hardcoded secrets:

1. **OU & Identity Structure (`scripts/windows/New-LabAdStructure.ps1`):**
   - Root container `OU=Corp,DC=corp,DC=marcelolab,DC=local` protected against accidental deletion.
   - Sub-OUs: `Users` (`HR`, `Finance`, `IT`, `Operations`), `Groups`, `Workstations`, `Servers`, `ServiceAccounts`.
   - Security groups (`GG-HR`, `GG-Finance`, `GG-IT`, `GG-Operations`) and standardized test accounts (`hr.user1/2`, `finance.user1/2`, `it.user1/2`, `operations.user1/2`).
   - Redirected default computer join container via `redircmp` to `OU=Workstations,OU=Corp,DC=corp,DC=marcelolab,DC=local`.
2. **Group Policy Baseline (`scripts/windows/New-LabGpos.ps1`):**
   - `GPO-Workstations-Baseline` → Linked to `OU=Workstations`: enforces screen lock after 15 minutes (`InactivityTimeoutSecs = 900`).
   - `GPO-Corp-LogonBanner` → Linked to `OU=Corp`: displays legal notice caption and warning text prior to logon.
   - `GPO-Users-RestrictControlPanel` → Linked to `OU=HR` and `OU=Finance`: blocks Control Panel access (`NoControlPanel = 1`).
3. **DHCP Scope (`scripts/windows/New-LabDhcp.ps1`):**
   - Scope `Lab-10.10.10` (`10.10.10.100` – `10.10.10.200`, `/24`, 8-day lease), reserving `.1–.99` for static infrastructure.
   - Options: Router `10.10.10.1`, DNS `10.10.10.10`, Domain `corp.marcelolab.local`.

---

## 4. Verification & Evidence / Verificación y Evidencia

- **AD & SYSVOL Health:** `SysvolReady = 1`; `dcdiag /test:sysvolcheck /test:advertising /test:netlogons` passed; `dcdiag /q` returned clean output after initial DFSR convergence.
- **GPO Application:** Confirmed via `gpresult /r` and registry inspection on `MF000001 & MF000002` and `WIN11-01` (`hr.user1` session confirmed Control Panel restriction).
- **DHCP End-to-End:** `WIN11-01` automatically leased `10.10.10.100` (`Get-DhcpServerv4Lease -ScopeId 10.10.10.0`) and registered in domain DNS.
- **Credential Management:** Vaultwarden (`1.37.5`) deployed on `LINUX01` behind Caddy internal TLS (`https://vault.corp.marcelolab.local`) with TOTP 2FA enabled, registration disabled (`SIGNUPS_ALLOWED=false`), and automated daily SQLite backups (`integrity: ok`) synced off-host.

---

## 5. Business Value & Interview Talking Points / Valor de Negocio y Puntos de Entrevista

- **Standardized, Repeatable Infrastructure:** Built idempotent PowerShell automation (`-DryRun` enabled) for AD hierarchy, GPO baselines, and DHCP provisioning—eliminating manual configuration drift.
- **Security & Least Privilege:** Enforced separation between daily user accounts (`marcef`) and Tier-0 administrative accounts (`adm-marcef`), isolated lab traffic on a dedicated virtual bridge, and centralized secrets in a TLS-encrypted self-hosted vault with off-host integrity-verified backups.
- **Real-World Troubleshooting:** Diagnosed and resolved cross-layer issues spanning Linux static routing, Proxmox NAT persistence, Active Directory container inheritance, and DHCP/DNS service integration.
