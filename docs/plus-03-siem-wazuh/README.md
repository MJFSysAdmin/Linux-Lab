# Plus-03: Despliegue de SIEM (Wazuh All-in-One) y Enrolamiento de Agentes

Documentación del despliegue de **`SIEM01`** (`10.10.30.40`) en **VLAN 30**, validación de salida HTTPS/NAT con estado a través de **`FW01`** (pfSense), puesta en marcha de **Wazuh v4.9.2 All-in-One** y enrolamiento del primer agente (**`IAM01`**).

## 1. Arquitectura y Parámetros de Red

| Host | Rol | VLAN / IP | Servicios principales |
| :--- | :--- | :--- | :--- |
| **`FW01`** | Firewall / Router perimetral (pfSense) | `10.10.30.1` (GW VLAN 30) | NAT con estado, filtrado inter-VLAN, DNS |
| **`MON01`** | Servidor de monitoreo (Zabbix) | `10.10.10.20` | Zabbix Server / Web (`zabbix.corp.marcelolab.local`) |
| **`IAM01`** | Gestión de secretos (HashiCorp Vault) + Agente Wazuh | `10.10.30.30` | HashiCorp Vault (`vault.corp.marcelolab.local`), `wazuh-agent` v4.9.2 |
| **`SIEM01`** | SIEM / XDR (Wazuh All-in-One) | `10.10.30.40` | `wazuh-indexer`, `wazuh-manager`, `filebeat`, `wazuh-dashboard` |

* **Dominio interno:** `corp.marcelolab.local`
* **Especificaciones `SIEM01`:** Ubuntu 26.04.1 LTS, 60 GB de disco (`~57G` en `/`), ~7.2 GiB RAM.
* **Red:** Interfaz `ens18` con VLAN Tag `30` en Proxmox y direccionamiento estático vía Netplan (`/etc/netplan/50-cloud-init.yaml`).

---

## 2. Aprovisionamiento de `SIEM01`

### 2.1 Expansión de almacenamiento (LVM)
El disco raíz inicial (~15 GiB) se expandió en caliente a 60 GB desde Proxmox y se redimensionó el volumen lógico:

```bash
sudo growpart /dev/sda 3
sudo pvresize /dev/sda3
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv

![Agente IAM01 activo en Wazuh](assets/04-Wazuh-endpoints.jpg)

![Dashboard de Wazuh en SIEM01](assets/04-SIEM01-wazuh-dashboard.png)

![Estado NAT en FW01](assets/03-FW01-states-SIEM01.png)
