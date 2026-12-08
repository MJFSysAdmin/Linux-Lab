## Stage 04 — Descubrimiento Automático y Zabbix Agent 2 (7.0.32)

### Descubrimiento de red y acciones
- **Regla:** `Lab Subnet` (`10.10.10.1-254`, chequeo `Zabbix agent` TCP `10050`).
- **Acciones:** `Auto discovery. Linux servers.` (`Received value contains Linux` -> `Linux servers` + `Linux by Zabbix agent`) y `Auto-add Windows Zabbix Agent` (`Received value contains Windows` -> `Discovered hosts` + `Windows by Zabbix agent`).

### Agentes Windows (`zabbix_agent2-7.0.32-windows-amd64-openssl.msi`)
- Desplegados en `DC01.corp.marcelolab.local` (`10.10.10.10`), `MF000001.corp.marcelolab.local` (`192.168.0.124`) y `MF000002.corp.marcelolab.local` (`10.10.10.100`) con `Zabbix Agent 2` en `Running` (`Automatic`) y regla de firewall `Zabbix Agent 2 (TCP 10050)` en perfil `Domain`.
