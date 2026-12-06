# Screenshot index / Índice de capturas

Evidence for the stage documents. Review each image for credentials before publishing.
Evidencia para los documentos de cada etapa. Revisá cada imagen antes de publicar.

| File | Stage | What it shows / Qué muestra |
|---|---|---|
| `01-stage01-proxmox-login.png` | 01 · Day 1 | Proxmox VE login screen / Pantalla de login |
| `02-stage01-datacenter-summary.png` | 01 · Day 1 | Datacenter summary: node online, 16 CPUs, ~62 GiB RAM, 442 GiB storage |
| `03-stage01-apt-repositories.png` | 01 · Day 3 | Enterprise repos disabled, no-subscription enabled |
| `04-stage01-template-9000-hardware.png` | 01 · Day 5 | VM 9000 hardware: Cloud-Init drive, VirtIO SCSI, agent-ready |
| `05-stage01-linux01-cloud-init.png` | 01 · Day 5 | LINUX01 Cloud-Init: user, SSH key label, static IP (no password) |
| `06-stage01-backup-and-restore-tasks.png` | 01 · Day 6 | Backup file (3.07 GiB) and Backup/Restore tasks in OK |
| `07-stage01-backup-job-list-before-fix.png` | 01 · Day 6 | Job list showing `sun 01:00` (troubleshooting incident 17) |
| `08-stage01-backup-job-general.png` | 01 · Day 6 | Job General tab: ZSTD, Snapshot, `sun 03:00`, VM 101 selected |
| `09-stage01-backup-job-retention.png` | 01 · Day 6 | Retention: Keep Last 4 |
| `10-stage01-backup-job-list-after-fix.png` | 01 · Day 6 | Job list after saving: `sun 03:00`, next run 2026-12-06 |
| `11-stage01-linux01-options-start-at-boot.png` | 01 · Day 6 | LINUX01 options: Start at boot = Yes, guest agent enabled |
| `12-stage02-win2025-vm9001-summary-ip.png` | 02 | VM 9001 running; guest agent reports IP 192.168.0.52 |
| `13-stage02-win2025-windows-update.png` | 02 | Windows Update on the template (2026-11 cumulative update) |
| `14-stage02-win2025-dism-component-cleanup.png` | 02 | DISM component cleanup in progress (5.8%); superseded by 15 |
| `15-stage02-win2025-dism-completed.png` | 02 | DISM completed successfully, image version 10.0.26100.33822 |
| `16-stage02-win2025-rdp-enabled.png` | 02 | RDP session to the template VM after enabling Remote Desktop |
| `17-stage02-template-9001-backup.png` | 02 | Backup `vzdump-qemu-9001` (vma.zst) of the generalized template; DC01 cloned and running |
| `18-stage02-dc01-adds-install-progress.png` | 02 | RDP to DC01 (10.10.10.10): AD DS role installation at 24% |
| `19-stage02-dc01-server-manager-all-servers.png` | 02 | Server Manager on DC01 (10.10.10.10): server online, recent events including DHCP-Server entries logged during the role install |
| `20-stage02-dc01-dhcp-console-scope.png` | 02 | DHCP console: scope `[10.10.10.0] Lab-10.10.10` with address pool, leases, reservations, scope options |
| `21-stage02-dc01-gpmc-gpo-list.png` | 02 | Group Policy Management: the three lab GPOs plus the two default ones, all enabled |
| `22-stage02-dc01-aduc-structure-computer-in-default-container.png` | 02 | AD Users and Computers: `Corp` OU tree, and computer `MF00001` still in the default *Computers* container (GPOs linked to `Workstations` do not reach it) |

Notes / Notas:
- Not included (redundant or contained input mistakes): SSH key edit dialog, a duplicate Backup General tab, a duplicate LINUX01 Cloud-Init view, the Windows diagnostic-data setup screen.
- Not included on purpose: the `slmgr /dlv` window (shows the Installation ID and a partial product key). If you publish it, blur those lines first.
- Captures 17, 18 and 19 were cropped to remove browser chrome or a half-cut tab.
