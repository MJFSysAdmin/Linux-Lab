# Troubleshooting Log / Registro de incidentes — Stage 01

| # | Symptom | Cause | Fix |
|---|---|---|---|
| 1 | `umount: target is busy` on the USB | Nautilus held the mounted folder (found with `lsof`) | `nautilus -q`, or `umount -l`, then continue |
| 2 | `Ventoy2Disk.sh: /dev/sda1 is a partition` | Ventoy needs the whole disk | Use `-i /dev/sda` |
| 3 | Second Ventoy run: "already contains Ventoy 1.1.18" | Install had already succeeded | Use `-u` to upgrade or `-I` only to force reinstall; nothing to do |
| 4 | `cp: ... Ventoy/: Not a directory` | Partition mounted manually at `/mnt/ventoy`, not the GNOME path | Copy to `/mnt/ventoy/` (with `sudo`, exFAT mounted by root) |
| 5 | Web UI unreachable at `192.168.0.50:8006`; ping → *Destination Host Unreachable* | Host not reachable from the workstation at that moment; checks planned: link state, IP on `vmbr0`, AP isolation | Later reachable; **root cause not determined** |
| 6 | `apt update` → `401 Unauthorized` on `enterprise.proxmox.com` | Enterprise repos need a subscription | Disable enterprise repos, add `pve-no-subscription` |
| 7 | Task "Update package database: received interrupt" | Refresh interrupted shortly after boot | Re-run after fixing repositories |
| 8 | *Download from URL*: `301 Moved Permanently` (VirtIO ISO) | Redirect not followed by the GUI downloader | `wget --content-disposition` on the node |
| 9 | Guest agent `inactive` | Commands were run on the **admin laptop**, not the VM | Run inside the VM; enable *QEMU Guest Agent* and power-cycle from Proxmox |
| 10 | Cleanup commands pasted outside the VM | Wrong terminal | Check `hostname`; the script `prepare-linux-template.sh` asks for confirmation |
| 11 | Pasting into the noVNC console | Clipboard unreliable | Use SSH from the workstation |
| 12 | Clone received `.81` instead of the planned `.51` | No static IP in Cloud-Init | Set `ip=…/24,gw=…` and *Regenerate Image* |
