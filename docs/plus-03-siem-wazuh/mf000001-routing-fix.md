# Wazuh Agent Deployment & Static Routing Fix: MF000001 to SIEM01

## 1. Resumen / Summary

* **ES:** Se resolvio el problema de conectividad entre el endpoint Windows MF000001 (192.168.0.124) y el manager Wazuh SIEM01 (10.10.30.40). El trafico no alcanzaba la interfaz WAN de FW01 (192.168.0.147) porque proxmox01 (192.168.0.50) carecia de rutas estaticas hacia 10.10.x.0/24 y desviaba los paquetes al gateway ISP (192.168.0.1).
* **EN:** Resolved connectivity between Windows endpoint MF000001 (192.168.0.124) and Wazuh manager SIEM01 (10.10.30.40). Traffic never reached FW01 WAN interface (192.168.0.147) because proxmox01 (192.168.0.50) lacked static routes for 10.10.x.0/24 and forwarded packets to the ISP gateway (192.168.0.1).

## 2. Arquitectura / Architecture

| Componente | IP / Subred | Rol / Role |
| :--- | :--- | :--- |
| MF000001 | 192.168.0.124 | Endpoint Windows (Host LAN) |
| proxmox01 | 192.168.0.50 (vmbr0) | Hypervisor / L3 Routing Hop |
| FW01 (WAN) | 192.168.0.147 (vtnet0) | Perimeter Firewall / Router |
| SIEM01 | 10.10.30.40 | Wazuh Manager (1514/tcp, 1515/tcp) |

## 3. Solucion Aplicada / Solution Applied

Rutas estaticas persistentes en proxmox01 (/etc/network/interfaces):

    iface vmbr0 inet static
        address 192.168.0.50/24
        gateway 192.168.0.1
        bridge-ports nic0
        bridge-stp off
        bridge-fd 0
        post-up ip route add 10.10.10.0/24 via 192.168.0.147 dev vmbr0
        post-up ip route add 10.10.20.0/24 via 192.168.0.147 dev vmbr0
        post-up ip route add 10.10.30.0/24 via 192.168.0.147 dev vmbr0

* Verificacion TCP desde MF000001 (192.168.0.124):
  * 1515/tcp (enrollment): Open True
  * 1514/tcp (agent stream): Open True

## 4. Evidencia / Verification Evidence

Salida de agent_control -l en SIEM01:

    ID: 000, Name: SIEM01 (server), IP: 127.0.0.1, Active/Local
    ID: 002, Name: marce-Latitude-5440, IP: any, Active
    ID: 003, Name: IAM01, IP: any, Active
    ID: 004, Name: mon01, IP: any, Active
    ID: 005, Name: DC01, IP: any, Active
    ID: 006, Name: MF000002, IP: any, Active
    ID: 007, Name: MF000001, IP: any, Active
