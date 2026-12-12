<#
.SYNOPSIS
    Deploy masivo e idempotente de Wazuh Agent 4.9.2-1 en Windows con Auto-Discovery.
.DESCRIPTION
    Pensado para ejecutarse desde un host administrativo (ej. DC01):
      1. Descubre equipos automáticamente vía Active Directory (Get-ADComputer) si está disponible.
      2. Barre las subredes indicadas buscando el puerto WinRM (5985/tcp) abierto para equipos fuera de AD.
      3. Instala/inicia WazuhSvc 4.9.2-1 en paralelo/secuencial usando cache de credenciales DPAPI.
.EXAMPLE
    # Ejecutar desde DC01 (descubre AD + subredes 10.10.10 y 10.10.30, usando cache DPAPI):
    .\deploy-wazuh-windows.ps1 -UseDpapiCache

    # Ejecutar especificando otras subredes o manager:
    .\deploy-wazuh-windows.ps1 -ManagerIP "10.10.30.40" -Subnets @("10.10.10","10.10.30") -UseDpapiCache
#>
param(
    [string]$ManagerIP = "10.10.30.40",
    [string]$WazuhVersion = "4.9.2-1",
    [string[]]$Subnets = @("10.10.10", "10.10.30"),
    [string]$CredPath = "$env:USERPROFILE\.linux-lab-cred.xml",
    [switch]$UseDpapiCache
)

$ErrorActionPreference = "Stop"
$MsiUrl  = "https://packages.wazuh.com/4.x/windows/wazuh-agent-$WazuhVersion.msi"
$MsiFile = "C:\Windows\Temp\wazuh-agent-$WazuhVersion.msi"

function Test-PortOpen {
    param([string]$IP, [int]$Port = 5985, [int]$TimeoutMs = 200)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect($IP, $Port, $null, $null)
        if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            $client.EndConnect($async)
            return $true
        }
        return $false
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

# 1. Auto-Discovery (AD + barrido WinRM 5985/tcp)
$Discovered = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

if (Get-Module -ListAvailable -Name ActiveDirectory) {
    Write-Host ">>> [DISCOVERY] Consultando Active Directory (Get-ADComputer)..."
    Import-Module ActiveDirectory -ErrorAction SilentlyContinue
    try {
        $adHosts = Get-ADComputer -Filter { Enabled -eq $true } -Properties DNSHostName | ForEach-Object {
            if ($_.DNSHostName) { $_.DNSHostName } else { $_.Name }
        }
        foreach ($h in $adHosts) { [void]$Discovered.Add($h) }
    } catch {
        Write-Warning "No se pudo consultar AD: $_"
    }
}

Write-Host ">>> [DISCOVERY] Barriendo subredes ($($Subnets -join ', ')) por WinRM (5985/tcp)..."
foreach ($prefix in $Subnets) {
    1..254 | ForEach-Object {
        $ip = "$prefix.$_"
        if ($ip -ne $ManagerIP -and (Test-PortOpen -IP $ip -Port 5985 -TimeoutMs 150)) {
            [void]$Discovered.Add($ip)
        }
    }
}

$Targets = @($Discovered | Sort-Object)
Write-Host "[INFO] Hosts Windows detectados ($($Targets.Count)): $($Targets -join ', ')"

if ($Targets.Count -eq 0) {
    Write-Warning "No se detectaron hosts Windows con AD ni WinRM (5985/tcp)."
    exit 0
}

# 2. Bloque de instalación idempotente
$InstallBlock = {
    param($MsiUrl, $MsiFile, $ManagerIP, $WazuhVersion)

    $HostName = $env:COMPUTERNAME
    Write-Host "=== Deploy Wazuh Agent (Windows) -> Manager: $ManagerIP | Version: $WazuhVersion | Agent: $HostName ==="

    $svc = Get-Service -Name "WazuhSvc" -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq "Running") {
        Write-Host "[ OK ] WazuhSvc ya está activo en $HostName"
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
            throw "msiexec falló con código $($proc.ExitCode)"
        }
    }

    Start-Service -Name "WazuhSvc"
    Set-Service -Name "WazuhSvc" -StartupType Automatic
    Write-Host "[ OK ] WazuhSvc '$((Get-Service WazuhSvc).Status)' en $HostName"
}

# 3. Cache DPAPI
$Cred = $null
if ($UseDpapiCache) {
    if (-not (Test-Path $CredPath)) {
        Write-Host "[INFO] Creando cache DPAPI en $CredPath ..."
        $Cred = Get-Credential
        $Cred | Export-Clixml -Path $CredPath
        Write-Host "[ OK ] Cache DPAPI guardado en $CredPath"
    } else {
        $Cred = Import-Clixml -Path $CredPath
        Write-Host "[ OK ] Credencial cargada desde cache DPAPI ($CredPath)"
    }
}

# 4. Ejecución sobre todos los hosts descubiertos
foreach ($t in $Targets) {
    $isLocal = ($t -eq $env:COMPUTERNAME) -or ($t -like "$($env:COMPUTERNAME).*") -or ($t -eq "localhost") -or ($t -eq "127.0.0.1")
    if ($isLocal) {
        Write-Host "`n>>> [LOCAL] $t"
        & $InstallBlock -MsiUrl $MsiUrl -MsiFile $MsiFile -ManagerIP $ManagerIP -WazuhVersion $WazuhVersion
    } else {
        Write-Host "`n>>> [WINRM] $t"
        try {
            $invokeParams = @{
                ComputerName = $t
                ScriptBlock  = $InstallBlock
                ArgumentList = @($MsiUrl, $MsiFile, $ManagerIP, $WazuhVersion)
            }
            if ($Cred) { $invokeParams["Credential"] = $Cred }
            Invoke-Command @invokeParams
        } catch {
            Write-Warning "[FAIL] No se pudo desplegar en ${t}: $_"
        }
    }
}
