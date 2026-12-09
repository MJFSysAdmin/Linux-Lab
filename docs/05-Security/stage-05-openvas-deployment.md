# Stage 05 — Despliegue y Operación Base de OpenVAS (Greenbone Community Edition)

## 1. Arquitectura y Despliegue en `sec01`
* **Host:** `sec01` (`10.10.10.21` — VM 103 en Proxmox VE)
* **Stack:** Greenbone Community Edition (Docker Compose en `~/greenbone-community-edition`)
* **Acceso administrativo:** Túnel SSH local desde estación de administración (`marce-Latitude-5440`) hacia `127.0.0.1:443` en `sec01` (`ssh -L 8443:127.0.0.1:443 administrator@10.10.10.21`), accesible en `https://localhost:8443`.

## 2. Resolución de Incidentes Operativos (Troubleshooting Log)
1. **Conflicto de puerto / protocolo en acceso web:** Se redirigió el túnel SSH al puerto `443` del contenedor `nginx` (`127.0.0.1:443->443/tcp`) habilitando acceso HTTPS directo en `https://localhost:8443`.
2. **Saturación de almacenamiento durante ingesta SCAP/CVE:** `/dev/sda2` alcanzó el `98%` de ocupación (`59G` de `63G`) debido al crecimiento de los volúmenes de PostgreSQL (`pg-gvm`) y feeds (`41.4GB`). Se expandió el disco virtual `scsi0` en Proxmox (`+20 GiB`) y se redimensionó en caliente con `growpart /dev/sda 2` y `resize2fs /dev/sda2`, llevando el filesystem a **`83G`** (`21G` disponibles, `75%` de uso).
3. **Sincronización inicial de feeds (`GVMD_DATA` / `SCAP`):** La creación de tareas requería finalizar el recálculo masivo de puntajes CVSS/CPE en `pg-gvm` (`UPDATE`) para poblar los *Scan Configs* por defecto (`Full and fast`). Una vez completado, los cuatro feeds (`NVT`, `SCAP`, `CERT`, `GVMD_DATA`) quedaron en estado **`Current`**.

## 3. Ejecución y Resultados del Escaneo Base (`Baseline Lab Scan - Marcelo Lab`)
* **Report ID:** `e35929a1-9371-4575-afd1-3b30347bfc29`
* **Configuración:** `Full and fast` | **Filtro:** `apply_overrides=0 levels=chml min_qod=70 result_hosts_only=0`
* **Duración y Estado:** `0:33 h` — **`Done`** (`Wed, Dec 9, 2026 1:36 AM – 2:10 AM UTC`)
* **Hosts evaluados (`4`):** `10.10.10.10` (`DC01`), `10.10.10.20` (`MON01`), `192.168.0.50` (`proxmox01`), `192.168.0.51`.

| Severidad | Cantidad | Detalle Principal |
| :--- | :---: | :--- |
| **Critical / High** | **0** | Sin vulnerabilidades críticas o altas expuestas |
| **Medium** | **3** | Enumeración DCE/RPC (`10.10.10.10:135/tcp`), TLSv1.0/1.1 deprecado en RDP (`10.10.10.10:3389/tcp`), HTTP sin cifrar en Zabbix (`10.10.10.20:80/tcp`) |
| **Low** | **10** | `TCP Timestamps Information Disclosure` y `Weak MAC Algorithm(s) Supported (SSH)` |
| **Closed CVEs** | **7** | 7 CVEs críticos históricos de SMBv2/NTLM verificados como parcheados en `10.10.10.10` |

## 4. Evidencias Capturadas
* ![Baseline Scan en ejecución](assets/05-stage05-baseline-lab-scan-running.png)
* ![Resultados filtrados por severidad](assets/06-stage05-baseline-results.jpg)
* ![Inventario de aplicaciones CPE](assets/07-stage05-baseline-applications.png)
* ![Resumen por host escaneado](assets/08-stage05-baseline-hosts.png)
* ![Reporte finalizado Done](assets/09-stage05-baseline-report-done.png)
* ![Closed CVEs verificados](assets/10-stage05-baseline-closed-cves.png)
