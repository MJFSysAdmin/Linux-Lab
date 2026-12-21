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
| **Policies (HCL) & Tokens** | `HashiCorp Vault` | *HCL* (*HashiCorp Configuration Language*): declarative syntax defining *Least Privilege* permissions bound to tokens or roles. | Restricting which scripts or usuarios can read specific secret paths. |

## PowerShell Remoting & OpenSSH Interoperability

* **PSRP (PowerShell Remoting Protocol):** XML-based application-layer protocol used by PowerShell for interactive sessions and remote execution (`New-PSSession` / `Enter-PSSession`). It can be transported over WinRM (HTTP/HTTPS) or over OpenSSH `stdin`/`stdout` (`-sshs`).
* **SSH Subsystem (`Subsystem powershell`):** Directive in `sshd_config` mapping the logical name `powershell` to an executable (`pwsh.exe -sshs -NoLogo`). On OpenSSH for Windows, it requires 8.3 short paths (`C:/Progra~1/...`) to prevent space-parsing failures in `CreateProcess`.
* **UTF-8 without BOM (Byte Order Mark):** Text encoding that omits the leading three-byte signature (`EF BB BF`). On Windows, legacy cmdlets like `Out-File -Encoding UTF8` include a BOM by default, breaking `sshd_config` parsing in `sshd.exe`. Prevented using `[System.Text.UTF8Encoding]::new($false)`.
* **`stderr` Noise Injection on PSRP:** Behavior in OpenSSH 9.9+/10.x where warnings printed to `stderr` (such as non-post-quantum key exchange notices) corrupt the initial PSRP XML handshake, causing `The SSH transport process has abruptly terminated`. Mitigated with `-Options @{ LogLevel = 'ERROR' }`.
* **Snap Confinement vs. Native `.deb`:** Filesystem isolation enforced by `snapd` on Ubuntu that prevents `pwsh` from reading Kerberos tickets in `/tmp/krb5cc_<uid>` or invoking `/usr/bin/ssh`. Requires native installation via Microsoft's `.deb` repository.
* **Kerberos TGT (Ticket Granting Ticket) & Preauthentication:** Initial ticket issued by the KDC (`krbtgt/REALM`) after validating user identity (`kinit` or `sssd`). GSSAPI errors (`Minor Status 100006` / `100007`) when passing explicit credentials are resolved by authenticating directly against the system's cached ticket (`-Authentication Kerberos`).

## Application Architecture & Integration

* **REST API (Application Programming Interface — Representational State Transfer):** System-to-system communication interface built on standard HTTP. It allows an external application (such as n8n) to query, create, update, or delete resources on another platform (such as GLPI) using dedicated URLs (*endpoints*), HTTP verbs (`GET`, `POST`, `PUT`, `DELETE`), authentication headers, and structured JSON payloads without requiring a graphical interface.
* **Endpoint:** Specific URL path exposed by a REST API that identifies a concrete resource or operation within the service (for example, `/apirest.php/Ticket` in GLPI).
* **Payload (JSON):** Structured key-value text data block (`JavaScript Object Notation`) transmitted inside the body of an HTTP request or webhook to exchange information between systems.

---

## Infrastructure as Code (IaC), Kubernetes, SRE Observability & Resilience (Plus 06 & Plus 07)

* **IaC (Infrastructure as Code):** Practice of provisioning and managing infrastructure (VMs, networks, storage, permissions) through declarative configuration files version-controlled in Git, replacing manual web console setup.
* **Terraform (`HCL` - HashiCorp Configuration Language):** Declarative provisioning tool that compares the desired state defined in code (`.tf`) against the actual state (`terraform.tfstate`) and executes only the required changes (`plan` → `apply`).
* **Provider (`bpg/proxmox`):** Plugin that translates Terraform HCL blocks into HTTPS calls against the Proxmox VE REST API to clone templates, configure Cloud-Init, and allocate virtual hardware.
* **`.terraform.lock.hcl`:** Dependency lock file committed to Git that pins the exact version and cryptographic hashes of providers to guarantee reproducible deployments across environments.
* **Least Privilege / API RBAC (`pveum`):** Security model where automation authenticates using a dedicated API Token (`terraform@pve!iac-token`) scoped to a custom role (`TerraformProv`) propagated via ACLs, avoiding `root@pam` usage.
* **Kubernetes (`k3s`):** Lightweight CNCF-certified Kubernetes distribution packaged into a single binary with `containerd`, `CoreDNS`, `Traefik` (Ingress), and `local-path-provisioner` ready for edge nodes or SRE labs.
* **`kubeconfig`:** Credentials and cluster endpoint configuration file (`~/.kube/config`) that enables `kubectl` and `helm` to authenticate remotely against the cluster API (`10.10.30.60:6443`) without SSH access to the node.
* **Helm:** Package manager for Kubernetes that bundles complex manifests (Deployments, Services, CRDs, RBAC) into parameterized *Charts* configured via `values.yaml` files.
* **NodePort:** Kubernetes `Service` type that exposes an internal application on a static port (`30000–32767`) across the node's IP address (e.g., Grafana at `10.10.30.60:30300`).
* **Requests vs. Limits (Resource Management):** *Requests* guarantee the minimum CPU/RAM quota Kubernetes reserves to schedule a pod; *Limits* enforce the upper ceiling (CPU limits are often omitted to prevent artificial throttling, while memory limits prevent `OOMKill`).
* **Prometheus:** Time-series monitoring system that periodically scrapes metrics from exporters (`node-exporter`, `kube-state-metrics`) and evaluates alerting rules.
* **Grafana:** Visualization and analytics platform that queries Prometheus (and other data sources) to build real-time operational dashboards and correlate infrastructure events.
* **Alertmanager:** Component responsible for receiving alerts fired by Prometheus, grouping, deduplicating, silencing them during maintenance windows, and routing notifications to external channels (Webhooks, `n8n`, Slack/Email).
* **SLI (Service Level Indicator):** Direct quantitative metric measuring the actual behavior of a service or node (e.g., `sli:node_memory_utilization:ratio` or container restart rate).
* **SLO (Service Level Objective):** Agreed reliability target for an SLI over a rolling time window (e.g., 99.9% availability).
* **Error Budget:** Maximum tolerable margin of degradation or downtime before breaching an SLO (`100% - SLO`). Enables data-driven decisions between shipping new features or prioritizing reliability work.
* **CRD / `PrometheusRule`:** Prometheus Operator *Custom Resource Definition* that allows recording rules and SLI/SLO alerts to be defined as native Kubernetes objects managed via Git.
* **WORM Immutability (*Write Once, Read Many*):** Storage retention policy (implemented via **MinIO S3 Object Lock** in `COMPLIANCE` mode) that prevents modifying or deleting backups during the retention window, even by administrative accounts or attackers with root access.
* **Restic + Backrest:** Client-side encrypted (`AES-256`) and deduplicated incremental backup engine orchestrated via `systemd timers` and audited through a centralized web console.
* **RTO (*Recovery Time Objective*) vs. RPO (*Recovery Point Objective*):** **RTO** is the maximum tolerable time to restore a service after an outage; **RPO** is the maximum acceptable data loss measured in time since the last valid backup.
* **DR Drill (Disaster Recovery Drill):** Controlled restoration test in an isolated environment to validate data integrity, measure actual recovery times (RTO), and uncover configuration gaps prior to a real incident.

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
