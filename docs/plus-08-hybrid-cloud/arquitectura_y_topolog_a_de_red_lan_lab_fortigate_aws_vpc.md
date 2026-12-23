# Arquitectura y Topología de Red — Hybrid Lab (`Proxmox` + `pfSense` + `FortiGate` + `AWS-SIM01`)

Este documento consolida la topología física/virtual, el plan de direccionamiento IP/MAC, las VLANs, el enrutamiento y la configuración del túnel **IPSec Site-to-Site** entre el entorno local (`VLAN 30`) y la VPC simulada de AWS (`172.31.0.0/16`).

---

## 1. Diagrama de Topología Lógica y Física (L2 / L3)

```text
+---------------------------------------------------------------------------------------------------+
|                                   HOST PROXMOX VE (192.168.0.50)                                  |
|                                                                                                   |
|  [ WAN / Red Doméstica: 192.168.0.0/24 ]                                                          |
|          |                                 |                                                      |
|          | (vmbr0 / Management)            | (vmbr0 / WAN)                                        |
|          v                                 v                                                      |
|  +-----------------------+         +-----------------------+                                      |
|  |   FGT-LAB01 (Mgmt)    |         |    VM 200: pfSense    |                                      |
|  |   port1: .0.250/24    |         |   Gateway Principal   |                                      |
|  |   MAC: (Mgmt NIC)     |         |   net1: 10.10.30.1/24 |                                      |
|  +-----------------------+         |   MAC: BC:24:11:6B:9F:B4                                     |
|                                    +-----------+-----------+                                      |
|                                                |                                                  |
|  ==============================================+================================================  |
|                            BRIDGE vmbr1 — VLAN 30 (10.10.30.0/24)                                 |
|  ==============================================+================================================  |
|          |                                     |                                     |            |
|          | (Host Linux / Clientes)             | (Concentrador VPN / CGW)            | (AWS Sim)  |
|          v                                     v                                     v            |
|  +-----------------------+         +-----------------------+         +-------------------------+  |
|  |  HOST LAB (.30.30)    |         |   FGT-LAB01 (port2)   |         |   AWS-SIM01 (.30.70)    |  |
|  |  eth0: 10.10.30.30/24 |         |   IP: 10.10.30.254/24 |         |   eth0: 10.10.30.70/24  |  |
|  |  GW Default: .30.1    |         |   MAC: bc:24:11:f9:59:b3        |   GW Default: .30.1     |  |
|  |  Ruta VPC:            |         |   Alias: LAN-LAB      |         |   Docker: aws-vgw-ipsec |  |
|  |   172.31.0.0/16       |         +-----------+-----------+         +------------+------------+  |
|  |   via 10.10.30.254    |                     |                                  |               |
|  +-----------------------+                     |    TÚNEL IPSEC SITE-TO-SITE      |               |
|                                                |    (IKEv1 / UDP 500 + ESP)       |               |
|                                                +==================================+               |
|                                                  Interfaz: aws-vpn <-> VGW                        |
|                                                  Selectores Fase 2:                               |
|                                                  10.10.30.0/24 === 172.31.0.0/16                  |
|                                                  Cifrado: DES-SHA1 / DH Group 2                   |
|                                                                                   |               |
|                                                                       +-----------v------------+  |
|                                                                       |  VPC SIMULADA (Dummy)  |  |
|                                                                       |  Interfaz: vpc-gw0     |  |
|                                                                       |  Red: 172.31.0.0/16    |  |
|                                                                       |  Gateway IP: 172.31.0.1  |  |
|                                                                       +------------------------+  |
+---------------------------------------------------------------------------------------------------+
```

---

## 2. Diagrama de Flujo de Paquetes (Mermaid)

