# Plus 04 — ITSM & Ops: Despliegue de GLPI + MariaDB

**Fecha:** 2026-12-14  
**Host:** `LINUX01` (`192.168.0.51`)  
**Stack:** GLPI (`diouxx/glpi:latest`) + MariaDB (`mariadb:10.11`) vía Docker Compose  
**URL:** `http://192.168.0.51:8080`  
**Dominio / Laboratorio:** `corp.marcelolab.local`

---

## 1. Arquitectura en `~/itsm-stack`

El servicio corre en el mismo `docker-compose.yml` que **Uptime Kuma** (`3001:3001`), compartiendo la red interna de Docker y aprovechando las rutas estáticas persistentes en `LINUX01` hacia `10.10.10.0/24` y `10.10.30.0/24`.

- **Base de datos (`glpi-mariadb`):** imagen `mariadb:10.11`, sin exponer el puerto `3306` al host, volumen persistente `./mariadb-data:/var/lib/mysql`.
- **Aplicación (`glpi`):** imagen `diouxx/glpi:latest`, puerto publicado `8080:80` (el puerto `80` ya estaba ocupado en el host), zona horaria `America/Argentina/Buenos_Aires`, volumen persistente `./glpi-data:/var/www/html/glpi`.
- **DNS del contenedor:** primario `10.10.10.10` (`DC01`), fallback `192.168.0.1` (preparado para futura integración LDAP/LDAPS contra Active Directory).
- **Recursos del host (`LINUX01`):** `3.3Gi` RAM (`2.5Gi` libres previos) y `15G` en `/` (`3.0G` libres tras el pull; expansión de disco en `proxmox01` recomendada a futuro).

---

## 2. Puesta en Marcha y Hardening Inicial

- **Asistente web:** conexión a `mariadb` con usuario y base `glpi`.
- **Cuentas por defecto:** deshabilitadas `post-only`, `tech` y `normal` (`ACTIVE: No`); se mantienen activas únicamente `glpi` y `glpi-system`.
- **Limpieza post-instalación:** eliminado `install.php` dentro del contenedor con `sudo docker exec glpi rm -f /var/www/html/glpi/install/install.php`.

---

## 3. Monitoreo en Uptime Kuma

Se agregó como 9.º monitor en `http://192.168.0.51:3001/dashboard`:

| Monitor | Tipo | Target | Estado | Respuesta |
| :--- | :--- | :--- | :--- | :--- |
| **`GLPI (ITSM)`** | `HTTP(s)` | `http://192.168.0.51:8080/` | `Up` (`200 - OK`) | `22 ms` |

---

## 4. Verificación Rápida

- Estado de contenedores: `cd ~/itsm-stack && sudo docker compose ps`
- Espacio en disco en `LINUX01`: `df -h /`
- Confirmar borrado del instalador: `sudo docker exec glpi ls -l /var/www/html/glpi/install/install.php`

## Integración LDAP con Active Directory (`DC01`)

GLPI (`LINUX01`, contenedor `glpi` en `[http://192.168.0.51:8080](http://192.168.0.51:8080)`) quedó integrado con Active Directory (`corp.marcelolab.local`, `10.10.10.10:389`) para autenticación centralizada y gestión de usuarios.

### Parámetros configurados

| Parámetro | Valor |
| --- | --- |
| **Servidor / Puerto** | `10.10.10.10` / `389` (LDAP) |
| **BaseDN** | `DC=corp,DC=marcelolab,DC=local` |
| **RootDN (Service Account)** | `svc_glpi@corp.marcelolab.local` |
| **Connection filter** | `(&(objectClass=user)(objectCategory=person)(!(userAccountControl:1.2.840.113556.1.4.803:=2)))` |
| **Active / Default server** | `Yes` / `Yes` |
| **Perfil administrativo** | `adm-marcef` → `Super-Admin (R)` en `Root Entity` |

### Troubleshooting resuelto

