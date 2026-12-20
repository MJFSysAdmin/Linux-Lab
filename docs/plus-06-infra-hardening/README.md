# Plus 06 — Infrastructure Hardening, DMZ & Immutable Backups

> **Idioma / Language:** Español & English

Módulo de endurecimiento enterprise orientado a estándares **CIS Benchmarks / NIST**, gestión privilegiada en Active Directory (**Windows LAPS + gMSA**), segmentación **DMZ con acceso remoto auditado (Apache Guacamole + OIDC)** y **respaldos inmutables S3 (Object Lock)** sobre la infraestructura híbrida `corp.marcelolab.local`.

---

## 1. Entregable A — Active Directory & Endpoint Hardening (PAM + CIS Benchmarks)

### 🇪🇸 Resumen Técnico
Se eliminaron las credenciales locales estáticas y contraseñas de servicio permanentes mediante **Windows LAPS nativo** y **Group Managed Service Accounts (gMSA)**, acompañados de una baseline de endurecimiento **CIS Benchmark Level 1** desplegada por GPO y auditada continuamente mediante **Wazuh Security Configuration Assessment (SCA)** en `SIEM01` (`10.10.30.40`).

### 🇺🇸 Technical Summary
Static local administrator credentials and hardcoded service account passwords were eliminated using **native Windows LAPS** and **Group Managed Service Accounts (gMSA)**, paired with a **CIS Benchmark Level 1** hardening GPO continuously audited via **Wazuh Security Configuration Assessment (SCA)** on `SIEM01` (`10.10.30.40`).

### Controles Implementados / Implemented Controls
1. **Windows LAPS (Local Administrator Password Solution):**
   - Extensión de esquema AD (`Update-LapsADSchema`) con almacenamiento cifrado en Active Directory (`BackupDirectory = 2`, `ADPasswordEncryptionEnabled = 1`).
   - Política `SEC - Windows LAPS Policy`: contraseñas complejas de **16 caracteres**, rotación automática cada **30 días** y delegación de lectura/auditoría restringida a `Domain Admins`.
   - Verificado en endpoint `MF000001` (`192.168.0.124`) mediante `Invoke-LapsPolicyProcessing` y lectura cifrada desde `DC01` (`Get-LapsADPassword`).
2. **Group Managed Service Account (`gmsa_svc_ops$`):**
   - Generación de **KDS Root Key** en AD (`Add-KdsRootKey`) y provisión de `gmsa_svc_ops` con rotación automática de claves de 240 bits gestionada por AD.
   - Validado en `MF000001` (`Install-ADServiceAccount` / `Test-ADServiceAccount` → `True`).
3. **CIS Benchmark Level 1 Hardening (`SEC - CIS Baseline Hardening` GPO):**
   - **Protocolos y Autenticación:** Deshabilitación de `SMBv1`, exigencia exclusiva de `NTLMv2` (`LmCompatibilityLevel = 5`), protección de proceso `LSA` (`RunAsPPL = 1`), firma obligatoria en clientes `SMB` y `LDAP`, y deshabilitación de `LLMNR` y `AutoPlay`.
   - **UAC, RDP y Auditoría:** Elevación segura de UAC en escritorio seguro, NLA y cifrado alto en RDP, bloqueo de instalación elevada (`AlwaysInstallElevated = 0`), habilitación de `PowerShell ScriptBlock & Module Logging`, y activación con logging de paquetes en los 3 perfiles de `Windows Defender Firewall`.
   - **Account Lockout & Password Policy:** Longitud mínima de 14 caracteres, historial de 24 contraseñas y bloqueo tras 5 intentos fallidos por 15 minutos.
4. **Automatización / Automation Script:**
   - Script interactivo en PowerShell documentado en inglés: [`scripts/windows/Deploy-AD-Hardening-LAPS-gMSA.ps1`](../../scripts/windows/Deploy-AD-Hardening-LAPS-gMSA.ps1).

