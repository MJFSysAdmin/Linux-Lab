# Purple Team & SIEM Validation Plan: Linux-Lab Endpoints

## 1. Objetivo / Objective

* **ES:** Validar la capacidad de deteccion, telemetria y correlacion de alertas de Wazuh SIEM (SIEM01, 10.10.30.40) mediante pruebas controladas contra los 6 endpoints activos del laboratorio.
* **EN:** Validate detection, telemetry ingestion, and alert correlation on Wazuh SIEM (SIEM01, 10.10.30.40) through controlled tests against all 6 active lab endpoints.

## 2. Alcance (Endpoints Activos) / Scope

| ID | Hostname | IP | SO / OS | Rol / Role |
| :--- | :--- | :--- | :--- | :--- |
| 002 | marce-Latitude-5440 | 192.168.0.33 | Ubuntu 26.04.1 LTS | Workstation / Atacante controlado |
| 003 | IAM01 | 10.10.30.30 | Ubuntu 26.04.1 LTS | IAM / Secrets Server |
| 004 | mon01 | 10.10.10.20 | Ubuntu 26.04.1 LTS | Monitoring Server |
| 005 | DC01 | 10.10.10.10 | Windows Server 2025 | Active Directory DC |
| 006 | MF000002 | 10.10.10.100 | Windows 11 Enterprise | Endpoint interno |
| 007 | MF000001 | 192.168.0.124 | Windows 11 Enterprise | Endpoint gestion/host |

## 3. Escenarios de Prueba y Respuesta Esperada / Test Cases

### T1. Reconocimiento de Red (Port Scan) / Network Reconnaissance
* **Origen -> Destino:** marce-Latitude-5440 (192.168.0.33) -> IAM01 (10.10.30.30), mon01 (10.10.10.20), DC01 (10.10.10.10).
* **Accion / Action:** Escaneo TCP SYN/Connect limitado (nmap -sT -p 22,80,443,445,3389,5985).
* **Respuesta esperada en SIEM01:** Registros de conexion rechazada/permitida en logs de red/firewall si se ingieren, o eventos de servicio en endpoints Linux/Windows. Sin bloqueo destructivo.

### T2. Fuerza Bruta SSH (Linux) / SSH Brute Force
* **Origen -> Destino:** marce-Latitude-5440 -> IAM01 (10.10.30.30) y mon01 (10.10.10.20).
* **Accion / Action:** 6 a 8 intentos fallidos consecutivos de SSH con usuario inexistente (ej. testaudit).
* **Respuesta esperada en SIEM01:**
  * Regla 5710 (Attempt to login using a non-existent user, Level 5).
  * Regla 5712 (sshd: brute force trying to get access to the system, Level 10).
  * MITRE ATT&CK: T1110 (Brute Force).

### T3. Intentos Fallidos de Autenticacion Windows / Failed Logon (AD/Endpoints)
* **Origen -> Destino:** marce-Latitude-5440 / MF000001 -> DC01 (10.10.10.10) y MF000002 (10.10.10.100).
* **Accion / Action:** Intentos fallidos controlados via WinRM/SMB/RDP con credencial invalida.
* **Respuesta esperada en SIEM01:**
  * Event ID 4625 (Logon failure).
  * Reglas Wazuh 60122 (Logon failure - Unknown user or bad password, Level 5) y correlacion de multiples fallos (Level 10).
  * MITRE ATT&CK: T1110.001 (Password Guessing).

### T4. Integridad de Archivos (FIM / Syscheck) / File Integrity Monitoring
* **Destino / Target:** IAM01 (Linux: /etc/) y MF000001 o DC01 (Windows: carpeta monitoreada o System32/drivers/etc/hosts).
* **Accion / Action:** Crear, modificar y eliminar un archivo de prueba benigno (ej. wazuh_fim_test.txt).
* **Respuesta esperada en SIEM01:**
  * Reglas 554 (File added to the system), 550 (Integrity checksum changed), 553 (File deleted).
  * Visibilidad en el modulo File Integrity Monitoring de cada agente.

### T5. Ejecucion Sospechosa / PowerShell Logging (Windows)
* **Destino / Target:** MF000001 (192.168.0.124) o MF000002 (10.10.10.100).
* **Accion / Action:** Ejecutar un comando benigno codificado o de reconocimiento basico (whoami, net user) en PowerShell.
* **Respuesta esperada en SIEM01:**
  * Eventos de PowerShell / Sysmon (si esta activo) o Security Log 4688/4104.
  * Telemetria de linea de comando visible en Threat Hunting / Events.

## 4. Criterios de Exito / Success Criteria

* **ES:** Cada prueba debe generar evidencia verificable en SIEM01 (Threat Hunting / Security Events / FIM), registrando Agent Name, Rule ID, Level y timestamp. Posteriormente se documentaran los resultados reales en un reporte de ejecucion.
* **EN:** Each test must produce verifiable evidence on SIEM01 (Threat Hunting / Security Events / FIM), capturing Agent Name, Rule ID, Level, and timestamp. Actual results will be documented in a follow-up execution report.
