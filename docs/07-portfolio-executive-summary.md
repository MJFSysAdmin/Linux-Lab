# Stage 07 — Enterprise Homelab Portfolio & Architectural Summary

- **Repository:** `MJFSysAdmin/Linux-Lab`
- **Domain:** `corp.marcelolab.local`
- **Role Focus:** Cloud Security Engineer / Platform & SRE Engineer / DevSecOps

## Executive Overview
End-to-end enterprise infrastructure engineered from bare-metal virtualization (`Proxmox VE`) and Active Directory hardening up to Hybrid Cloud (`AWS VPC` over `IPSec IKEv1/ESP`), closed-loop SOAR (`Wazuh -> n8n -> GLPI` in 4.3s), and Cloud-Native Zero-Trust Kubernetes (`K3s` + `Cilium eBPF` + `ArgoCD` + `Prometheus/Grafana`).

## Key Engineering Milestones
1. **Core Infrastructure & Identity (Stages 01–05):** Multi-VLAN segmentation (`pfSense`), Windows/Linux fleet hardening (TLS 1.2+, LAPS, gMSA, CIS benchmarks), and continuous vulnerability scanning (`OpenVAS GVM`).
2. **Zero-Trust SOC, SOAR & WORM DR (Plus 01–06):** Centralized SIEM (`Wazuh 4.x`), OIDC SSO (`Keycloak` + `Vault`), automated incident triage (`n8n`), and immutable `MinIO S3` + `Restic` backups with verified 89s RTO.
3. **Cloud-Native SRE, eBPF & GitOps (Plus 07 & Stage 06):** Terraform-provisioned `K3s` (`12 GiB RAM`, hardened `eviction-hard`), kernel-level `default-deny-all` microsegmentation (`Cilium/Hubble`), self-healing GitOps (`ArgoCD`), CI policy guardrails (`OPA/Rego + Conftest`), and idempotent Ansible playbooks (`deploy_n8n.yaml`).
4. **Hybrid Cloud & Chaos Engineering (Plus 08 & Lab++):** Site-to-site `FortiGate <-> AWS VPC` VPN tunnel with automated failover chaos drills.
