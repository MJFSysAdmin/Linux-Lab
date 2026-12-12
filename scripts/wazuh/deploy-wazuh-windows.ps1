param(
    [string]$ManagerIP = "10.10.30.40",
    [string]$AgentVersion = "4.9.2-1",
    [string]$AgentName = $env:COMPUTERNAME
)

$ErrorActionPreference = "Stop"
$MsiUrl = "https://packages.wazuh.com/4.x/windows/wazuh-agent-$AgentVersion.msi"
$MsiPath = "$env:TEMP\wazuh-agent.msi"

Write-Host "=== Deploy Wazuh Agent (Windows) -> Manager: $ManagerIP | Agent: $AgentName ==="

# 1. Descargar MSI
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -Uri $MsiUrl -OutFile $MsiPath -UseBasicParsing

# 2. Instalación silenciosa apuntando a SIEM01
$ArgsList = "/i `"$MsiPath`" /q WAZUH_MANAGER=`"$ManagerIP`" WAZUH_AGENT_NAME=`"$AgentName`""
Start-Process msiexec.exe -ArgumentList $ArgsList -Wait -NoNewWindow

# 3. Iniciar servicio
Start-Service -Name WazuhSvc
Set-Service -Name WazuhSvc -StartupType Automatic

# 4. Verificación rápida
$svc = Get-Service -Name WazuhSvc
if ($svc.Status -eq 'Running') {
    Write-Host "[ OK ] WazuhSvc activo en $AgentName" -ForegroundColor Green
} else {
    Write-Host "[FAIL] WazuhSvc no levantó en $AgentName" -ForegroundColor Red
    exit 1
}
