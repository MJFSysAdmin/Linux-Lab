# Technical Glossary — `Linux-Lab`

Quick reference of key terminology, naming conventions, and architectural concepts across **Virtualization, Networking, Automation, DNS, Telemetry, SIEM, Firewall, Monitoring, and IAM** used in this lab.

> **Quick Index:** [1. Virtualization & Networking](#1-virtualization--networking) · [2. Automation (Ansible & SSH)](#2-automation-ansible--ssh) · [3. Conditional DNS & Active Directory](#3-conditional-dns--active-directory) · [4. Windows Telemetry (Sysmon & ETW)](#4-windows-telemetry-sysmon--etw) · [5. SIEM, Detection & Hardening (Wazuh)](#5-siem-detection--hardening-wazuh) · [6. Firewall & Perimeter Security (`pfSense`)](#6-firewall--perimeter-security-pfsense) · [7. Infrastructure Monitoring (`Zabbix`)](#7-infrastructure-monitoring-zabbix) · [8. Secrets Management & IAM (`HashiCorp Vault`)](#8-secrets-management--iam-hashicorp-vault)

---

## 1. Virtualization & Networking

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **`vmbr0` / `vmbr1`** | Linux / Proxmox | Virtual network bridges (*Linux Bridges*). Connect VM virtual NICs to the physical network (`vmbr0`) or to an isolated/segmented internal network (`vmbr1`). | Segmentation on `proxmox01` across `10.10.10.0/24` (AD/Workstations), `10.10.20.0/24`, and `10.10.30.0/24` (SIEM). |
| **Segmentation / Subnets (`/24`)** | Networking | Logical division of a network to isolate traffic, enforce firewall policies, and limit lateral movement during a compromise. | `DC01` (`10.10.10.10`), `MF000002` (`10.10.10.100`), `SIEM01` (`10.10.30.40`). |
| **Static Routing** | Linux / Networking | Manual rule in the routing table specifying which gateway or interface forwards packets to a non-directly connected subnet. | Configured on `proxmox01` to route traffic between VLANs/bridges. |
| **FQDN** | Networking / DNS | *Fully Qualified Domain Name*: the complete, unambiguous DNS name of a host (hostname + domain). | `siem01.corp.marcelolab.local`, `mf000002.corp.marcelolab.local`. |

---

## 2. Automation (Ansible & SSH)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Control Node** | Ansible | Central server from which playbooks are executed and inventory is managed. **Agentless** (no agent required on Linux targets). | `LINUX01` (`~/ansible-lab/`). |
| **Push vs. Pull** | Architecture | *Push*: central server pushes configuration over SSH (Ansible). *Pull*: client agent queries and downloads its configuration from the server (Wazuh `agent.conf`). | Ansible pushes `marcelolab.conf`; Wazuh serves `windows/agent.conf`. |
| **Idempotency** | Ansible | Property of a task that, whether run once or 100 times, converges to the same final state without duplicating lines or breaking the system. | `changed=3` on the first run, `changed=0` when re-running `configure_split_dns.yml`. |
| **Playbook (`.yml`)** | Ansible | **Declarative** YAML file describing the *desired state* of target hosts rather than an imperative list of bash commands. | `~/ansible-lab/configure_split_dns.yml`. |
| **Inventory (`inventory.ini`)** | Ansible | INI/YAML file defining managed hosts, groups, and connection parameters (IP, SSH user). | Includes `marce-Latitude-5440` (`192.168.0.33`). |
| **Gathering Facts** | Ansible | Initial phase where Ansible collects remote system variables (OS, Python version, network, hostname) before running tasks. | Detected `/usr/bin/python3.14` on `marce-Latitude-5440`. |
| **Become (`-K`)** | Ansible | Remote privilege escalation (equivalent to `sudo`). `-K` (`--ask-become-pass`) prompts for the `sudo` password interactively. | `ansible-playbook -i inventory.ini configure_split_dns.yml -K`. |
| **Handler** | Ansible | Special task triggered only when another task sends a `notify` signal after detecting an actual change. | Restarts `systemd-resolved` and flushes DNS cache only if `marcelolab.conf` changed. |
| **ED25519** | SSH / Cryptography | Modern elliptic-curve algorithm for SSH keys. Shorter, faster, and more secure than RSA 2048/4096. | `ssh-keygen -t ed25519` + `ssh-copy-id marce@192.168.0.33`. |

---

## 3. Conditional DNS & Active Directory

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Split DNS (Conditional Forwarding)** | Linux / Networking | Routes queries for a specific private domain to an internal DNS server while keeping regular internet traffic on the ISP/router DNS. | `corp.marcelolab.local` → `10.10.10.10` (`DC01`). |
| **`systemd-resolved`** | Linux (Ubuntu) | Native Ubuntu daemon managing DNS resolution, supporting modular drop-in configs in `/etc/systemd/resolved.conf.d/`. | `/etc/systemd/resolved.conf.d/marcelolab.conf`. |
| **Drop-in config (`.conf.d/`)** | Linux (`systemd`) | Convention allowing overrides/additions without touching base system config files (ideal for Ansible and OS upgrades). | Deployed by Ansible without editing `/etc/systemd/resolved.conf`. |
| **`resolvectl`** | Linux (Ubuntu) | CLI tool to query, inspect per-link DNS routing, and flush the `systemd-resolved` cache. | `resolvectl query siem01.corp.marcelolab.local` / `sudo resolvectl flush-caches`. |
| **A Record** | DNS / Windows Server | Forward mapping of a hostname (FQDN) to an IPv4 address within an authoritative DNS zone. | `Add-DnsServerResourceRecordA -Name "siem01" -ZoneName "corp.marcelolab.local" -IPv4Address "10.10.30.40"`. |
| **PTR Record / Reverse Zone** | DNS / Windows Server | Reverse mapping (IP → FQDN) inside `in-addr.arpa`. Missing reverse zone triggers `WIN32 9715` when using `-CreatePtr`. | The `siem01` `A` record was still created and resolves normally. |

---

## 4. Windows Telemetry (Sysmon & ETW)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Sysmon (`Sysmon64` / `SysmonDrv`)** | Windows (Sysinternals) | User-mode service + **kernel driver** logging detailed process, network, hash, registry, and driver activity to Windows Event Log. | v15.3 running (`Automatic`) on `DC01` and `MF000002`. |
| **Event ID 1 (`Process Create`)** | Sysmon | Logs every process creation with full `CommandLine`, `ParentImage`, `ParentCommandLine`, `User`, and file `Hashes`. | Captured the full chain `powershell.exe` → `cmd.exe` → `whoami.exe`. |
| **Event ID 4104** | Windows (`PowerShell`) | *Script Block Logging*: captures the actual contents of executed PowerShell script blocks (including deobfuscated content). | Ingested from `Microsoft-Windows-PowerShell/Operational`. |
| **Event ID 7045** | Windows (`System`) | *Service Control Manager* event emitted whenever a new service or driver is installed. Key for persistence detection. | Wazuh rule `61138` fired when `Sysmon64` and `SysmonDrv` were installed. |
| **ETW** | Windows (Kernel) | *Event Tracing for Windows*: high-performance kernel infrastructure routing telemetry from drivers/apps to event channels. | Manifest registered by Sysmon during installation. |
| **`wevtutil`** | Windows CLI | Utility for managing event channels and ETW manifests (`im` = install manifest, `um` = uninstall, `sl` = set log). | Error `exit 4201` was resolved by disabling the channel and restarting `EventLog`. |
| **IMPHASH** | Forensics / Sysmon | *Import Hash*: hash computed from a PE executable's Import Address Table (IAT). Helps cluster malware variants even when SHA256 changes. | Included automatically in `win.eventdata.hashes`. |
| **`IntegrityLevel`** | Windows Security | Effective privilege level of a process token (`Untrusted`, `Low`, `Medium`, `High`, `System`). | `High` in elevated admin shells; `System` for `ossec-agent`. |
| **SwiftOnSecurity `sysmon-config`** | Community / Blue Team | Industry-standard curated XML template that filters OS noise and retains high-value security events. | `sysmonconfig-export.xml` (Schema `4.50`). |

---

## 5. SIEM, Detection & Hardening (Wazuh)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Groups & `agent.conf`** | Wazuh Manager | Centralized per-group configuration (e.g., `windows`) automatically distributed to all subscribed agents. | `/var/ossec/etc/shared/windows/agent.conf` (validated with `verify-agent-conf`). |
| **`eventchannel`** | Wazuh (Windows) | Native ingestion format for modern Windows channels (`Applications and Services Logs`), preserving structured XML fields. | `<location>Microsoft-Windows-Sysmon/Operational</location>`. |
| **`alerts.json`** | Wazuh Manager | **NDJSON** log (one JSON object per line) storing all alerts meeting `log_alert_level` (default `3`). | `/var/ossec/logs/alerts/alerts.json`. |
| **`wazuh-analysisd -t`** | Wazuh Manager | Dry-run validation for rules and decoders to prevent malformed XML from crashing the manager. | `sudo /var/ossec/bin/wazuh-analysisd -t`. |
| **FIM (File Integrity Monitoring)** | Wazuh / `syscheck` | Real-time monitoring of file hashes, permissions, ownership, and content changes to detect tampering. | Real-time monitoring on `/etc` in Linux. |
| **SCA** | Wazuh | *Security Configuration Assessment*: automated scanner auditing endpoints against hardening standards (e.g., **CIS Benchmarks**). | CIS Windows 11 audit on `MF000001` / `MF000002`. |
| **Tuning / Whitelisting** | SOC / SIEM | Adjusting rules to suppress false positives (legitimate admin/system activity) without blinding real detections. | Candidate exclusion for `ossec-agent` → `SecEdit.exe` on rule `92066`. |
| **MITRE ATT&CK** | Cybersecurity | Standard knowledge base of adversary tactics and techniques (*MITRE Corporation*) providing universal alert classification IDs. | `T1059.003` (*Windows Command Shell*), `T1087` (*Account Discovery*), `T1543.003` (*Windows Service*). |

---

## 6. Firewall & Perimeter Security (`pfSense`)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Stateful Firewall** | Networking / Security | Tracks the full state of active connections (state table) rather than isolated packets; automatically allows return traffic for legitimate sessions. | Core filtering engine in `pfSense` across WAN, LAN, and segmented subnets. |
| **NAT (Network Address Translation)** | Networking / `pfSense` | Translates private IPs to a public IP (Outbound NAT) or forwards external ports to internal services (Port Forward). | Outbound internet access for VMs without exposing `10.10.x.0/24` subnets. |
| **Firewall Rules (Top-Down)** | `pfSense` | Evaluated strictly from top to bottom; first matching rule wins (*First Match Wins*). Unmatched traffic is blocked (*Implicit Deny*). | Isolation across `10.10.10.0/24` (AD/Workstations), `10.10.20.0/24`, and `10.10.30.0/24` (`SIEM01`). |
| **Alias** | `pfSense` | Reusable variables grouping IPs, subnets, or ports to keep firewall rules readable and easy to maintain. | Grouping Wazuh ports (`1514`, `1515`) or server IPs. |
| **VLAN (802.1Q)** | Networking / Switching | Traffic tagging to logically separate multiple networks over the same physical or virtual interface. | Separation of management, server, endpoint, and security traffic. |

---

## 7. Infrastructure Monitoring (`Zabbix`)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **Monitoring vs. SIEM** | Observability | *Monitoring* (`Zabbix`) tracks health, availability, and performance (CPU, RAM, disk, services). *SIEM* (`Wazuh`) correlates security events, logs, and threats. | `mon01` (`Zabbix`) for uptime; `SIEM01` (`Wazuh`) for security. |
| **Host / Item / Trigger** | `Zabbix` | *Host*: monitored asset. *Item*: specific collected metric (e.g., `% free CPU`). *Trigger*: logical condition firing a problem when an *Item* crosses a threshold. | Alerting if a critical service stops or `SIEM01` disk space runs low. |
| **Template** | `Zabbix` | Predefined bundle of *Items*, *Triggers*, graphs, and discovery rules applied to multiple similar hosts at once. | Linux/Windows templates assigned to lab nodes. |
| **Active vs. Passive Checks** | `Zabbix Agent` | *Passive*: server polls the agent every X seconds. *Active*: agent requests the metric list and pushes data to the server (ideal behind NAT/firewall). | Metric collection from Windows and Linux endpoints to `mon01`. |
| **SNMP / ICMP Ping** | Monitoring / Networking | *Agentless* protocols for basic availability checks (`ICMP`) or monitoring network appliances like firewalls/switches (`SNMP`). | Liveness checks on gateways and hosts without a Zabbix agent. |

---

## 8. Secrets Management & IAM (`HashiCorp Vault`)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **IAM (Identity & Access Management)** | Security | Practice and stack managing who a user/service is (*Authentication*) and what they are allowed to do (*Authorization*). | Centralized between `DC01` (Active Directory) and `IAM01`. |
| **Secrets Management** | `HashiCorp Vault` | Encrypted, centralized storage for passwords, tokens, API keys, and certificates—avoiding plaintext credentials in scripts or Git repos. | Protecting operational secrets and lab credentials on `IAM01`. |
| **Seal / Unseal** | `HashiCorp Vault` | Security mechanism: on startup, `Vault` starts *sealed* (unable to decrypt data). *Unseal* keys are required to reconstruct the master key in memory. | Post-reboot startup procedure on `IAM01`. |
| **Secret Engine (KV)** | `HashiCorp Vault` | Plugin that stores or dynamically generates secrets. **KV (Key-Value)** is the most common for versioned key/value pairs. | Storing admin credentials, service secrets, or playbook variables. |
| **Policies (HCL) & Tokens** | `HashiCorp Vault` | *HCL* (*HashiCorp Configuration Language*): declarative syntax defining *Least Privilege* permissions bound to tokens or roles. | Restricting which scripts or users can read specific secret paths. |

## 8.1. PowerShell Remoting & OpenSSH Interoperability (`PSRP`)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **PSRP** (*PowerShell Remoting Protocol*) | PowerShell / SSH | XML-based application-layer protocol used by PowerShell for interactive sessions and remote execution (`New-PSSession` / `Enter-PSSession`) over WinRM or OpenSSH `stdin`/`stdout` (`-sshs`). | WinRM-less remote management from Linux workstations to Windows Server nodes (`DC01`). |
| **SSH Subsystem** (`Subsystem powershell`) | `sshd_config` | Directive in `sshd_config` mapping the logical name `powershell` to `pwsh.exe -sshs -NoLogo`. Requires 8.3 short paths (`C:/Progra~1/...`) on Windows to prevent space-parsing failures in `CreateProcess`. | Native SSH transport enablement for Ansible and remote Windows administration. |
| **UTF-8 without BOM** (*Byte Order Mark*) | Encoding / Windows | Text encoding omitting the leading three-byte signature (`EF BB BF`). Legacy cmdlets like `Out-File -Encoding UTF8` include a BOM by default, breaking `sshd_config` parsing in `sshd.exe`. | Clean SSH config generation using `[System.Text.UTF8Encoding]::new($false)`. |
| **`stderr` Noise Injection on PSRP** | OpenSSH 9.9+/10.x | Behavior where warnings printed to `stderr` (such as non-post-quantum key exchange notices) corrupt the initial PSRP XML handshake (`The SSH transport process has abruptly terminated`). | Mitigated by passing `-Options @{ LogLevel = 'ERROR' }` in remote sessions. |
---

## 9. Resilience, Immutable Backups & Disaster Recovery (`MinIO` / `Restic`)

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **WORM Immutability** (*Write Once, Read Many*) | `MinIO` / S3 | Retention policy preventing object modification or deletion during the lock window, even by administrative or `root` accounts. | Enforced via **S3 Object Lock** in `COMPLIANCE` mode (7-day retention) on `BACKUP01` buckets. |
| **Restic + Backrest** | Backup / Linux | Client-side encrypted (`AES-256`) and deduplicated incremental backup engine orchestrated by `systemd timers` with a web console. | Automated snapshots of databases (`pg_dumpall`) and critical paths across `LINUX01` and `IAM01`. |
| **RTO vs. RPO** | Business Continuity | **RTO** (*Recovery Time Objective*): maximum tolerable time to restore service. **RPO** (*Recovery Point Objective*): maximum acceptable data loss in time. | Operational benchmarks validated during **Plus 06** recovery exercises. |
| **DR Drill** (*Disaster Recovery Drill*) | SRE / Operations | Controlled end-to-end restoration test in an isolated environment to verify data integrity, real recovery times, and configuration gaps. | Executed in **Plus 06** to validate full-stack infrastructure and database recovery. |

## 10. Infrastructure as Code (IaC), Kubernetes & SRE Observability

| Term / Nomenclature | Scope | Technical Definition | Usage in `Linux-Lab` |
| :--- | :--- | :--- | :--- |
| **IaC** (*Infrastructure as Code*) | `Terraform` / `Proxmox` | Provisioning and managing infrastructure via declarative files versioned in Git, replacing manual web console changes. | Declarative provisioning of VM `K8S01` (`VMID 3060`) on `proxmox01` using HCL code. |
| **Terraform (`HCL`) & `.terraform.lock.hcl`** | `Terraform` | Engine comparing desired state (`.tf`) against actual state (`tfstate`) to apply changes; the lockfile pins exact provider versions and hashes. | Reproducible deployment using `bpg/proxmox v0.69.1` authenticated via API Token (`terraform@pve!iac-token`). |
| **Least Privilege / API RBAC (`pveum`)** | Security / `Proxmox` | Access control model granting only strictly required permissions to an automation role or API token. | Custom `TerraformProv` role propagated via ACL on `/` avoiding `root@pam` credentials. |
| **Kubernetes (`k3s`)** | Orchestration | Lightweight CNCF-certified Kubernetes distribution packaged in a single binary with `containerd`, `CoreDNS`, `Traefik`, and local storage. | Single-node cluster deployed on `K8S01` (`10.10.30.60`, VLAN 30) for SRE workloads and telemetry. |
| **`kubeconfig` & `Helm`** | `Kubernetes` | `kubeconfig` stores cluster API credentials for remote management; **Helm** packages complex deployments into *Charts* parameterized via `values.yaml`. | Remote management from Ubuntu workstation (`kubectl` / `helm`) and deployment of `kube-prometheus-stack`. |
| **`NodePort` & Requests/Limits** | `Kubernetes` | `NodePort` exposes services on a static node port (`30000–32767`); *Requests* guarantee minimum resources while *Limits* cap usage (`OOMKill`). | Grafana exposed on `10.10.30.60:30300` with tuned quotas for `K8S01` 8 GB RAM footprint. |
| **Prometheus, Grafana & Alertmanager** | Observability | **Prometheus** scrapes time-series metrics; **Grafana** visualizes dashboards; **Alertmanager** deduplicates and routes alerts to webhooks. | Stack running in the `monitoring` namespace tracking node and pod health in real time. |
| **SLI, SLO & Error Budget** | SRE | **SLI**: live service metric; **SLO**: agreed reliability target (`99.9%`); **Error Budget**: tolerable failure margin before breaching an SLO. | Implemented via native `PrometheusRule` CRDs (`sre-lab-slo-rules`) loaded by the Operator. |
| **Pod** | Kubernetes / Containers | Smallest deployable unit in Kubernetes (`k3s`) encapsulating one or more containers with shared network namespace and storage. | Runs `kube-prometheus-stack` workloads and ephemeral `curl` test pods inside `K8S01` (`monitoring`). |
| **Webhook** | Integration / Automation | Real-time HTTP `POST` mechanism pushing a JSON payload to a target URL when an event occurs, eliminating polling. | Alertmanager fires a webhook to `http://192.168.0.51:5678/webhook/soar-alert-to-glpi` on `n8n`. |
| **Trivy** | DevSecOps / IaC Security | Open-source scanner by Aqua Security that detects CVEs in container images and misconfigurations in IaC (Terraform/Kubernetes). | Executed in GitHub Actions (`trivy config`) auditing `terraform/` and `kubernetes/` manifests. |
| **Pipeline (CI/CD)** | DevOps / Automation | Automated sequence of jobs and steps triggered by Git events (`push`/`PR`) to validate, audit, or deploy code automatically. | Workflow `.github/workflows/devsecops-iac-scan.yml` validating HCL and K8s manifests on every push to `main`. |
| **HCL (*HashiCorp Configuration Language*)** | Infrastructure as Code | Human-readable declarative language used by Terraform to define infrastructure resources (VMs, networks) in `.tf` files. | Declarative infrastructure definitions under `terraform/proxmox/` provisioning `K8S01`. |
| **REST API** | Integration / APIs | Standard HTTP-based interface (`GET`, `POST`, `PUT`, `DELETE`) enabling systems to exchange JSON payloads and trigger actions. | Consumed by `n8n` against `http://192.168.0.51:8080/apirest.php` to open incident tickets in **GLPI**. |
| **K3s** | Kubernetes / Orchestration | Lightweight, CNCF-certified Kubernetes distribution packaged as a single binary with embedded `containerd`. | Single-node cluster running on VM `K8S01` (`10.10.30.60`). |
| **Control Plane** | Kubernetes / Architecture | Core management components maintaining cluster desired state (API Server, Scheduler, Controller Manager, datastore). | Manages workload scheduling and API reconciliation on `K8S01`. |
| **Kubelet** | Kubernetes / Node Agent | Primary node agent ensuring containers in a Pod are running and monitoring host disk/memory health. | Tuned via `/etc/rancher/k3s/config.yaml` (`eviction-hard` at `2%`). |
| **Scheduler** | Kubernetes / Control Plane | Component responsible for assigning newly created `Pending` Pods to healthy nodes based on capacity and taints. | Blocked pod placement until `DiskPressure` taint was cleared on `K8S01`. |
| **CoreDNS** | Kubernetes / Networking | Internal cluster DNS server resolving service names (e.g., `kubernetes.default.svc.cluster.local`). | Runs in `kube-system` providing service discovery across namespaces. |
| **Namespace** | Kubernetes / Isolation | Virtual cluster partition isolating workloads, RBAC permissions, and network policies by compliance scope. | Segregates `prod-cde` (PCI DSS scope), `argocd`, and `monitoring`. |
| **Pod** | Kubernetes / Compute | Smallest deployable compute unit encapsulating one or more containers sharing network IP and storage. | Runs `payment-api` in `prod-cde` and ArgoCD controllers in `argocd`. |
| **Deployment** | Kubernetes / Workload | Declarative controller managing stateless Pod replicas and rolling updates. | Manages `argocd-server`, `argocd-repo-server`, and `payment-api`. |
| **StatefulSet** | Kubernetes / Workload | Workload controller providing stable network identities and persistent storage ordering for stateful apps. | Runs `argocd-application-controller-0` in `argocd`. |
| **CRD** (*Custom Resource Definition*) | Kubernetes / Extensibility | API extension mechanism allowing third-party tools to register custom native-like Kubernetes objects. | Enables `Application` (`argoproj.io`) and `CiliumNetworkPolicy` (`cilium.io`). |
| **Eviction (`Evicted`)** | Kubernetes / Resilience | Forced termination of Pods by Kubelet when host memory or ephemeral storage drops below eviction thresholds. | Occurred on `K8S01` prior to scaling RAM to `12 GiB` and tuning `eviction-hard`. |
| **Taint & Toleration** | Kubernetes / Scheduling | Node restriction mechanism preventing Pods from scheduling on unhealthy nodes unless explicitly tolerated. | `node.kubernetes.io/disk-pressure:NoSchedule` quarantined `K8S01` during pressure events. |
| **MemoryPressure / DiskPressure** | Kubernetes / Node Health | Node conditions triggered by Kubelet when available RAM or disk space falls below safety thresholds. | Diagnosed via `kubectl describe node k8s01` during ArgoCD bootstrap. |
| **Inodes** | Linux / Filesystem | Filesystem data structures storing file metadata; exhaustion blocks new file creation even with free gigabytes. | Audited via `df -ih /` (`11%` used) to rule out filesystem metadata exhaustion. |
| **CNI** (*Container Network Interface*) | Kubernetes / Networking | Plugin framework configuring Pod IP addressing, routing, and network policy enforcement. | Implemented via **Cilium** replacing default `flannel` on `K8S01`. |
| **eBPF** (*Extended Berkeley Packet Filter*) | Linux / Kernel Security | Sandboxed kernel bytecode execution engine enabling high-speed networking, security, and observability without `iptables`. | Powers Cilium packet filtering and Hubble flow visibility on `K8S01`. |
| **Cilium** | Cloud-Native Security / CNI | eBPF-based CNI providing L3–L7 network security, load balancing, and identity-aware microsegmentation. | Enforces `default-deny-all` and `allow-dns-egress` in `prod-cde`. |
| **Hubble** | Observability / eBPF | Distributed network and security observability layer built on top of Cilium and eBPF. | Deployed in `kube-system` (`hubble-relay`, `hubble-ui`) to inspect `ALLOW`/`DROP` flows. |
| **NetworkPolicy (`netpol`)** | Kubernetes / Zero Trust | Native Kubernetes firewall resource (`networking.k8s.io/v1`) controlling L3/L4 Pod ingress and egress traffic. | Applied via `gitops/k8s01/security/default-deny-cde.yaml` in `prod-cde`. |
| **CiliumNetworkPolicy (`cnp`)** | Cloud-Native Security / CNI | Extended Cilium CRD (`cilium.io/v2`) supporting identity-based and L7 (HTTP/DNS/Kafka) firewall rules. | Queried via `kubectl get cnp -A` for advanced L7 policy extensions. |
| **Default Deny All** | Security Architecture / PCI DSS | Zero Trust baseline blocking all ingress and egress Pod traffic unless explicitly whitelisted. | Enforced on `prod-cde` to isolate cardholder data workloads. |
| **GitOps** | DevSecOps / Operations | Operational model using Git as the Single Source of Truth for declarative infrastructure and security state. | Implemented on `K8S01` tracking `MJFSysAdmin/Linux-Lab` (`main`). |
| **ArgoCD** | GitOps / Continuous Delivery | Declarative GitOps controller continuously reconciling desired Git manifests with live Kubernetes cluster state. | Application `k8s01-security` syncing `gitops/k8s01` automatically. |
| **Configuration Drift** | Governance / Compliance | Unauthorized or manual divergence between live cluster state and declared Git configuration. | Simulated by manually deleting `netpol/default-deny-all` in `prod-cde`. |
| **Self-Healing (`selfHeal`)** | GitOps / Remediation | Automated ArgoCD capability that detects configuration drift and reverts live resources back to Git state. | Recreated `default-deny-all` within 15 seconds during chaos drift validation. |
| **Prune (`prune`)** | GitOps / Lifecycle | ArgoCD sync option automatically deleting live cluster resources once their manifests are removed from Git. | Enabled on `k8s01-security` alongside `selfHeal: true`. |

## 11. Cyber Resiliency, Immutable DR & AI Guardrails (Plus 09)

| Term / Nomenclature | Scope | Technical Definition | Lab Implementation |
| :--- | :--- | :--- | :--- |
| **WORM (*Write Once, Read Many*)** | Immutable Storage / Compliance | Data storage model preventing objects from being modified, overwritten, or deleted during a defined retention period. | Enforced on MinIO bucket `k8s01-immutable-backups` on `LINUX01` (`192.168.0.51:9000`) for 30 days. |
| **S3 Object Lock (`COMPLIANCE` Mode)** | Cloud Storage / Ransomware Defense | Strictest S3 retention mode blocking version deletion or retention shortening even for root administrators until expiration. | Validated via `mc rm --version-id` with `MINIO_ROOT_USER` rejected (`WORM protected and cannot be overwritten`). |
| **Delete Marker** | S3 Versioning | Placeholder record created on unversioned `DELETE` calls that hides an object from listings while keeping the locked version intact. | Observed (`0ad5ea9e-...`) and cleaned up while preserving real `VersionID 188a15d4-701f-4761-9d3d-499a476a87a5`. |
| **Velero** | Kubernetes / Disaster Recovery | Open-source tool for backing up, restoring, and migrating Kubernetes API resources and persistent volumes to S3 storage. | Deployed on `K8S01` (`v1.15.0` + `velero-plugin-for-aws:v1.11.0`) via ArgoCD GitOps (`Synced / Healthy`). |
| **BSL (*BackupStorageLocation*)** | Kubernetes / Velero CRD | Custom resource binding Velero to an S3-compatible target bucket and prefix for storing backup artifacts. | Configured as `minio-worm-vault` (`Available`, prefix `k8s01-cluster`) pointing to `192.168.0.51:9000`. |
| **Node Agent (`node-agent`)** | Kubernetes / Velero DaemonSet | Per-node agent performing file-system-level backups of mounted Pod volumes. | Running (`1/1`) across `K8S01` nodes alongside the main `velero` controller pod. |
| **Server-Side Apply & `upgradeCRDs: false`** | Kubernetes / Helm & ArgoCD | Applying large CRDs directly on the API Server and disabling Helm upgrade hooks to avoid deprecated hook images. | Applied Velero `v1.15.0` CRDs `--server-side` and set `upgradeCRDs: false` to bypass `bitnami/kubectl:1.37`. |
| **Endpoint Drift** | Networking / IaC Governance | Divergence between hardcoded/stale IP addresses in manifests and actual reachable infrastructure endpoints. | Remediated stale `10.10.30.20:9000` references to active `LINUX01` endpoint `192.168.0.51:9000`. |
| **Clean-Room Restore** | Cyber Recovery / GameDay | Restoring backups into a network-isolated namespace (`default-deny`) to audit integrity before production cutover. | Designed as Phase 4 drill isolating recovered workloads with `CiliumNetworkPolicy`. |
| **HITL (*Human-in-the-Loop*) & OWASP LLM** | AI Security / SOAR Governance | Security guardrails (`LLM01`, `LLM02`, `LLM06`) requiring explicit human approval before executing automated remediations. | Blueprinted in `n8n` SOAR workflows with Telegram approval gates and PII/token sanitization. |
