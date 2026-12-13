# Purple Team Execution Report: Wazuh SIEM Validation

## 1. Resumen Ejecutivo / Executive Summary

* **ES:** Se ejecutaron 5 pruebas controladas (T1-T5) contra los endpoints activos de Linux-Lab para validar la deteccion, telemetria y correlacion en SIEM01 (10.10.30.40). Se confirmo la deteccion efectiva en fuerza bruta SSH, FIM en Linux y fallos de logon en Windows AD, ademas de identificar brechas de visibilidad (NIDS y PowerShell logging) y ruido para tuning posterior.
* **EN:** Five controlled tests (T1-T5) were executed against active Linux-Lab endpoints to validate detection, telemetry, and correlation on SIEM01 (10.10.30.40). Detection was confirmed for SSH brute force, Linux FIM, and Windows AD logon failures, while identifying visibility gaps (NIDS and PowerShell logging) and alert noise for future tuning.

## 2. Matriz de Resultados / Results Matrix

| Test | Escenario / Scenario | Target | Estado / Status | Evidencia / Evidence |
| :--- | :--- | :--- | :--- | :--- |
| T1 | Network Recon (nmap) | IAM01, mon01, DC01 | Parcial (Gap NIDS) | Superficie TCP mapeada en 1.72s; sin alerta de port scan en SIEM01 |
| T2 | SSH Brute Force | IAM01 (10.10.30.30) | Validado (PASS) | Reglas 5710 (Level 5) y 5712 (Level 10) a las 22:21:26 |
| T3 | Failed Windows Logon | DC01 (10.10.10.10) | Validado (PASS) | Event ID 4625 (NTLM, Type 3, CORP\testaudit) desde 192.168.0.33 |
| T4 | FIM / Syscheck | IAM01 (10.10.30.30) | Validado (PASS) | Regla 554 (File '/etc/wazuh_fim_test.txt' added, Mode: scheduled) |
| T5 | PowerShell EncodedCmd | MF000001 (192.168.0.124) | No detectado (GAP) | Ejecucion exitosa (wazuh-t5-test); sin eventos 4104/4688 en SIEM01 |

## 3. Detalle Tecnico y Hallazgos / Technical Details & Findings

### T1. Reconocimiento de Red (nmap)
* **Comando:** nmap -sT -Pn -p 22,80,443,445,3389,5985 10.10.30.30 10.10.10.20 10.10.10.10
* **Superficie expuesta:**
  * IAM01 (10.10.30.30): 22, 80, 443 abiertos; 445, 3389, 5985 cerrados.
  * mon01 / zabbix.corp.marcelolab.local (10.10.10.20): 22, 80, 443 abiertos; 445, 3389, 5985 cerrados.
  * DC01 (10.10.10.10): 445, 3389, 5985 abiertos; 22, 80, 443 filtrados.
* **Hallazgo:** Wazuh no genera alertas de escaneo de red por si solo al no ingerir aun un NIDS (ej. Suricata/Zeek).

### T2. Fuerza Bruta SSH en IAM01
* **Resultado:** 8 intentos fallidos con usuario testaudit desde 192.168.0.33.
* **Alertas SIEM01:** Regla 5710 (Level 5) y correlacion 5712 (Level 10, sshd brute force) en tiempo real.

### T3. Fallo de Autenticacion Windows en DC01
* **Resultado:** Intentos SMB fallidos via smbclient con CORP\testaudit.
* **Telemetria SIEM01:** Event ID 4625 (AUDIT_FAILURE), Logon Type 3, NTLM (NtLmSsp), Status 0xc000006d / SubStatus 0xc0000064.

### T4. Integridad de Archivos (FIM) y Rootcheck en IAM01
* **Resultado:** Archivo /etc/wazuh_fim_test.txt detectado con alerta de adicion (Regla 554, Mode: scheduled) tras escaneo forzado (agent_control -r -u 003). Tambien se registraron reglas sudo (5402) y PAM (5501/5502).
* **Falso positivo identificado:** Regla 510 (rootcheck, Level 7) reporto troyano generico en /bin/diff. Verificado integro con dpkg -V diffutils (sin diferencias).
* **Ruido adicional:** Alertas continuas Apparmor DENIED (Regla 52002, Level 3) en IAM01.

### T5. Ejecucion PowerShell (EncodedCommand) en MF000001
* **Resultado:** Ejecucion exitosa de payload Base64 benigno (wazuh-t5-test) en C:\windows\temp.
* **Gap de visibilidad:** No se registraron eventos en SIEM01 al filtrar por MF000001 (falta habilitar Script Block Logging 4104, Process Creation 4688 o desplegar Sysmon).

## 4. Proximos Pasos (Hardening & Tuning) / Next Steps

* **PowerShell / Endpoint Visibility:** Habilitar PowerShell Script Block Logging (Event ID 4104) y desplegar Sysmon en DC01, MF000001 y MF000002, agregando los canales al ossec.conf del agente.
* **FIM Realtime:** Activar realtime="yes" en directorios criticos como /etc en servidores Linux para deteccion inmediata sin depender de escaneos programados.
* **SIEM Tuning:** Crear reglas locales en SIEM01 para suprimir el falso positivo de rootcheck en /bin/diff (Regla 510) y evaluar el ruido de Apparmor DENIED (Regla 52002) en IAM01.
* **Network IDS:** Integrar Suricata o Zeek para detectar reconocimiento de red (T1) a nivel de trafico.
