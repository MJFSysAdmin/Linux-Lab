## Stage 04 — Plan y alcance de monitoreo (`corp.marcelolab.local`)

### Objetivos
- Centralizar métricas de disponibilidad, CPU, memoria, disco y red del hipervisor y los endpoints administrados.
- Aprovechar el acceso WinRM ya validado desde `DC01` (`10.10.10.10`) para desplegar/verificar agentes y recolectores en estaciones Windows sin pasos manuales repetitivos.

### Inventario objetivo inicial
- **Hipervisor / host Linux:** `proxmox01` (`192.168.0.50` / puente `vmbr1` `10.10.10.1`) y estación de trabajo `marce-Latitude-5440` (Ubuntu).
- **Infraestructura de dominio:** `DC01` (`10.10.10.10`, AD DS, DNS, DHCP, GPO).
- **Endpoints Windows (`OU=Workstations`):** `MF000002` (`10.10.10.100`, Ethernet) y `MF000001` (`192.168.0.124`, Wi-Fi).

### Pendientes de definición
- Seleccionar el stack de monitoreo/observabilidad (por ejemplo: Zabbix, Prometheus + Grafana, o agente ligero + logs).
- Definir despliegue automatizado/remoto de agentes y reglas de alertas críticas.
