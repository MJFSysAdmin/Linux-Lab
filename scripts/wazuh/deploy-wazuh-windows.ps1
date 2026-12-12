<#
.SYNOPSIS
    Deploy idempotente de Wazuh Agent 4.9.2-1 en hosts Windows (local o remoto vía WinRM).
.DESCRIPTION
    Soporta cache de credenciales DPAPI (Export-Clixml / Import-Clixml) para no pedir
    usuario/password en cada ejecución contra la flota Windows (ej. DC01, WIN11-01).
.EXAMPLE
    # 1) Guardar credencial cifrada con DPAPI una sola vez (en la PC Windows admin):
    Get-Credential | Export-Clixml "$env:USERPROFILE\.linux-lab-cred.xml"

    # 2) Desplegar en los 3 hosts Windows vía WinRM usando el cache DPAPI:
    .\deploy-wazuh-windows.ps1 -Targets "10.10.10.10","10.10.10.100","<IP_WIN_3>" -UseDpapiCache
#>
param(
    [string[]]$Targets = @("localhost"),
    [string]$ManagerIP = "10.10.30.40",
    [string]$WazuhVersion = "4.9.2-1",
    [string]$CredPath = "$env:USERPROFILE\.linux-lab-cred.xml",
    [switch]$UseDpapiCache
)

$ErrorActionPreference = "Stop"
$MsiUrl  = "https://packages.wazuh.com/4.x/windows/wazuh-agent-$WazuhVersion.msi"
$MsiFile = "C:\Windows\Temp\wazuh-agent-$WazuhVersion.msi"

$InstallBlock = {
    param($MsiUrl, $MsiFile, $ManagerIP, $WazuhVersion)

    $HostName = $env:COMPUTERNAME
    Write-Host "=== Deploy Wazuh Agent (Windows) -> Manager: $ManagerIP | Version: $WazuhVersion | Agent: $HostName ==="

    $svc = Get-Service -Name "WazuhSvc" -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq "Running") {
        Write-Host "[ OK ] WazuhSvc ya está instalado y corriendo en $HostName"
        return
    }

    if (-not $svc) {
        Write-Host "[INFO] Descargando $MsiUrl ..."
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $MsiUrl -OutFile $MsiFile -UseBasicParsing

        Write-Host "[INFO] Instalando wazuh-agent $WazuhVersion en $HostName ..."
        $argsList = "/i `"$MsiFile`" /q WAZUH_MANAGER=`"$ManagerIP`" WAZUH_AGENT_NAME=`"$HostName`" WAZUH_REGISTRATION_SERVER=`"$ManagerIP`""
        $proc = Start-Process -FilePath "msiexec.exe" -ArgumentList $argsList -Wait -PassThru
        if ($proc.ExitCode -ne 0) {
            throw "msiexec falló con código de salida $($proc.ExitCode)"
        }
    }

    Start-Service -Name "WazuhSvc"
    Set-Service -Name "WazuhSvc" -StartupType Automatic
    $svc = Get-Service -Name "WazuhSvc"
    Write-Host "[ OK ] WazuhSvc en estado '$($svc.Status)' en $HostName"
}

$Cred = $null
if ($UseDpapiCache) {
    if (-not (Test-Path $CredPath)) {
        Write-Host "[INFO] No existe cache DPAPI en $CredPath. Solicitando credencial para crearlo..."
        $Cred = Get-Credential
        $Cred | Export-Clixml -Path $CredPath
        Write-Host "[ OK ] Cache DPAPI guardado en $CredPath"
    } else {
        $Cred = Import-Clixml -Path $CredPath
        Write-Host "[ OK ] Credencial cargada desde cache DPAPI ($CredPath)"
    }
}

foreach ($t in $Targets) {
    if ($t -eq "localhost" -or $t -eq $env:COMPUTERNAME) {
        & $InstallBlock -MsiUrl $MsiUrl -MsiFile $MsiFile -ManagerIP $ManagerIP -WazuhVersion $WazuhVersion
    } else {
        Write-Host "`n>>> [WINDOWS] Conectando vía WinRM a $t ..."
        $invokeParams = @{
            ComputerName = $t
            ScriptBlock  = $InstallBlock
            ArgumentList = @($MsiUrl, $MsiFile, $ManagerIP, $WazuhVersion)
        }
        if ($Cred) { $invokeParams["Credential"] = $Cred }
        Invoke-Command @invokeParams
    }
}
