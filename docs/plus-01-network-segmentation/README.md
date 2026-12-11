# Stage Plus-01: Network Segmentation & Perimeter Firewall (`FW01`)

## 1. Objetivo e Infraestructura Desplegada

Migración del enrutamiento plano basado en `proxmox01` hacia un firewall perimetral dedicado (**pfSense CE 2.7.2-RELEASE**, VMID `200`, `FW01.corp.marcelolab.local`) con segmentación mediante **VLANs IEEE 802.1Q** sobre `vmbr1` (`bridge-vlan-aware yes`).

| Parámetro | Especificación |
| :--- | :--- |
| **Nodo / VMID** | `FW01` (VMID `200` en `proxmox01`) |
| **Sistema Operativo** | FreeBSD / pfSense CE `2.7.2-RELEASE` (amd64, ZFS) |
| **Recursos** | 2 vCPU (`host`), 2048 MiB RAM, 20 GiB VirtIO SCSI |
| **WAN (`vtnet0`)** | `vmbr0` (`192.168.0.147/24`, uplink LAN de gestión) |
| **Trunk LAN (`vtnet1`)** | `vmbr1` (`bridge-vlan-aware yes`, `bridge-vids 2-4094`) |

---

## 2. Arquitectura de Segmentación por VLAN

| Interfaz | VLAN Tag | Subred | Gateway | Propósito |
| :--- | :--- | :--- | :--- | :--- |
| **WAN (`vtnet0`)** | Untag | `192.168.0.0/24` | `192.168.0.1` | Salida WAN y gestión desde `marce-Latitude-5440` |
| **LAN (`vtnet1`)** | Nativa | `10.10.10.0/24` | `10.10.10.1` | Core (`DC01`, `MON01`, `SEC01`, endpoints) |
| **SOC_SIEM (`OPT1`)** | `VLAN 20` | `10.10.20.0/24` | `10.10.20.1` | Detección y respuesta (`SIEM01` Wazuh, `SOAR01`) |
| **IAM_ITSM (`OPT2`)** | `VLAN 30` | `10.10.30.0/24` | `10.10.30.1` | Identidad y operaciones (`IAM01`, `ITSM01`) |
| **DMZ_LAB (`OPT3`)** | `VLAN 40` | `10.10.40.0/24` | `10.10.40.1` | Servicios expuestos (`Uptime Kuma` / pruebas) |

---

## 3. Cutover y Políticas Inter-VLAN

1. **Desacoplamiento L2 en `proxmox01`:** Se removió `10.10.10.1/24` de `vmbr1` dejando el bridge en modo L2 puro con `bridge-vlan-aware yes`.
2. **Hardening WAN:** Acceso administrativo restringido desde `192.168.0.0/24` hacia WebConfigurator (`TCP/443`) y subredes `10.10.0.0/16` enrutadas vía `192.168.0.147`.
3. **Aislamiento Inter-VLAN:**
   * `SOC_SIEM (VLAN 20)`: DNS a `10.10.10.10:53`, `HTTPS (443)` a `IAM_ITSM`, bloqueo hacia `LAN net`.
   * `IAM_ITSM (VLAN 30)`: Autenticación AD contra `10.10.10.10`, telemetría Wazuh `1514-1515` hacia `SOC_SIEM`, bloqueo hacia `LAN net`.
   * `DMZ_LAB (VLAN 40)`: DNS a `10.10.10.10:53`, bloqueo estricto hacia `10.10.0.0/16` (*Strict DMZ Isolation*) y salida WAN.

---

## 4. Validación Empírica desde `MON01` (`10.10.10.20`)

```text
10.10.10.1: 2 packets transmitted, 2 received, 0% packet loss, rtt avg 0.244 ms
10.10.20.1: 2 packets transmitted, 2 received, 0% packet loss, rtt avg 0.277 ms
10.10.30.1: 2 packets transmitted, 2 received, 0% packet loss, rtt avg 0.257 ms
10.10.40.1: 2 packets transmitted, 2 received, 0% packet loss, rtt avg 0.320 ms
1.1.1.1:    2 packets transmitted, 2 received, 0% packet loss, rtt avg 18.966 ms
```

---

## 5. Evidencias Visuales

* assets/01-pfsense-wizard-completed.png — Finalizacion del wizard inicial de FW01.
* assets/02-pfsense-vlans-assignments.png — Asignacion trunk y VLANs 20, 30 y 40 en vtnet1.
* assets/03-pfsense-dashboard-interfaces.png — Estado operativo (UP) de todas las interfaces.
* assets/04-pfsense-intervlan-rules.png — Reglas de segmentacion y aislamiento inter-VLAN.
* assets/05-pfsense-Dashboard.png — Vista general del Dashboard de FW01 tras el cutover.

---

## 6. Probe de Inspeccion Web (Stateful NAT y Filtrado)

* **Traduccion NAT Saliente (HTTPS 443):** Sesiones `10.10.10.10:52940 -> 172.172.255.216:443` y `10.10.10.100:59618 -> 172.172.255.218:443` traducidas a `192.168.0.147` en estado `ESTABLISHED:ESTABLISHED`.
* **Gestion Web Autorizada:** Sesion `192.168.0.33:39712 -> 192.168.0.147:443` permitida en `WAN` (`ESTABLISHED:ESTABLISHED`).
* **Filtrado Perimetral:** Descarte automatico de trafico no solicitado mediante `Default deny rule IPv4 (1000000103)` y `Default deny rule IPv6 (1000000105)`.
* `assets/06-pfsense-state-table-web.png` — Tabla de estados activos HTTPS (`ESTABLISHED`) y traduccion NAT en `FW01`.

---

## 7. Apendice: Integracion SNMP en Zabbix (`MON01`)

* **Servicio SNMP en `FW01`:** Habilitado en puerto UDP `161` vinculado exclusivamente a interfaz `LAN` (`10.10.10.1`) con modulos `MIBII`, `Netgraph`, `Host Resources`, `UCD` y `PF`.
* **Monitoreo en `MON01`:** Host `FW01.corp.marcelolab.local` dado de alta con template `pfSense by SNMP`, descubriendo automaticamente interfaces fisicas/VLANs y metricas de estado (`Latest data 152`).
* `assets/07-zabbix-fw01-snmp.png` — Estado operativo `SNMP` en verde y descubrimiento LLD en Zabbix.
