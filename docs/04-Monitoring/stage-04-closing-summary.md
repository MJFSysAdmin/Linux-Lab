# Stage 04 — Monitoring & Auto-Discovery Closing Summary / Resumen de Cierre

## Operational State / Estado Operativo
- **Server:** `MON01` (`mon01.corp.marcelolab.local`, `10.10.10.20`) running Zabbix Server 7.0.32, PostgreSQL 18, Apache/PHP-FPM, and `zabbix-agent2` (`Hostname=Zabbix server`).
- **Multi-Subnet Discovery (`Lab Subnet`):** Scans `10.10.10.1-254` and `192.168.0.1-254` using TCP `10050` (`Zabbix agent "system.uname"`), bypassing ICMP restrictions on physical endpoints (`192.168.0.124`).
- **Automated Classification (`Discovery actions`):**
  - `Auto discovery. Linux servers.` -> `Received value contains Linux` -> `Add host` + `Linux servers` + `Linux by Zabbix agent`.
  - `Auto-add Windows Zabbix Agent` -> `Received value contains Windows` -> `Add host` + `Discovered hosts` + `Windows by Zabbix agent`.
- **Windows Agent Rollout (`7.0.32`):** Deployed silently via PowerShell/WinRM across `DC01` (`10.10.10.10`), `MF000001` (`192.168.0.124`), and `MF000002` (`10.10.10.100`) with persistent Domain firewall rules (`TCP 10050`).

---

## Lessons Learned / Lecciones Aprendidas
- Relying on TCP `10050` (`system.uname`) instead of ICMP ping in discovery rules ensures reliable detection across segmented networks and Windows hosts where ICMP Echo is blocked by firewall policy.
- Aligning the local `Hostname` parameter on the Zabbix Server's own `zabbix-agent2` (`Zabbix server`) prevents false passive check errors during self-monitoring.

## Business Value / Valor de Negocio
- **Zero-Touch Onboarding:** New Windows and Linux endpoints are automatically inventoried, grouped by OS, and linked to baseline monitoring templates without manual UI provisioning.
- **Proactive Visibility:** Centralized telemetry across domain controllers, virtual workloads, and physical workstations reduces mean time to detect (MTTD) service degradations.

## Interview Talking Points / Puntos Clave para Entrevistas
- Designed and deployed a Zabbix 7.0 LTS monitoring stack on Ubuntu + PostgreSQL 18 integrated with Active Directory DNS (`zabbix.corp.marcelolab.local`).
- Automated Windows agent installation and firewall compliance across domain endpoints via PowerShell remoting (WinRM).
- Built OS-aware network discovery rules and actions capable of scaling across multiple subnets (`10.10.10.0/24` and `192.168.0.0/24`).

## Portfolio Evidence / Evidencia de Portfolio
- `docs/04-Monitoring/stage-04-discovery-and-agents.md`
- `portfolio/screenshots/stage-04-zabbix-discovery.jpg`
