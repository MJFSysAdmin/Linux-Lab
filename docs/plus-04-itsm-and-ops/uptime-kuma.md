# Plus 04 — ITSM & Ops: Monitoreo de Disponibilidad con Uptime Kuma

**Fecha:** 2026-12-14  
**Host:** `LINUX01` (`192.168.0.51`)  
**Stack:** Uptime Kuma v2 (`louislam/uptime-kuma:2`) vía Docker Compose  
**URL del Dashboard:** `[http://192.168.0.51:3001/dashboard](http://192.168.0.51:3001/dashboard)`  
**Dominio / Laboratorio:** `corp.marcelolab.local`

![Dashboard de Uptime Kuma — corp.marcelolab.local](../../assets/plus-04-itsm-and-ops-uptime-kuma.png)

> *(Ajustar la ruta relativa de la imagen según dónde hayas guardado `plus-04-itsm-and-ops-uptime-kuma.png`.)*

---

## 1. Arquitectura y Conectividad Multi-Subred

Para que `LINUX01` (`192.168.0.0/24`) alcance los servicios internos segmentados detrás de **`FW01` (`pfSense` — `192.168.0.147`)** en **`10.10.10.0/24`** (Core/LAN) y **`10.10.30.0/24`** (Seguridad/IAM), se configuraron rutas estáticas persistentes en Netplan (`/etc/netplan/50-cloud-init.yaml`) y resolución DNS selectiva en Docker (`~/itsm-stack/docker-compose.yml`).

- **Rutas en Netplan (`eth0`, IP `192.168.0.51/24`):**
  - Default via `192.168.0.1`
  - `10.10.10.0/24` via `192.168.0.147`
  - `10.10.30.0/24` via `192.168.0.147`
- **DNS del contenedor `uptime-kuma`:** primario `10.10.10.10` (`DC01`), fallback `192.168.0.1`.
- **Puerto expuesto:** `3001:3001` con persistencia en `./uptime-kuma-data:/app/data`.

---

## 2. Inventario de Monitores Configurados

Intervalo: **60 s**. En servicios HTTPS internos con certificado autofirmado se activó **`Ignore TLS/SSL error for HTTPS websites`**.

| Monitor | Tipo | Target | Subred | Notas |
| :--- | :--- | :--- | :--- | :--- |
| **`proxmox01`** | `HTTP(s)` | `[https://192.168.0.50:8006](https://192.168.0.50:8006)` | `192.168.0.0/24` | Hipervisor Proxmox VE. |
| **`FW01 (pfSense)`** | `HTTP(s)` | `[https://192.168.0.147:443](https://192.168.0.147:443)` | `192.168.0.0/24` | WebGUI firewall perimetral. |
| **`LINUX01`** | `TCP Port` | `192.168.0.51:22` | `192.168.0.0/24` | Servicio `sshd` host Docker. |
| **`DC01`** | `TCP Port` | `10.10.10.10:389` | `10.10.10.0/24` | AD DS / LDAP. |
| **`Zabbix Monitoring`** | `HTTP(s)` | `[https://zabbix.corp.marcelolab.local/zabbix](https://zabbix.corp.marcelolab.local/zabbix)` | `10.10.10.0/24` | `MON01` (`10.10.10.20`). |
| **`SEC01 (OpenVAS Host)`** | `TCP Port` | `10.10.10.21:22` | `10.10.10.0/24` | Web aislada en `127.0.0.1:443` (túnel SSH `-L 8443`). |
| **`IAM01 (Vault / Keycloak)`** | `HTTP(s)` | `[https://10.10.30.30:443](https://10.10.30.30:443)` | `10.10.30.0/24` | Detrás de `443` (`200 - OK`). |
| **`SIEM01 (Wazuh)`** | `HTTP(s)` | `[https://10.10.30.40:443](https://10.10.30.40:443)` | `10.10.30.0/24` | Dashboard (`55000`/`1514` validados). |

---

## 3. Verificación Rápida

- DNS en contenedor: `sudo docker exec uptime-kuma getent hosts zabbix.corp.marcelolab.local`
- Rutas en `LINUX01`: `ip route get 10.10.10.20` y `ip route get 10.10.30.40`
- Conectividad Wazuh: `nc -zv -w 3 10.10.30.40 443 55000 1514`
