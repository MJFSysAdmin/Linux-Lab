
---

## 🇺🇸 English

### 1. Objective & Scope
Extend the existing hybrid network topology (`FortiGate FGT-LAB01` $\leftrightarrow$ `AWS VPC 172.31.0.0/16`) by integrating core AWS services under **FinOps (Free Tier / Zero-Cost)**, **Zero-Trust (IAM Least Privilege)**, and **Event-Driven Resilience** principles—bridging public cloud telemetry with on-premise observability (`Zabbix 7.0`), SIEM (`Wazuh`), and SOAR (`n8n` + `GLPI`).

---

### 2. AWS Service Mapping & `Linux-Lab` Integration

| AWS Service | Architectural Role | On-Premise Integration (`Linux-Lab`) | Cost Strategy |
| :--- | :--- | :--- | :--- |
| **VPC** (`172.31.0.0/16`) | Isolated virtual private network with private subnets and route tables pointing to the IPSec tunnel. | Site-to-Site IPSec routing against `FGT-LAB01` (`10.10.30.0/24`). | **No charge** (default/standard VPC). |
| **IAM** | Granular *Least Privilege* access control via resource-scoped JSON policies and roles. | Scoped programmatic credentials for `LINUX01` / `SIEM01` backup jobs and webhooks. | **No charge**. |
| **EC2** (`t2.micro` / `t3.micro`) | Private Linux compute instance (no public IP) for hybrid workloads and private routing validation. | Active monitoring via `zabbix-agent2` reporting to `MON01` over VPN. | **Free Tier** (750 hrs/mo) or scheduled stop. |
| **CloudWatch** | Infrastructure metrics, *VPC Flow Logs*, and threshold alarms. | Cross-environment correlation with on-premise network incidents. | **Always Free** (10 metrics & 10 alarms). |
| **S3** | Object storage for encrypted configuration backups and long-term log retention. | Automated off-site backup from `LINUX01` (`FGT-LAB01`, Ansible) and `SIEM01` (Wazuh) cold archives. | **Free Tier** (5 GB) + Glacier *Lifecycle*. |
| **SNS + SQS** | Event decoupling via Pub/Sub messaging (`SNS`) and durable queues (`SQS`). | `n8n` polls SQS over VPN: guarantees zero alert loss when the on-premise lab is powered off. | **Always Free** (1M requests/mo). |
| **API Gateway + Lambda + DynamoDB** | Serverless *Dead Man's Switch* / external heartbeat endpoint backed by NoSQL storage. | `MON01` / `n8n` send periodic heartbeats; if the lab goes offline, AWS triggers an external SNS alert. | **Always Free** (Lambda 1M req, DynamoDB 25 GB). |
| **RDS** *(Optional / Ephemeral)* | Managed relational database for hybrid migration and high-availability testing. | Local Proxmox equivalent (PostgreSQL/MariaDB with automated backups) or ephemeral Terraform spin-up. | **Controlled On-Demand** (destroy post-lab). |
| **CloudFront** *(Edge Concept)* | Global CDN, TLS termination, and edge caching. | Local simulation via Nginx/Caddy reverse proxy with `X-Cache` headers and WAF rules. | **Always Free** (1 TB data out/mo). |

---

### 3. Planned Implementation Phases

#### Phase A — Hybrid Observability & Off-Site Backup (`EC2` + `S3` + `IAM` + `CloudWatch`)
1. **Private EC2 Instance:** Deployed without a public IP inside `172.31.0.0/16`, with Security Groups restricted strictly to `10050/TCP` (Zabbix) and `22/TCP` from `10.10.30.0/24`.
2. **S3 Off-Site Backup:** Private bucket with SSE-S3 encryption and a strict IAM policy (`s3:PutObject` scoped solely to `/backups/linux-lab/*`), automated via `n8n` or `cron` on `LINUX01`.

#### Phase B — Resilient Cloud-to-Lab Event Queue (`CloudWatch` $\rightarrow$ `SNS` $\rightarrow$ `SQS` $\rightarrow$ `n8n`)
1. **CloudWatch Alarms** publish state changes to an **SNS** topic subscribed to an **SQS** queue.
2. The **AWS SQS Trigger** node in `n8n` (`LINUX01`) polls the queue over the IPSec tunnel, runs AI triage, and opens an incident ticket in `GLPI`.
3. **Operational benefit:** During planned homelab downtime, SQS buffers all cloud events until `n8n` comes back online.

