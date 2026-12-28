# Module: AI, Agentic Workflows & LLM Security Governance

## 1. Objective
Establish deterministic security controls, threat modeling, and human-in-the-loop (HITL) guardrails for AI-assisted operations and automated SOAR pipelines within `MJFSysAdmin/Linux-Lab`, aligned with **OWASP Top 10 for LLM Applications** and **NIST AI RMF**.

---

## 2. Scope & Architecture Boundary
This module governs all automated workflows where Large Language Models (LLMs), API connectors, or autonomous agents interact with infrastructure telemetry, ticketing, or firewall containment:

* **Ingestion & Telemetry:** `Wazuh SIEM` alerts, `Sysmon` event logs, and `Zabbix 7.0` operational triggers.
* **Orchestration & AI Triage:** `n8n` SOAR pipelines invoking LLM endpoints for alert enrichment, IOC correlation, and remediation drafting.
* **Execution & Ticketing Targets:** `GLPI` incident tickets, `FortiGate (FGT-LAB01)` REST API address groups, and `GitHub` CI/CD pull requests.

---

## 3. Threat Model (OWASP LLM Top 10 & STRIDE Mapping)

| Risk ID | OWASP LLM / STRIDE Category | Attack Vector in Lab Context | Mandatory Control / Mitigation |
| :--- | :--- | :--- | :--- |
| **AI-01** | **LLM01: Prompt Injection** *(Tampering / EoP)* | Malicious payload embedded inside a raw syslog message, HTTP User-Agent, or hostname parsed by the `n8n` AI triage node to hijack remediation commands. | Strict input sanitization; XML/JSON delimiter isolation (`<untrusted_telemetry>...</untrusted_telemetry>`); system prompt hardening forbidding instruction execution from telemetry fields. |
| **AI-02** | **LLM02: Sensitive Information Disclosure** *(Info Disclosure)* | Leakage of internal RFC1918 topology, credentials, API tokens, or PII into external LLM inference APIs or unencrypted workflow logs. | Pre-inference regex/DLP scrubbing in `n8n`; secret injection solely via runtime environment variables; zero secrets in prompt context. |
| **AI-03** | **LLM06: Excessive Agency** *(Elevation of Privilege)* | Compromised or hallucinating LLM agent directly executing destructive actions (e.g., blocking critical gateway IPs on `FGT-LAB01` or altering `k3s` network policies). | **Strict Human-in-the-Loop (HITL) Gate:** AI agents operate with read/draft permissions only; state-changing API calls require explicit operator approval and schema validation. |
| **AI-04** | **LLM05: Improper Output Handling** *(Tampering)* | Unvalidated LLM JSON output passed directly into shell scripts, SQL queries, or FortiGate API payloads. | Deterministic JSON Schema validation + IPv4/CIDR allowlist/denylist verification (blocking RFC1918/loopback/management subnets from automated quarantine) prior to API execution. |
| **AI-05** | **Repudiation & Auditability** *(Repudiation)* | Inability to trace whether a firewall rule or ticket change originated from deterministic logic, an AI suggestion, or a human operator. | Immutable structured audit log (`correlation_id`, `prompt_hash`, `model_version`, `approver_id`, `timestamp`) written to `Wazuh` and `GLPI`. |

---

## 4. Guardrail Implementation Checklist (`n8n` + `FGT-LAB01`)

- [ ] **Least-Privilege Service Accounts:** Dedicated API token on `FGT-LAB01` scoped exclusively to the `SOAR_QUARANTINE_GRP` address group (no global admin or policy-delete rights).
- [ ] **Deterministic Target Validation:** Hardcoded pre-flight check in `n8n` rejecting quarantine actions targeting `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, DNS resolvers, and management jump hosts.
- [ ] **Approval Gate:** Webhook / Slack / Telegram / GLPI approval step required before `POST` requests reach `FGT-LAB01` REST API.
- [ ] **Policy-as-Code Verification:** `OPA / Rego` rule validating that no workflow configuration exposes unauthenticated webhooks or hardcoded API keys.

---

## 5. References & Standards Alignment
* **OWASP Top 10 for Large Language Model Applications** (LLM01, LLM02, LLM05, LLM06)
* **NIST AI Risk Management Framework (AI RMF 1.0)** — *Govern, Map, Measure, Manage*
* **ISO/IEC 27001:2022** — Annex A.5 (Access Control), A.8 (Configuration & Logging)