```mermaid
flowchart LR
    subgraph LAN_VLAN30["VLAN 30 — Red Local (10.10.30.0/24) en vmbr1"]
        HOST["Host Lab<br/>10.10.30.30/24"]
        PFS["pfSense (VM 200)<br/>Default GW: 10.10.30.1/24<br/>MAC: bc:24:11:6b:9f:b4"]
        FGT_P2["FortiGate FGT-LAB01 (port2)<br/>VPN Concentrator: 10.10.30.254/24<br/>MAC: bc:24:11:f9:59:b3"]
    end

    subgraph MGMT["Red de Gestión (192.168.0.0/24)"]
        PVE["Proxmox VE<br/>192.168.0.50"]
        FGT_P1["FortiGate port1<br/>192.168.0.250"]
    end

    subgraph AWS_SIM["Host AWS-SIM01 (10.10.30.70)"]
        SSWAN["Docker: aws-vgw-ipsec<br/>strongSwan 5.9.13 (net=host)<br/>eth0: 10.10.30.70"]
        VPC["Interfaz Dummy: vpc-gw0<br/>AWS VPC CIDR: 172.31.0.0/16<br/>VGW IP: 172.31.0.1"]
    end

    HOST -- "Tráfico Internet / Inter-VLAN" --> PFS
    HOST -- "172.31.0.0/16 via 10.10.30.254" --> FGT_P2
    FGT_P2 <=="IPSec Tunnel (aws-vpn)<br/>IKEv1 PSK | DES-SHA1 | DH2 | ESP"==> SSWAN
    SSWAN --- VPC
    PVE --- FGT_P1
```

---

## 3. Inventario de Nodos, Interfaces y Direccionamiento

| Nodo / Componente | Rol en la Arquitectura | Interfaz / Bridge | Dirección IP / Máscara | Dirección MAC | Gateway / Next-Hop | Notas Técnicas |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Proxmox VE** | Hipervisor KVM / LXC | `vmbr0` / `vmbr1` | `192.168.0.50/24` | — | `192.168.0.1` | `vmbr1` transporta tráfico etiquetado/nativo en **VLAN 30**. |
| **pfSense (VM 200)** | Router / Firewall perimetral | `net1` (`tap200i1` / `vmbr1`) | `10.10.30.1/24` | `bc:24:11:6b:9f:b4` | WAN (`vmbr0`) | Default gateway de los hosts de VLAN 30. |
| **FGT-LAB01 (Mgmt)** | Gestión SSH / HTTPS FortiGate | `port1` (`vmbr0`) | `192.168.0.250/24` | — | `192.168.0.1` | FortiGate-VM64-KVM `v7.4.14` (licencia `FGVMEV`). |
| **FGT-LAB01 (VPN)** | Customer Gateway (CGW) IPSec | `port2` (`vmbr1`, alias `LAN-LAB`) | `10.10.30.254/24` | `bc:24:11:f9:59:b3` | `10.10.30.1` | Movido de `.30.1` a `.30.254` para evitar conflicto ARP con pfSense. |
| **FGT-LAB01 (Tunnel)** | Interfaz lógica túnel VPN | `aws-vpn` (bound a `port2`) | Unnumbered (`0.0.0.0`) | — | Peer `10.10.30.70` | Ruta estática `172.31.0.0/16` apuntando a `aws-vpn`. |
| **Host Lab** | Cliente / Workload local VLAN 30 | `eth0` (`vmbr1`) | `10.10.30.30/24` | `be:24:11:59:b8:2b` | Default: `10.10.30.1`<br/>VPC: `10.10.30.254` | Corre contenedores Docker locales (`172.17/18/19.0.0/16`). |
| **AWS-SIM01 (Underlay)** | Host Linux simulador de AWS | `eth0` (`vmbr1`) | `10.10.30.70/24` | — | `10.10.30.1` | Ejecuta contenedor `aws-vgw-ipsec` con `--network host`. |
| **AWS-SIM01 (VPC)** | Virtual Private Gateway + VPC | `vpc-gw0` (interfaz `dummy`) | `172.31.0.1/16` | — | Kernel XFRM | Simula la subred privada de AWS VPC (`172.31.0.0/16`). |

---

## 4. Parámetros del Túnel IPSec Site-to-Site

Debido a las restricciones criptográficas de la licencia de evaluación de FortiGate (`FGVMEV` *low-encryption*), ambos extremos están alineados con los siguientes parámetros exactos:

