# ADR-001: Aislamiento de Tráfico Híbrido y Gestión Centralizada de Secretos para AWS-SIM01

* **Estado:** Aceptado
* **Fecha:** 2026-12-26
* **Dominio:** Infraestructura Híbrida / Cloud Security

## Contexto
Se requiere conectar el entorno on-premise (Proxmox / FortiGate `FGT-LAB01`) con una instancia de simulación cloud (`AWS-SIM01`) para exponer servicios internos (`aws-internal-app` en `172.31.1.10:8080`) sin publicar puertos administrativos a Internet ni hardcodear credenciales en repositorios Git.

## Decisión
1. Establecer un túnel IPSec Site-to-Site con políticas estrictas de filtrado (solo `PING` y `TCP/8080`, bloqueando `TCP/22` sobre el túnel).
2. Centralizar la PSK del túnel y los tokens de API (`svc_n8n`, `GLPI`) en **HashiCorp Vault**, inyectándolos dinámicamente en tiempo de ejecución.

## Alternativas Descartadas
* **Exposición pública con Reverse Proxy / WAF directo:** Mayor superficie de ataque innecesaria para un servicio estrictamente interno.
* **Variables de entorno estáticas en `.env`:** Riesgo de exposición accidental en commits y dificultad para auditar rotación de secretos.

## Consecuencias
* **Positivas:** Superficie de ataque mínima, trazabilidad completa de acceso a secretos y alineación con principios Zero Trust.
* **Negativas / Trade-offs:** Dependencia operativa de la disponibilidad de Vault durante el arranque de servicios automatizados (mitigado mediante monitoreo en Zabbix).
