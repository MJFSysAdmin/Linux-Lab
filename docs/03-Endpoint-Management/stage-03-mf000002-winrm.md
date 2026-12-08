## Stage 03 — Validación WinRM y auditoría remota de `MF000002` (`WIN11-01`)

### Hallazgos y resolución
- **Identidad en Proxmox vs. SO:** la VM 100 en `proxmox01` figura como `WIN11-01` en `noVNC`, pero su hostname en el dominio `corp.marcelolab.local` es `MF000002` (MAC `BC:24:11:6C:9B:A1`), obteniendo IP `10.10.10.100`, gateway `10.10.10.1` y DNS `10.10.10.10` por DHCP en `vmbr1` (`10.10.10.0/24`).
- **Bloqueo de WinRM (TCP 5985):** el servicio `WinRM` estaba `Running` con listener HTTP activo en `10.10.10.100:5985`, pero las reglas entrantes de Windows Defender Firewall (`WINRM-HTTP-In-TCP` / `WINRM-HTTP-In-TCP-NoScope`) estaban deshabilitadas (`Enabled = False`) para el perfil `Domain`.
- **Corrección aplicada:** se habilitaron `WINRM-HTTP-In-TCP` y `WINRM-HTTP-In-TCP-NoScope` con alcance al perfil `Domain` en `MF000002`.

### Verificación desde `DC01`
- `Test-NetConnection -ComputerName MF000002.corp.marcelolab.local -Port 5985` -> `TcpTestSucceeded : True`
- `Test-WSMan -ComputerName MF000002.corp.marcelolab.local` -> `Stack: 3.0`
- `Invoke-Command` -> ejecutado remotamente desde `DC01`, confirmando `Microsoft Windows 11 Enterprise Evaluation (10.0.26300)`, último arranque `12/7/2026 5:23:35 AM` y perfiles de firewall `Domain:True | Private:True | Public:True`.