### Resultados de Cumplimiento / Wazuh SCA Compliance Results (`MF000001`)
Evaluación bajo **CIS Microsoft Windows 11 Enterprise Benchmark v1.0.0** en `SIEM01` (`10.10.30.40`):

| Métrica / Metric | Baseline (`Before`) | Hardened (`After`) | Delta |
| :--- | :---: | :---: | :---: |
| **Passed Checks** | 131 | **163** | **+32** |
| **Failed Checks** | 256 | **224** | **-32** |
| **Not Applicable** | 8 | 8 | 0 |
| **CIS Compliance Score** | **33%** | **42%** | **+9% (+27% rel.)** |

> **Evidencias / Evidence Assets:** `docs/plus-06-infra-hardening/assets/`

---

## 2. Entregable B — Bastión de Acceso Privilegiado & Auditoría OIDC (Completado / Completed)
- **Host & Reverse Proxy:** Despliegue de **Apache Guacamole 1.5.5** (`/opt/guacamole`) en `IAM01` (`10.10.30.30`) detrás de `iam-nginx` (`nginx:1.27-alpine`) bajo `https://bastion.corp.marcelolab.local/guacamole/` con certificado SAN dedicado (`bastion.crt`) y soporte WebSocket.
- **Autenticación Federada (SSO):** Integración OpenID Connect (`guacamole-auth-sso-openid-1.5.5`) contra **Keycloak** (`https://sso.corp.marcelolab.local/realms/marcelolab-corp`, client `guacamole-bastion`), validada mediante truststore JVM personalizado (`cacerts.custom`).
- **Autorización & Persistencia:** `PostgreSQL 16` (`guacamole_db`) con mapeo por `preferred_username` (`adm-marcef`) y contraseña local vacía para exigir autenticación federada vía IdP.
- **Grabación y Trazabilidad de Sesiones:** Captura automática en `/srv/guacamole/recordings` (`${HISTORY_UUID}`) generada por `guacd` (`UID 1000`) con permisos compartidos `2750` (`1000:1001`) y reproducción nativa desde **Settings → History** (`RECORDING_SEARCH_PATH=/recordings`).
- **Video Demo (SSO + Grabación de Sesión RDP):** [bastion-guacamole-sso-demo.mp4](https://github.com/MJFSysAdmin/Linux-Lab/blob/main/bastion-guacamole-sso-demo.mp4)

![Guacamole Audit Playback DC01](assets/plus06-Guac-recording.png)

---

## 3. Entregable C — Respaldos Inmutables S3 WORM & Consola Centralizada ✅
- **Documentación:** [`06-immutable-worm-backups.md`](06-immutable-worm-backups.md)
- **Arquitectura:** Nodo dedicado `BACKUP01` (`10.10.50.10`, VLAN Storage `10.10.50.0/24`) con **MinIO S3 Object Lock (`COMPLIANCE` 7d)**, cifrado cliente **AES-256 Restic** (`systemd` timers), hooks `pg_dumpall` y consola web **Backrest**.

## 4. Entregable D — Full-Stack Disaster Recovery Drill (`RTO` / `RPO`) ✅
- **Documentación:** [`07-disaster-recovery-drill.md`](07-disaster-recovery-drill.md) | **Script:** [`dr-restore-iam01.sh`](../../scripts/linux/dr-restore-iam01.sh)
- **Resultados Verificados:** Reconstrucción completa de `IAM01` (`Keycloak`, `Vault`, `Guacamole`, `PostgreSQL 16`, `Nginx TLS`) sobre `DR-TARGET01` (`10.10.50.99`) desde el snapshot WORM `cd851e73` (`3,603` archivos / `87.535 MiB`). **RTO Neto: 1m 29s (`89s`)** | **RTO Total con RCA DNS: 9m 18s (`558s`)** | **RPO: 24h**.
