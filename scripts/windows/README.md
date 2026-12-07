# Windows / Active Directory scripts

## `New-LabAdStructure.ps1`

Creates the directory structure of `corp.marcelolab.local`:

```
Corp
 ├─ Users ── HR · Finance · IT · Operations     (test users hr.user1, hr.user2, ...)
 ├─ Groups ─ GG-HR · GG-Finance · GG-IT · GG-Operations
 ├─ Workstations
 ├─ Servers
 └─ ServiceAccounts
```

- **Idempotent:** existing objects are skipped; safe to re-run.
- **No secrets in the file:** the password for the test users is asked at run time (twice, hidden).
- If the domain password policy rejects the password, `New-ADUser` may leave a disabled account behind. The script removes the account it just tried to create and stops with a clear message, so a re-run starts clean.
- OUs are protected from accidental deletion. Test users are standard accounts with no admin rights.
- Privileged accounts are **not** created here on purpose: create a separate named admin account by hand with its own password.

### Run

On DC01 (RDP clipboard works): open Notepad, paste the script, save as `C:\Lab\New-LabAdStructure.ps1`, then in PowerShell as administrator:

```powershell
powershell -ExecutionPolicy Bypass -File C:\Lab\New-LabAdStructure.ps1 -DryRun   # preview, creates nothing
powershell -ExecutionPolicy Bypass -File C:\Lab\New-LabAdStructure.ps1           # create
```

Parameters: `-Departments`, `-UsersPerDepartment` (default 2), `-TopOU` (default `Corp`), `-DryRun`.

### Test status

Ran on DC01 on 2026-12-05: dry-run, real run (10 OUs, 4 groups, 8 users) and a second dry-run confirming idempotency (every object reported as existing). Always start with `-DryRun`, and take a Proxmox snapshot of DC01 first.

---

## `New-LabGpos.ps1`

Creates the first GPOs and links them. Run **after** `New-LabAdStructure.ps1` (it needs those OUs).

| GPO | Type | Linked to | Setting |
|---|---|---|---|
| `GPO-Workstations-Baseline` | Computer | `OU=Workstations` | Machine inactivity limit (screen lock), 900 s by default |
| `GPO-Corp-LogonBanner` | Computer | `OU=Corp` (inherited by Workstations and Servers) | Legal notice shown before sign-in |
| `GPO-Users-RestrictControlPanel` | User | `OU=HR`, `OU=Finance` | Prohibit access to Control Panel and PC settings |

```powershell
powershell -ExecutionPolicy Bypass -File C:\Lab\New-LabGpos.ps1 -DryRun
powershell -ExecutionPolicy Bypass -File C:\Lab\New-LabGpos.ps1 -BackupPath C:\Lab\GPO-Backups
```

- Idempotent; `-DryRun` changes nothing; `-BackupPath` exports each GPO (can be committed, no secrets).
- Settings are registry values written with `Set-GPRegistryValue`, so GPMC shows them under *Extra Registry Settings*, not as named policies. They also stay in the registry after the GPO is unlinked (they are not "policy" keys): remove them by hand if you undo the lab.
- Domain controllers are not under `OU=Corp`, so none of these GPOs applies to DC01.

### Test status

Ran on DC01 on 2026-12-06 (dry-run and real run): 3 GPOs created, 4 links, backups exported.

Verified on 2026-12-06 on a domain-joined physical laptop (Latitude 5420, computer account in `OU=Workstations`): `gpresult /r` lists `GPO-Workstations-Baseline`, `GPO-Corp-LogonBanner` and the Default Domain Policy, and the registry holds `InactivityTimeoutSecs = 900` and `legalnoticecaption = Authorized use only`. **Still to verify:** the banner at the sign-in screen, and the user policy (sign in as `hr.user1` and open Control Panel).

Lesson: a computer that joins the domain lands in the default `Computers` container, which is not an OU and receives none of these links. Move it (`Move-ADObject`) or redirect new computers once with `redircmp "OU=Workstations,OU=Corp,DC=..."`.

---

## `New-LabDhcp.ps1`

Installs the DHCP role on DC01, authorizes it in Active Directory and creates the scope for the isolated lab network.

| Item | Value |
|---|---|
| Scope | `10.10.10.100` - `10.10.10.200`, mask `255.255.255.0`, lease 8 days |
| Router | `10.10.10.1` (Proxmox, NAT through `vmbr0`) |
| DNS | `10.10.10.10` (DC01) |
| DNS domain | `corp.marcelolab.local` |
| Static range | `.1` - `.99` (servers keep fixed IPs) |

```powershell
powershell -ExecutionPolicy Bypass -File C:\Lab\New-LabDhcp.ps1 -DryRun
powershell -ExecutionPolicy Bypass -File C:\Lab\New-LabDhcp.ps1
```

- Idempotent; `-DryRun` changes nothing. It refuses to run if the computer does not own `10.10.10.10`.
- **Why this is safe on a home network:** the DHCP server only exists on `vmbr1`, a Proxmox bridge with no physical port. DHCP broadcasts do not cross it, so the home router's DHCP is unaffected. Never bridge `vmbr1` to a physical NIC while this server is authorized.
- Authorizing a DHCP server in AD needs Enterprise Admin rights (the default `Administrator` of the forest root has them).

### Test status

Ran on DC01 on 2026-12-06: dry-run and real run. Role installed, server authorized in AD, scope `Lab-10.10.10` active with router, DNS and domain options.

Verified on 2026-12-07: a Windows 11 VM on `vmbr1` (MAC `BC:24:11:6C:9B:A1`) received `10.10.10.100` from the scope; `Get-DhcpServerv4Lease -ScopeId 10.10.10.0` lists it with an 8-day lease.

The first dry-run output was garbled by PowerShell's progress bar; version 2 sets `$ProgressPreference = 'SilentlyContinue'`.

### Optional follow-ups

- Every service start logs two Error events, 1035 and 1036 ("unable to create or lookup the DHCP Users / DHCP Administrators local group"): the security groups were never created because the role was installed from PowerShell. Fix: `Add-DhcpServerSecurityGroup`, then `Restart-Service dhcpserver`, and check that the two events no longer appear. Event 10020 (dynamically assigned IPv6 address, DHCPv6 not used) is harmless here. Server Manager may also show a notification asking to complete the DHCP configuration; it is cosmetic.
- DNS credentials for a DHCP server on a domain controller (event 1056): create a plain service account (`svc-dhcp`, no privileges) and run `Set-DhcpServerDnsCredential` with a credential built from a `SecureString`; `Get-Credential` returns null if its prompt is dismissed. Verified: after `Restart-Service dhcpserver` event 1056 stops appearing.
- Design note: running DHCP on a domain controller is usually avoided in production. Accepted in this lab because there is a single server; document it as a conscious decision.
