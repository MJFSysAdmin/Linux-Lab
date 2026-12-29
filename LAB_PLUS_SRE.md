---

## Pilar 2: DevSecOps en CI/CD y Gobierno de Secretos

Se incorpora seguridad preventiva automatizada en GitHub Actions y gestión dinámica de secretos con **HashiCorp Vault**:

1. **Secret & IaC Gate (`.github/workflows/devsecops-gate.yml`):**
   - **Gitleaks:** Inspecciona cada *commit* y *Pull Request* en busca de API keys, tokens o contraseñas expuestas antes de sincronizar cambios.
   - **Trivy:** Escanea manifiestos Kubernetes, Dockerfiles y archivos IaC bloqueando el despliegue ante hallazgos `HIGH` o `CRITICAL`.

2. **Gestión Dinámica de Secretos con HashiCorp Vault:**
   - `n8n` (`svc_n8n`) y Ansible se autentican vía AppRole de solo lectura (`secret/data/lab-ops/*`) para obtener credenciales con TTL corto en memoria durante los runbooks de auto-remediación, auditados en **Wazuh SIEM**.

### Checklist de Validación DevSecOps
- [ ] Workflow `devsecops-gate.yml` bloquea un *commit* de prueba con un token ficticio.
- [ ] Trivy valida sin hallazgos `CRITICAL` la carpeta `/gitops/k8s01/`.
- [ ] Flujo de `n8n` consume credenciales desde HashiCorp Vault sin secretos en texto plano.
