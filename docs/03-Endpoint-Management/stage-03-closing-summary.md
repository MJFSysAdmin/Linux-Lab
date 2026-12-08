## Stage 03 — Cierre de jornada: gestión remota unificada y GPO en `corp.marcelolab.local`

### Estado verificado al cierre
- **`GPO-Workstations-WinRM`:** vinculada a `OU=Workstations,OU=Corp,DC=corp,DC=marcelolab,DC=local` (`Enabled = True`) y validada tras `gpupdate /force`.
- **`MF000002` (`10.10.10.100`, `WIN11-01` en `vmbr1`):** `WinRM` en `Running` / `Automatic`, reglas de firewall entrantes para WinRM habilitadas en `Domain` y auditada remotamente desde `DC01`.
- **`MF000001` (`192.168.0.124`, `Wi-Fi`):** conectada a la LAN Wi-Fi con DNS apuntando a `10.10.10.10` (`DC01`), `WinRM` en `Running` / `Automatic` y auditada remotamente desde `DC01`.
