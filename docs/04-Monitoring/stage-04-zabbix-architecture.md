## Stage 04 — Arquitectura de monitoreo con Zabbix (`MON01`)

### Decisión de stack
- **Plataforma:** Zabbix Server + Web Frontend + PostgreSQL + Zabbix Agent 2.
- **Nodo dedicado:** `MON01` (`mon01.corp.marcelolab.local`), desplegado en `proxmox01` sobre el puente interno `vmbr1`.

### Parámetros de red y recursos de `MON01`
- **IPv4 estática:** `10.10.10.20/24`
- **Gateway:** `10.10.10.1`
- **DNS:** `10.10.10.10` (`DC01`)
- **Recursos base:** 2 vCPU, 2–4 GB RAM, 20–30 GB almacenamiento.

### Estrategia de recolección
1. **`MON01` (self-monitoring):** Zabbix Agent 2 local.
2. **`proxmox01`:** monitoreo vía API de Proxmox VE (token de solo lectura) y/o Zabbix Agent 2 en el hipervisor.
3. **`DC01`, `MF00001` y `MF00002`:** despliegue de `Zabbix Agent 2` para Windows administrado remotamente desde `DC01` vía WinRM / GPO, más reglas de firewall de dominio (TCP `10050` para checks pasivos y TCP `10051` hacia `10.10.10.20` para checks activos).
