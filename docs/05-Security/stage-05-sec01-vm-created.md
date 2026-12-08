# Stage 05 — SEC01 VM Provisioning (`103`)

- **VM ID / Name:** `103` (`SEC01`) on `proxmox01` (`192.168.0.50`)
- **OS / Media:** Ubuntu `26.04.1` Live Server (`ubuntu-26.04.1-live-server-amd64.iso`, `ostype=l26`, `bios=seabios`, `machine=pc`)
- **Compute / Storage / Network:** `2` vCPU (`host`), `4096` MiB RAM (planned target: `6144` MiB per `LAB_MASTER_PLAN.md`), `32G` on `local-lvm` (`scsi0`, `discard=on`, `ssd=1`, `iothread=1`), `virtio` NIC on `vmbr1` (`BC:24:11:D3:CF:79`)
- **Guest Agent / Cloud-Init:** `agent=enabled=1`, `vm-103-cloudinit` on `ide0`
