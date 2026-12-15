
---

## Conectividad entre Subredes (Enrutamiento Persistente `LINUX01` ↔ `DC01`)

### Español
Dado que `LINUX01` (`192.168.0.51`) reside en la LAN física/bridged y los servicios core (`DC01` en `10.10.10.10`) operan en la red interna detrás de `FW01` (pfSense, WAN `192.168.0.147`), es indispensable definir una ruta estática persistente y el DNS interno en Netplan para garantizar la autenticación LDAP/Kerberos de GLPI y Keycloak sin perder la configuración tras reiniciar la VM.

#### Pasos Manuales de Referencia (Ubuntu / Netplan)
1. **Deshabilitar sobrescritura de `cloud-init`:**
   `echo "network: {config: disabled}" | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg`
2. **Crear archivo de prioridad `/etc/netplan/99-lab-routes.yaml` (`chmod 600`):**
   Definir la ruta `- to: 10.10.10.0/24` con `via: 192.168.0.147` y agregar `10.10.10.10` bajo `nameservers` con dominio de búsqueda `corp.marcelolab.local`.
3. **Validar y aplicar:**
   `sudo netplan generate && sudo netplan apply`
4. **Automatización Ansible:**
   Ejecutar `ansible/network/persist_static_route.yaml` para replicar esta configuración en otros nodos del laboratorio.

---

### English
Because `LINUX01` (`192.168.0.51`) sits on the physical/bridged LAN while core infrastructure services (`DC01` at `10.10.10.10`) reside on the internal lab subnet behind `FW01` (pfSense, WAN `192.168.0.147`), a persistent static route and internal DNS entry must be configured in Netplan so GLPI and Keycloak maintain LDAP/Kerberos connectivity across reboots.

#### Manual Reference Steps (Ubuntu / Netplan)
1. **Disable `cloud-init` network overrides:**
   `echo "network: {config: disabled}" | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg`
2. **Create high-priority override `/etc/netplan/99-lab-routes.yaml` (`chmod 600`):**
   Configure route `- to: 10.10.10.0/24` with `via: 192.168.0.147` and add `10.10.10.10` under `nameservers` with search domain `corp.marcelolab.local`.
3. **Validate and apply:**
   `sudo netplan generate && sudo netplan apply`
4. **Ansible Automation:**
   Run `ansible/network/persist_static_route.yaml` to standardize inter-VLAN/subnet routing across lab hosts.

---

## Evidencias del Pipeline SOAR (`n8n` → `GLPI`)

* **Arquitectura del Workflow (`n8n`):**  
  ![Workflow SOAR en n8n](./plus-05-n8n-workflow.png)

* **Ejecución Exitosa de Extremo a Extremo (`Alert Webhook` → `Init Session` → `Create Ticket` → `Kill Session`):**  
  ![Ejecución exitosa en n8n](./plus-05-n8n-execution.png)

* **Incidente Creado Automáticamente en GLPI por `soar-bot`:**  
  ![Ticket generado automáticamente en GLPI](./plus-05-glpi-ticket.png)

---

## Evidencias del Pipeline SOAR (`n8n` → `GLPI`)

* **Arquitectura del Workflow (`n8n`):**  
  ![Workflow SOAR en n8n](./plus-05-n8n-workflow.png)

* **Ejecución Exitosa de Extremo a Extremo (`Alert Webhook` → `Init Session` → `Create Ticket` → `Kill Session`):**  
  ![Ejecución exitosa en n8n](./plus-05-n8n-execution.png)

* **Incidente Creado Automáticamente en GLPI por `soar-bot`:**  
  ![Ticket generado automáticamente en GLPI](./plus-05-glpi-ticket.png)
