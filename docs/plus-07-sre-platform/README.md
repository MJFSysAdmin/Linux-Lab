# Plus 07 — Lab Integration: SRE & Cloud-Native Platform Engineering

> **Idioma / Language:** Español & English

---

## 1. Objetivo Arquitectónico / Architectural Objective

### 🇪🇸 Español
Esta fase extiende la infraestructura empresarial híbrida de **Linux-Lab** (`corp.marcelolab.local`) hacia el paradigma de **Site Reliability Engineering (SRE)** y **Platform Engineering**. Mientras que las etapas previas consolidaron el aprovisionamiento tradicional de servidores, identidad federada, observabilidad base y respuesta automatizada ante incidentes (`Wazuh → n8n → GLPI`), este módulo introduce:

1. **Orquestación de contenedores** mediante un clúster ligero de Kubernetes (`k3s`) sobre Proxmox.
2. **Observabilidad Cloud-Native** basada en métricas (`Prometheus` + `Grafana` + `Alertmanager`).
3. **Infraestructura como Código (IaC) y CI/CD con DevSecOps** (`Terraform` + `GitHub Actions` / `GitLab CI` + escaneo SAST/vulnerabilidades).
4. **Ingeniería de Fiabilidad Operativa**, formalizando indicadores técnicos (`SLIs`), objetivos de nivel de servicio (`SLOs`), presupuestos de error (*Error Budgets*) y gestión de incidentes mediante *Postmortems* sin culpas (*blameless*).

### 🇺🇸 English
This phase extends the **Linux-Lab** (`corp.marcelolab.local`) hybrid enterprise infrastructure into the **Site Reliability Engineering (SRE)** and **Platform Engineering** paradigm. While previous stages consolidated traditional server provisioning, federated identity, baseline observability, and automated incident response (`Wazuh → n8n → GLPI`), this module introduces:

1. **Container orchestration** via a lightweight Kubernetes cluster (`k3s`) running on Proxmox.
2. **Cloud-Native observability** driven by time-series metrics (`Prometheus` + `Grafana` + `Alertmanager`).
3. **Infrastructure as Code (IaC) and DevSecOps CI/CD** (`Terraform` + `GitHub Actions` / `GitLab CI` + SAST/vulnerability scanning).
4. **Operational Reliability Engineering**, formalizing Service Level Indicators (`SLIs`), Service Level Objectives (`SLOs`), `Error Budgets`, and blameless `Postmortems`.

---

## 2. Integración en la Topología Existente / Integration into Existing Topology (`corp.marcelolab.local`)

| Componente / Component | Nodo / Node & Network | Integración / Ecosystem Integration |
| :--- | :--- | :--- |
| **Kubernetes Cluster (`k3s`)** | `K8S01` (Ubuntu VM on Proxmox, Services VLAN `10.10.30.0/24`) | **ES:** Enrutamiento y firewall gestionados por **pfSense (`FW01`)**; resolución interna vía **DNS (`DC01`)**.<br>**EN:** Routing and firewall rules managed by **pfSense (`FW01`)**; internal DNS resolution via **`DC01`**. |
| **Secrets & Identity Management** | Integrated with `IAM01` (`10.10.30.x`) | **ES:** Inyección de credenciales en pods vía **HashiCorp Vault** y autenticación OIDC con **Keycloak**.<br>**EN:** Pod secret injection via **HashiCorp Vault** and OIDC authentication via **Keycloak**. |
| **Observability & Metrics** | `kube-prometheus-stack` on `K8S01` | **ES:** Complementa a **Zabbix (`MON01`)** y **Uptime Kuma (`LINUX01`)**; *Alertmanager* envía webhooks a **n8n** para abrir tickets en **GLPI**.<br>**EN:** Complements **Zabbix (`MON01`)** and **Uptime Kuma (`LINUX01`)**; *Alertmanager* sends webhooks to **n8n** for automated **GLPI** ticket creation. |
| **IaC & CI/CD Pipeline** | Workstation (`marce-Latitude-5440`) + GitHub/GitLab | **ES:** **Terraform** aprovisiona VMs contra la API de **Proxmox**; pipelines ejecutan escaneo de seguridad (**Trivy / Semgrep**) previo al despliegue.<br>**EN:** **Terraform** provisions VMs directly against the **Proxmox** API; CI pipelines enforce security scanning (**Trivy / Semgrep**) prior to deployment. |

---

## 3. Diseño Técnico por Dominios / Technical Design by Domain

### 3.1. Contenedores y Orquestación / Containers & Orchestration (`Docker` + `k3s`)
* **🇪🇸 Propósito:** Migrar cargas de trabajo desde ejecución en host/Docker Compose hacia manifiestos declarativos orquestados con auto-recuperación (*self-healing*), escalado horizontal y despliegues sin interrupción (*rolling updates*).
* **🇺🇸 Purpose:** Migrate workloads from standalone host/Docker Compose execution to declarative orchestrated manifests supporting self-healing, horizontal scaling, and zero-downtime rolling updates.
* **Workloads & Resources:**
  * Dedicated Namespaces: `sre-apps`, `monitoring`, `security`.
  * Standard Kubernetes primitives: `Deployment`, `Service` (`ClusterIP` / `NodePort`), `Ingress` (Traefik), `ConfigMap`, and `Secret`.
* **Git Evidence Paths:**
  * `k8s/namespaces/`
  * `k8s/apps/sample-service/deployment.yaml`
  * `k8s/apps/sample-service/service-ingress.yaml`