1. **`Invalid credentials (49)` / `data 52e`**: la cuenta `svc_glpi` existía pero la contraseña no coincidía; se reseteó en `DC01` cumpliendo la política de complejidad y se volvió a cargar manualmente en GLPI.
2. **`Bad search filter (-7)`**: se reemplazó el filtro con error de sintaxis por la expresión LDAP válida en una sola línea sin espacios.
3. **`No active LDAP server was found.`**: el directorio estaba en `Active: No` (el test web funcionaba igual, pero bloqueaba la búsqueda y la importación por CLI). Al pasarlo a `Active: Yes`, se ejecutó la sincronización inicial y se importaron las 12 cuentas activas del dominio:

```bash
sudo docker exec -u www-data glpi php /var/www/html/glpi/bin/console ldap:synchronize_users --only-create-new --no-interaction -vvv
```

### Validación funcional

- **Login de dominio y Portal Helpdesk:** acceso verificado con `adm-marcef` contra `DC01 - corp.marcelolab.local`.

![Portal Helpdesk GLPI](glpi-portal-helpdesk.png)

- **Creación de ticket de prueba:** `Ticket 00001 Marcelolab` generado desde el portal de autoservicio.

![Evidencia Ticket 00001 GLPI](glpi-ticket-evidence.png)

## Integración SSO: GLPI (`LINUX01`) ↔ Keycloak (`IAM01`) ↔ Active Directory (`DC01`)

### Arquitectura del flujo
- **Identity Provider (IdP):** Keycloak en `IAM01` (`10.10.30.30` / `https://sso.corp.marcelolab.local`)
- **Realm:** `marcelolab-corp`
- **Directorio de identidades:** Active Directory `DC01` (`10.10.10.10`, `corp.marcelolab.local`)
- **Service Provider (SP):** GLPI `12.0.3` en Docker sobre `LINUX01` (`http://192.168.0.51:8080`)
- **Plugin GLPI:** `singlesignon` (`v2.1.1`)

### 1. Federación LDAP en Keycloak (`User federation → LDAP`)
- **Connection URL:** `ldap://10.10.10.10:389`
- **Bind DN:** `svc_glpi@corp.marcelolab.local`
- **Edit mode:** `READ_ONLY`
- **Users DN:** `DC=corp,DC=marcelolab,DC=local`
- **Username LDAP attribute:** `sAMAccountName`
- **RDN / UUID:** `cn` / `objectGUID`
- **User object classes:** `person, organizationalPerson, user`
- **Search scope:** `Subtree`
- **Sync:** `18 users added, 0 users updated, 0 users removed, 0 users failed.`

### 2. Cliente OIDC en Keycloak (`Clients → glpi-itsm`)
- **Client ID:** `glpi-itsm` (Confidential, Standard flow)
- **Root URL / Web origins:** `http://192.168.0.51:8080`
- **Valid redirect URIs:** `http://192.168.0.51:8080/plugins/singlesignon/front/callback.php/provider/1`

### 3. Proveedor en GLPI (`Setup → Single Sign-on`)
- **Name:** `Keycloak SSO` (`Generic` / `OpenID Connect`)
- **Scope:** `openid profile email`
- **Authorize URL:** `https://sso.corp.marcelolab.local/realms/marcelolab-corp/protocol/openid-connect/auth`
- **Access Token URL:** `https://sso.corp.marcelolab.local/realms/marcelolab-corp/protocol/openid-connect/token`
- **Resource Owner Details URL:** `https://sso.corp.marcelolab.local/realms/marcelolab-corp/protocol/openid-connect/userinfo`
- **Resource Owner Authorization:** `Authorization: Bearer <token>`
- **SSL verify host / peer:** `Off` (lab con certificado autofirmado)
- **Use Email as Login:** `Off`

### Notas de troubleshooting
- **`Invalid parameter: redirect_uri`:** `singlesignon v2.1.1` agrega `/provider/1` al callback.
- **`The login is not valid. Unable to add user.`:**
  - Cargar `E-mail` en AD (`DC01`) y sincronizar en Keycloak.
  - Agregar mapper **User Property** `username → username` (`Add to userinfo: On`) en `glpi-itsm-dedicated`.
  - Dejar `Allow automatic registration` en `Off` para usuarios ya importados por LDAP.
