## Stage 03 — Estandarización por GPO para WinRM y Firewall

### Motivo
Evitar configuraciones manuales por host (como habilitar `WINRM-HTTP-In-TCP` / `WINRM-HTTP-In-TCP-NoScope` o ajustar `WinRM` a `Automatic` en `MF000002`) centralizando la política en `corp.marcelolab.local` desde `DC01`.

### Configuración recomendada en GPO (OU de Workstations)
- **Servicio WinRM:** `Windows Remote Management (WS-Management)` en inicio **Automatic**.
- **Firewall (Inbound Rules):** habilitar entrada **TCP 5985** (WinRM HTTP) para el perfil **Domain** (y reglas ICMPv4 acotadas a **Domain** solo si el laboratorio las requiere).
- **Estado de endpoints observado:**
  - `MF000002` (`10.10.10.100`): `WinRM` en `Running` / `Automatic` y WinRM (`5985`) verificado desde `DC01`.
  - `MF000001` (`192.168.0.124`): sin respuesta a ICMP ni TCP `5985` en la última prueba desde `DC01`; pendiente de verificar estado del host y aplicación de GPO.
