
---

## 5. Checklist de Implementación y Evidencia para Portfolio

- [ ] **GitOps:** Carpeta `/gitops/k8s01` sincronizada con ArgoCD/Flux y captura de pantalla de recuperación automática tras un cambio manual (*drift test*).
- [ ] **SLOs:** Panel en Grafana mostrando SLI de disponibilidad ($99.9\%$), *Error Budget* restante y gráfico de *Burn Rate*.
- [ ] **Auto-remediación:** Flujo `n8n` actualizado con rama de acción correctiva y cálculo automático de **MTTD / MTTR** escrito en los comentarios del ticket GLPI.
- [ ] **Postmortem:** Primer ejercicio documentado en `/sre/postmortems/PM-2026-01-ipsec-chaos-drill.md` (usando [TEMPLATE-blameless-postmortem.md](../sre/postmortems/TEMPLATE-blameless-postmortem.md)).
