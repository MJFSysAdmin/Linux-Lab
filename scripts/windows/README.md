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

Written without access to a PowerShell host: only a static bracket check was done. **Not yet run.** Always start with `-DryRun`, and take a Proxmox snapshot of DC01 first.
