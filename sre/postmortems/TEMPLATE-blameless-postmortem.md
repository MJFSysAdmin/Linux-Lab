# Postmortem Blameless: [PM-2026-XX] Degradación de Conectividad Híbrida IPSec

- **Fecha del incidente:** YYYY-MM-DD
- **Severidad:** SEV-2 (Degradación de enlace híbrido)
- **Estado:** Resuelto / Documentado
- **Impacto en Error Budget:** -4.2% del presupuesto mensual (1 min 48 seg de indisponibilidad)

## 1. Resumen Ejecutivo
Breve descripción del evento, servicio afectado (`172.31.1.10:8080`), impacto observado y mecanismo de recuperación aplicado.

## 2. Métricas Clave de Confiabilidad
- **T0 (Inicio de falla):** 14:00:00 UTC-3
- **T1 (Detección Zabbix/Prometheus):** 14:00:18 UTC-3 (**MTTD: 18s**)
- **T2 (Ejecución auto-remediación n8n):** 14:00:24 UTC-3
- **T3 (Servicio restaurado y verificado):** 14:01:48 UTC-3 (**MTTR: 1m 30s**)

## 3. Análisis de Causa Raíz (5 Whys)
1. ¿Por qué falló el endpoint `172.31.1.10:8080`? Porque el túnel IPSec dejó de cursar tráfico.
2. ¿Por qué dejó de cursar tráfico? Porque se interrumpió la negociación DPD (Dead Peer Detection) en la fase 2.
3. ¿Por qué no conmutó automáticamente? Porque la ruta estática de respaldo tenía mayor distancia administrativa sin *health-check* activo.

## 4. Qué funcionó bien vs. Qué mejorar
- **Funcionó bien:** Correlación inmediata entre Zabbix y `n8n` (< 20s) y apertura automática del ticket en GLPI con contexto completo.
- **A mejorar:** Implementar *IP SLA / Link Monitor* nativo en `FGT-LAB01` para conmutación sub-segundo antes de disparar la remediación por API.

## 5. Action Items (Tareas Preventivas)
- [ ] Configurar `link-health-monitor` en `FGT-LAB01` sobre `172.31.1.10` (Prioridad: Alta).
- [ ] Agregar panel de *Burn Rate* en Grafana con alerta preventiva al 5% de consumo del Error Budget (Prioridad: Media).
