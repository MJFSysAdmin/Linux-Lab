# Integración SSO (OIDC) entre GLPI y Keycloak con Federación AD (`corp.marcelolab.local`)

## Arquitectura y Topología
- **Domain Controller (`DC01`):** `10.10.10.10` (`corp.marcelolab.local`) — Fuente de identidad vía LDAP (`sAMAccountName`).
- **Identity Provider (`Keycloak`):** `10.10.30.30` (`https://sso.corp.marcelolab.local/realms/marcelolab-corp`).
- **ITSM (`GLPI` en `LINUX01`):** `192.168.0.51:8080` (contenedor Docker `diouxx/glpi:latest` con plugin `singlesignon`).
- **Flujo SOAR conectado:** Wazuh (`SIEM01`) → Webhook `n8n` (`:5678`) → API REST de GLPI (creación automática de tickets incidentales).

## Configuración Clave Aplicada
1. **Federación LDAP en Keycloak:**
   - `Connection URL`: `ldap://10.10.10.10:389` | `Bind DN`: `svc_glpi@corp.marcelolab.local`
   - `Users DN`: `DC=corp,DC=marcelolab,DC=local` | `Search scope`: `Subtree`
   - `Username LDAP attribute`: `sAMAccountName` | `UUID`: `objectGUID`
2. **Enrutamiento Inter-VLAN y Resolución Backchannel (`LINUX01`):**
   - Ruta estática persistente en Netplan (`/etc/netplan/99-lab-routes.yaml`): `10.10.30.0/24 via 192.168.0.147`.
   - Resolución interna en `itsm-stack/docker-compose.yml` (`extra_hosts`): `sso.corp.marcelolab.local:10.10.30.30` (evitando colisión con `vaultwarden-caddy` en `:443` local).
3. **Mapeo OIDC en GLPI (`Single Sign-on`):**
   - `SSL verify host` / `SSL verify peer`: deshabilitados para certificado interno del lab.
   - `Field mappings`: `Login` mapeado a `$.preferred_username` (`Order: 5`).
   - Autorización asignada en GLPI: perfil `Super-Admin` sobre `Root Entity`.