### Fase 1 (IKEv1 Main Mode)
* **Local Gateway (`FGT-LAB01`):** `10.10.30.254` (`port2`)
* **Remote Gateway (`AWS-SIM01`):** `10.10.30.70` (`eth0`)
* **Autenticación:** Pre-Shared Key (PSK)
* **Proposal (Cifrado / Integridad):** `DES-CBC` / `HMAC-SHA1` (`des-sha1`)
* **Diffie-Hellman Group:** `Group 2` (`MODP-1024`)
* **NPU Offload (`FGT-LAB01`):** `disable` *(obligatorio en KVM para evitar descarte de paquetes ESP en software)*
* **Modo de arranque (`strongSwan`):** `auto=start` (iniciador/respondedor activo)

### Fase 2 (IPSec ESP Tunnel Mode)
* **Nombre en FortiGate:** `aws-vpn-p2`
* **Selector Local (LAN-Lab):** `10.10.30.0/24`
* **Selector Remoto (AWS VPC):** `172.31.0.0/16`
* **Proposal:** `DES-CBC` / `HMAC-SHA1` (`des-sha1`)
* **PFS / DH Group:** `Group 2` (`MODP-1024`)
* **Auto-Negotiate:** `enable`

---

## 5. Políticas de Seguridad y Enrutamiento por Nodo

### A. FortiGate (`FGT-LAB01`)
1. **Acceso de interfaz (`port2`):** `set allowaccess ping https ssh`
2. **Ruta estática:** `172.31.0.0/16` $\rightarrow$ dispositivo `aws-vpn`
3. **Políticas de Firewall (sin NAT, tráfico simétrico):**
   * **ID 1 (`VLAN30-to-AWS-VPC`):** `port2` (`LAN-VLAN30: 10.10.30.0/24`) $\rightarrow$ `aws-vpn` (`AWS-VPC-172.31: 172.31.0.0/16`) | `ACCEPT` | `ALL` | `NAT: disable`
   * **ID 2 (`AWS-VPC-to-VLAN30`):** `aws-vpn` (`AWS-VPC-172.31: 172.31.0.0/16`) $\rightarrow$ `port2` (`LAN-VLAN30: 10.10.30.0/24`) | `ACCEPT` | `ALL` | `NAT: disable`

### B. Simulador AWS (`AWS-SIM01` — `10.10.30.70`)
* **Contenedor VPN:** `aws-vgw-ipsec` (`strongSwan 5.9.13` con `CAP_NET_ADMIN` y `--network host`).
* **Kernel Sysctl:** `net.ipv4.ip_forward = 1` y `rp_filter = 0` para permitir desencapsulación XFRM hacia `vpc-gw0`.
* **Firewall Docker (`DOCKER-USER`):** Reglas explícitas aceptando tráfico desencapsulado XFRM entre `10.10.30.0/24` y `172.31.0.0/16` antes de la cadena `DOCKER-FORWARD` (`policy DROP`).

### C. Host Cliente (`10.10.30.30`)
* **Default Gateway:** `10.10.30.1` (`pfSense`) para salida a Internet y resto de redes locales.
* **Ruta específica VPC:** `172.31.0.0/16 via 10.10.30.254 dev eth0` (envía el tráfico destino AWS directamente al FortiGate sin triangular por pfSense).

---

## 6. Lecciones Aprendidas en Troubleshooting (Diagnóstico Resuelto)

1. **Conflicto de IP / ARP en Capa 2 (`10.10.30.1`):** Inicialmente `port2` de FortiGate se configuró con `10.10.30.1`, colisionando con la interfaz `net1` de `pfSense` (`VM 200`, MAC `bc:24:11:6b:9f:b4`). Mover FortiGate a `10.10.30.254` eliminó el envenenamiento ARP y garantizó simetría de flujo (`ttl=63` en ICMP).
2. **Licencia `FGVMEV` Low-Encryption:** FortiGate VM sin licencia comercial rechaza propuestas AES-128/256 en IKE; calibrar Fase 1 y Fase 2 a `des-sha1` + `DH2` permitió levantar `selectors(total,up): 1/1`.
3. **Desactivación de `npu-offload`:** En entornos virtualizados KVM sin ASICNP6/NP7, `set npu-offload disable` en Fase 1 es indispensable para que el kernel de FortiOS procese el cifrado/descifrado ESP en CPU.
## Network Topology (Visual)

![Network Topology](./network-topology.png)
