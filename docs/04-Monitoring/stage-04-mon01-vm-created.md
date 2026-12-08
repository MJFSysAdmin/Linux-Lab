## Stage 04 — Creación de VM `102` (`MON01`) en `proxmox01`

### Especificación aplicada
- **VM ID / Nombre:** `102` (`MON01`), tag `monitoring`.
- **OS / Firmware:** `l26`, machine `pc` (`i440fx`), BIOS `seabios`.
- **Cómputo y disco:** 2 vCPU (`host`), 4096 MiB RAM, 32 GiB en `local-lvm` (`scsi0`, `virtio-scsi-single`, `discard=on`, `ssd=1`, `iothread=1`) y disco Cloud-Init en `ide0`.
- **Red y media:** `virtio` en `vmbr1` (ajustado de `vmbr0` a `vmbr1` para la red `10.10.10.0/24`), ISO `local:iso/ubuntu-26.04.1-live-server-amd64.iso` en `ide2`.