#### Phase C — External Dead Man's Switch (`n8n` $\rightarrow$ `API Gateway` $\rightarrow$ `Lambda` $\rightarrow$ `DynamoDB` $\rightarrow$ `SNS`)
1. **Heartbeat:** Every 5 minutes, `n8n` sends an authenticated `POST` request to **API Gateway**.
2. **State Persistence:** A Python **Lambda** function (`boto3`) updates `last_seen_timestamp` in **DynamoDB**.
3. **Total Outage Detection:** A scheduled EventBridge rule triggers a watchdog Lambda every 10 minutes; if `now() - last_seen > 15 min`, it publishes a critical alert via **SNS** (Email/Telegram) warning that the on-premise site (`Proxmox` / ISP link) is unreachable.

---

### 4. Security & FinOps Guardrails
- **Zero Public Exposure:** No EC2 instances or databases expose public IPs; all management traffic traverses the IPSec tunnel (`FGT-LAB01`).
- **IAM Least Privilege:** `AdministratorAccess` keys are prohibited in scripts or `n8n` credentials; every integration uses a dedicated IAM principal scoped to specific resource ARNs.
- **AWS Budgets:** Billing alarm configured at **$1.00 USD** with proactive alerts at 50% and 80% thresholds.

---

## 🇺🇸 English

### 1. Objective
Evolve the current `Linux-Lab` hybrid topology (`FGT-LAB01` $\leftrightarrow$ `AWS / AWS-SIM01` via IPSec tunnel `aws-vpn`) by implementing Enterprise Cloud design standards: **Multi-VPC + Transit Gateway**, **Infrastructure as Code (Terraform + Ansible)**, layered **Zero-Trust** security, resilient **Event-Driven messaging (`SNS/SQS/Lambda`)**, unified observability, and **Disaster Recovery (DRP)** drills with measurable RTO/RPO metrics.

---

### 2. Implementation Summary & Deliverables
- **Phase 1 — Hybrid Networking (Multi-VPC & TGW):** 3-tier segmentation for `VPC-PROD` (`172.31.0.0/16`: Public ALB/NAT, Private App, Isolated Private Data) interconnected with `VPC-SHARED` (`172.32.0.0/16`) and `FGT-LAB01` (`10.10.30.0/24`) via **AWS Transit Gateway (`TGW-HUB`)** with strict route isolation.
- **Phase 2 — IaC, Zero-Trust & Event-Driven Automation:** Modular **Terraform (HCL)** provisioning (compatible with **AWS Free Tier** or **LocalStack**) feeding dynamic inventories to **Ansible** for OS hardening and **Zabbix (`MON01`) / Wazuh (`SEC01`)** agent deployment. Includes chained Security Groups, least-privilege IAM roles, **VPC Flow Logs + CloudTrail** forwarding to Wazuh, **SQS** durable event buffering, and a serverless **Dead Man's Switch** (`API Gateway` + `Lambda` + `DynamoDB` + `SNS`).
- **Phase 3 — High Availability, Unified Grafana & DRP (`Chaos Drill #2`):** Multi-AZ **ALB** load balancing, unified hybrid dashboard on `MON01`, ransomware-proof **S3 Object Lock** backups, and a controlled failover drill measuring real **RTO/RPO** with closed-loop **Zabbix $\rightarrow$ n8n $\rightarrow$ GLPI** incident ticketing.

### 3. Repository Artifacts
1. `docs/lab-plus-aws.md`: Technical roadmap, Multi-VPC/TGW topology, and FinOps/Zero-Trust guardrails.
2. `docs/aws-hybrid-architecture.md`: IP addressing plan, subnet matrix, and TGW/FortiGate routing tables.
3. `terraform/aws-vpc-lab/`: Modularized IaC code (`main.tf`, `variables.tf`, `security_groups.tf`, `iam.tf`).
4. `runbooks/drp-cloud-failover.md`: Standard Operating Procedure (SOP) and timed results for *Chaos Drill #2* (RTO/RPO + GLPI ticket evidence).