### 3.2. Observabilidad Cloud-Native / Cloud-Native Observability (`Prometheus` + `Grafana` + Logs)
* **🇪🇸 Propósito:** Evolucionar del monitoreo basado únicamente en estado de host a la recolección de series temporales (*scraping*) para medir las **4 Señales Doradas de SRE** (*Latencia, Tráfico, Errores y Saturación*).
* **🇺🇸 Purpose:** Evolve from host-only monitoring to time-series metric scraping to track the **Four Golden Signals of SRE** (*Latency, Traffic, Errors, and Saturation*).
* **Telemetry Architecture:**
  * **Prometheus:** Control-plane scraping (`k3s`), host metrics (`node-exporter`), and HTTP synthetic probes (`blackbox-exporter`).
  * **Grafana:** Operational dashboards using **PromQL** to track HTTP success rates, p95/p99 latency, and pod resource consumption.
  * **Log Correlation:** Forwarding container and audit events into the existing **Wazuh Indexer / OpenSearch** stack to maintain a unified log plane.
* **Git Evidence Paths:**
  * `monitoring/prometheus/prometheus-values.yaml`
  * `monitoring/prometheus/alert-rules-sre.yaml`
  * `monitoring/grafana/dashboards/sre-golden-signals.json`

### 3.3. Infraestructura como Código y CI/CD / IaC & DevSecOps CI/CD (`Terraform` + `Security Gate`)
* **🇪🇸 Propósito:** Eliminar el aprovisionamiento manual de infraestructura y garantizar que cada cambio de código o manifiesto supere controles automatizados de seguridad antes de desplegarse.
* **🇺🇸 Purpose:** Eliminate manual infrastructure provisioning and enforce automated security gates before any configuration or container change reaches the cluster.
* **Workflow Pipeline:**
  1. **Provisioning (`Terraform`):** Declarative definition of VM `K8S01` on Proxmox (`CPU`, `RAM`, disk, `vmbr1` / VLAN `10.10.30.0/24` NIC, and `cloud-init`), complementing **Ansible** for post-boot configuration management.
  2. **CI/CD Pipeline (`GitHub Actions` / `GitLab CI`):**
     * *Stage 1 — Lint & Validation:* YAML manifest validation (`kubeconform`) and Terraform validation (`terraform validate`).
     * *Stage 2 — Security Gate (SAST / Container Scan):* Static code analysis and container image vulnerability scanning via **Trivy** (blocking deployment on `CRITICAL` findings).
     * *Stage 3 — Deploy:* Controlled rollout of manifests to `k3s`.
* **Git Evidence Paths:**
  * `terraform/proxmox/k8s-node.tf`
  * `terraform/proxmox/variables.tf`
  * `.github/workflows/sre-ci-secops.yml`

### 3.4. Gestión de Fiabilidad / Reliability Engineering (`SLIs`, `SLOs` & `Postmortems`)
* **🇪🇸 Propósito:** Vincular la telemetría técnica con compromisos operativos medibles y formalizar el aprendizaje ante fallos mediante análisis sin culpas (*blameless*).
* **🇺🇸 Purpose:** Bind technical telemetry to measurable operational targets and institutionalize failure analysis through blameless engineering practices.
* **Lab Reliability Baseline:**
  * **SLI (Service Level Indicator):** Percentage of successful HTTP requests (`status != 5xx`) and requests served under `< 300 ms` latency, sampled every 5 minutes via `blackbox-exporter`.
  * **SLO (Service Level Objective):** **99.5%** monthly availability target for core lab services.
  * **Error Budget:** **0.5%** monthly unavailability allowance (~3.6 hours). Exceeding the fast *burn-rate* threshold freezes non-critical deployments and triggers an automated incident in **GLPI** via **n8n**.
* **Blameless Postmortem Structure (`PM-XXX`):**
  * Executive summary and *Error Budget* impact.
  * Exact timeline (Prometheus/Wazuh detection, GLPI ticket creation, mitigation, resolution).
  * Root Cause Analysis (*5 Whys*).
  * Corrective and preventive action items with owner and due date.
* **Git Evidence Paths:**
  * `docs/plus-07-sre-platform/slo-definitions.md`
  * `docs/plus-07-sre-platform/postmortems/PM-001-template.md`

---

## 4. Plan de Implementación / Implementation Roadmap

- [x] **Milestone 1 — IaC Provisioning:** Define `K8S01` in Terraform against Proxmox API and run baseline Ansible bootstrap.
- [x] **Milestone 2 — Container Orchestration:** Deploy `k3s` on `K8S01`, integrate secrets with HashiCorp Vault, and deploy initial workload via YAML manifests.
- [x] **Milestone 3 — Observability & SOAR Bridge:** Deploy `Prometheus` + `Grafana` + `Blackbox Exporter` and wire *Alertmanager* webhooks into `n8n → GLPI`.
- [x] **Milestone 4 — CI/CD & DevSecOps Gate:** Configure automated pipeline with YAML validation and `Trivy` vulnerability scanning.
- [x] **Milestone 5 — Chaos Exercise & Postmortem:** Execute controlled pod/memory failure exercise, verify SLI/SLO alert trigger, and publish `PM-001` in Git.

---

## 5. Criterios de Aceptación / Acceptance Criteria

1. **Reproducible IaC:** Provisioning and teardown of `K8S01` is fully reproducible via `terraform apply` / `terraform destroy` without manual Proxmox UI intervention.
2. **Automated Security Gate:** Pushing changes to Git triggers automated validation and vulnerability scanning prior to cluster rollout.
3. **Real-Time SLO Tracking:** Grafana displays live compliance against the **99.5% SLO** and remaining **Error Budget**.
4. **Closed-Loop Incident Response:** Simulated service degradation triggers *Alertmanager* → **n8n**, creating a categorized incident in **GLPI** linked to its remediation runbook.

### Zero-Trust CNI & SRE Observability Dashboard (`K8S01`)
![Zero-Trust CNI & SRE Overview](07-plus-grafana-dashboard1.png)
