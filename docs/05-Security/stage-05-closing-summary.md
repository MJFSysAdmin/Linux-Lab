# Stage 05 — Closing Summary (Vulnerability Management & Security Baseline)

## Status
* **Stage:** `05-Security` — **Completed**
* **Primary Host:** `sec01.corp.marcelolab.local` (`10.10.10.21`)

## Key Deliverables Completed
1. Provisioned `sec01` VM and deployed Greenbone Community Edition (OpenVAS) via Docker Compose.
2. Expanded `sec01` root storage online (`63G` -> `83G`) to accommodate PostgreSQL SCAP/NVT/CERT/GVMD_DATA feeds.
3. Synchronized all 4 threat intelligence feeds (`NVT`, `SCAP`, `CERT`, `GVMD_DATA`) to `Current`.
4. Executed baseline `Full and fast` vulnerability scan (`Baseline Lab Scan - Marcelo Lab`, Report `e35929a1-9371-4575-afd1-3b30347bfc29`) across 4 core lab hosts with **0 Critical/High** open findings and 3 Medium hardening candidates identified for remediation.

## Documentation & Evidence
* `docs/05-Security/stage-05-sec01-vm-created.md`
* `docs/05-Security/stage-05-openvas-deployment.md`
* `docs/05-Security/assets/05-stage05-baseline-lab-scan-running.png` .. `10-stage05-baseline-closed-cves.png`
