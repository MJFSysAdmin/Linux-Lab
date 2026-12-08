# STAGE 02 — TROUBLESHOOTING LOG
# ETAPA 02 — BITÁCORA DE INCIDENTES Y RESOLUCIÓN

| # | Incident / Incidente | Root Cause / Causa Raíz | Resolution / Resolución |
|---|---|---|---|
| 1 | **Loss of RDP access to `10.10.10.10` after workstation reboot** | Manual `ip route add` lived only in volatile kernel memory on the admin laptop. | Persisted static route `10.10.10.0/24 via 192.168.0.50` in NetworkManager profile (`nmcli connection modify ... +ipv4.routes`). |
| 2 | **GPOs not applying to physical client `MF00001`** | Domain join placed the computer object in default `CN=Computers` (not an OU, so GPOs linked to `OU=Workstations` did not apply). | Moved `MF00001` via `Move-ADObject` to `OU=Workstations` and updated default container with `redircmp`. |
| 3 | **DHCP Event ID 1056 (DNS credential warning)** | DHCP service running on DC without dedicated credentials for dynamic DNS updates. | Created `svc-dhcp` in `OU=ServiceAccounts` and bound credentials via `Set-DhcpServerDnsCredential`. |
| 4 | **DHCP Event IDs 1035 & 1036 on service start** | PowerShell role installation did not automatically initialize `DHCP Users` and `DHCP Administrators` security groups. | Executed `Add-DhcpServerSecurityGroup` and restarted `DHCPServer`. |
| 5 | **Half-created AD user on password policy failure** | `New-ADUser` creates a disabled account object before validating password complexity. | Hardened `New-LabAdStructure.ps1` to roll back (`Remove-ADUser`) on password failure and cleanly re-enabled/reset accounts. |
| 6 | **LVM thin-pool overprovisioning warnings during snapshots** | Virtual sum of disks + multiple snapshots exceeded physical pool size (`Data%` actual usage remained ~12–13%). | Verified real utilization with `lvs` / `pvesm status` and pruned obsolete pre-promotion snapshots (`pre-ad`, `pre-promote`). |
| 7 | **Inconsistent physical workstation naming (`MF00001` vs. `MF000002`)** | First physical client was joined with a 5-digit suffix (`MF00001`), breaking the 6-digit standard (`MF000002`). | Renamed host via `Rename-Computer -NewName "MF000001"` using `CORP\adm-marcef`, verified `OU=Workstations` placement, and purged the stale 5-digit DNS A record. |
