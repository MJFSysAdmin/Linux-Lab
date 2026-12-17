# n8n — Automatización SOAR y Flujos de Trabajo / SOAR & Workflow Automation

## Español
Despliegue contenedorizado de **n8n** en `LINUX01` (`192.168.0.51`) como motor de orquestación SOAR y automatización operativa para el laboratorio `corp.marcelolab.local`.

### Arquitectura y Parámetros Clave
* **Host / Puerto:** `[http://linux01.corp.marcelolab.local:5678](http://linux01.corp.marcelolab.local:5678)`
* **Persistencia:** SQLite local en `/opt/n8n/data` (`UID 1000:1000`) con `DB_SQLITE_VACUUM_ON_STARTUP=true`.
* **Gestión de Cookies:** `N8N_SECURE_COOKIE=false` para acceso HTTP directo en la LAN del laboratorio sin bloqueo por falta de TLS en el puerto `5678`.
* **Cifrado de Credenciales:** Llave simétrica de 32 bytes (`N8N_ENCRYPTION_KEY`) generada dinámicamente mediante `ansible/soar/deploy_n8n.yaml`.
* **Límites de Recursos:** `1024 MB` RAM máx. / `384 MB` reservada.
* **Respaldo manual en LINUX01:** `/opt/n8n/backup.sh`

---

## English
Containerized deployment of **n8n** on `LINUX01` (`192.168.0.51`) acting as the SOAR orchestration and operational automation engine for the `corp.marcelolab.local` lab.

### Architecture & Key Parameters
* **Host / Port:** `[http://linux01.corp.marcelolab.local:5678](http://linux01.corp.marcelolab.local:5678)`
* **Persistence:** Local SQLite in `/opt/n8n/data` (`UID 1000:1000`) with `DB_SQLITE_VACUUM_ON_STARTUP=true`.
* **Cookie Handling:** `N8N_SECURE_COOKIE=false` to allow direct HTTP access over the lab LAN without browser blocking due to missing TLS on port `5678`.
* **Credential Encryption:** 32-byte symmetric key (`N8N_ENCRYPTION_KEY`) dynamically generated via `ansible/soar/deploy_n8n.yaml`.
* **Resource Limits:** `1024 MB` max RAM / `384 MB` reserved.
* **Manual backup on LINUX01:** `/opt/n8n/backup.sh`
