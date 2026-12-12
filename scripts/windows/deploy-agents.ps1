# ==============================================================================
# Script:  deploy-agents.ps1
# Purpose: Idempotently deploy and configure Zabbix Agent 2 and Wazuh Agent on
#          Windows 11 endpoints and Windows Server VMs.
# Usage:   Run in PowerShell as Administrator: .\deploy-agents.ps1
# ==============================================================================

#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"

# --- Configuration ---
$ZabbixServer = "10.10.10.20"
$WazuhManager = "10.10.30.40"
$HostName     = $env:COMPUTERNAME
$WazuhVer     = "4.9.2-1"
$ZabbixVer    = "7.0.22"

# --- Logging helpers for clear operator feedback ---
function Write-Info  { param([string]$Msg) Write-Host "[INFO]  $Msg" -ForegroundColor Cyan }
function Write-Ok    { param([string]$Msg) Write-Host "[OK]    $Msg" -ForegroundColor Green }
function Write-Warn  { param([string]$Msg) Write-Host "[WARN]  $Msg" -ForegroundColor Yellow }
function Write-Err   { param([string]$Msg) Write-Host "[ERROR] $Msg" -ForegroundColor Red }

Write-Info "Starting agent deployment on host '$HostName'..."

# --- Block 1: Network & firewall pre-flight check ---
# Verifies TCP reachability to MON01 (10051) and SIEM01 (1514/1515) prior to
# downloading or installing MSI packages.
Write-Info "[1/4] Checking TCP connectivity to MON01 and SIEM01..."
$Targets = @(
    @{ Host = $ZabbixServer; Port = 10051 },
    @{ Host = $WazuhManager; Port = 1514  },
    @{ Host = $WazuhManager; Port = 1515  }
)

$ConnectivityOk = $true
foreach ($t in $Targets) {
    try {
        $result = Test-NetConnection -ComputerName $t.Host -Port $t.Port -WarningAction SilentlyContinue
        if ($result.TcpTestSucceeded) {
            Write-Ok "Reachable: $($t.Host):$($t.Port)"
        } else {
            Write-Err "Unreachable: $($t.Host):$($t.Port) (verify routing and FW01 rules)"
            $ConnectivityOk = $false
        }
    } catch {
        Write-Err "Connectivity test failed for $($t.Host):$($t.Port) -> $($_.Exception.Message)"
        $ConnectivityOk = $false
    }
}

if (-not $ConnectivityOk) {
    Write-Err "Pre-flight connectivity checks failed. Fix FW01/routing and re-run."
    exit 2
}

# --- Block 2: Wazuh Agent installation and service startup ---
# Downloads the official Wazuh MSI if WazuhSvc is missing, performs a silent
# install pointing to SIEM01, cleans up temporary files, and starts the service.
Write-Info "[2/4] Deploying and configuring Wazuh Agent..."
$WazuhMsi = Join-Path $env:TEMP "wazuh-agent.msi"
try {
    if (-not (Get-Service -Name "WazuhSvc" -ErrorAction SilentlyContinue)) {
        $WazuhUrl = "https://packages.wazuh.com/4.x/windows/wazuh-agent-$WazuhVer.msi"
        Write-Info "Downloading Wazuh Agent MSI ($WazuhVer)..."
        Invoke-WebRequest -Uri $WazuhUrl -OutFile $WazuhMsi -UseBasicParsing

        Write-Info "Installing Wazuh Agent silently (Manager: $WazuhManager)..."
        $WazuhProc = Start-Process msiexec.exe `
            -ArgumentList "/i `"$WazuhMsi`" /q WAZUH_MANAGER=`"$WazuhManager`" WAZUH_AGENT_NAME=`"$HostName`"" `
            -Wait -PassThru

        if ($WazuhProc.ExitCode -ne 0) {
            throw "msiexec returned exit code $($WazuhProc.ExitCode)."
        }
        Write-Ok "Wazuh Agent installed."
    } else {
        Write-Ok "Wazuh Agent is already installed. Ensuring service is running."
    }

    Set-Service -Name "WazuhSvc" -StartupType Automatic
    Start-Service -Name "WazuhSvc"
    Write-Ok "WazuhSvc started ($HostName -> $WazuhManager)."
} catch {
    Write-Err "Wazuh Agent deployment failed: $($_.Exception.Message)"
    exit 3
} finally {
    if (Test-Path $WazuhMsi) { Remove-Item $WazuhMsi -Force -ErrorAction SilentlyContinue }
}

# --- Block 3: Zabbix Agent 2 installation and service startup ---
# Downloads Zabbix Agent 2 MSI if missing, installs silently with Active checks
# and HostMetadata=Windows for Auto-registration, and starts the service.
Write-Info "[3/4] Deploying and configuring Zabbix Agent 2..."
$ZabbixMsi = Join-Path $env:TEMP "zabbix_agent2.msi"
try {
    if (-not (Get-Service -Name "Zabbix Agent 2" -ErrorAction SilentlyContinue)) {
        $ZabbixUrl = "https://cdn.zabbix.com/zabbix/binaries/stable/7.0/$ZabbixVer/zabbix_agent2-$ZabbixVer-windows-amd64-openssl.msi"
        Write-Info "Downloading Zabbix Agent 2 MSI ($ZabbixVer)..."
        Invoke-WebRequest -Uri $ZabbixUrl -OutFile $ZabbixMsi -UseBasicParsing

        Write-Info "Installing Zabbix Agent 2 silently (Server: $ZabbixServer)..."
        $ZbxArgs = @(
            "/i", "`"$ZabbixMsi`"", "/qn",
            "SERVER=`"$ZabbixServer`"",
            "SERVERACTIVE=`"$ZabbixServer`"",
            "HOSTNAME=`"$HostName`"",
            "HOSTMETADATA=`"Windows`"",
            "ENABLEPATH=1"
        )
        $ZbxProc = Start-Process msiexec.exe -ArgumentList $ZbxArgs -Wait -PassThru
        if ($ZbxProc.ExitCode -ne 0) {
            throw "msiexec returned exit code $($ZbxProc.ExitCode)."
        }
        Write-Ok "Zabbix Agent 2 installed."
    } else {
        Write-Ok "Zabbix Agent 2 is already installed. Ensuring service is running."
    }

    Set-Service -Name "Zabbix Agent 2" -StartupType Automatic
    Start-Service -Name "Zabbix Agent 2"
    Write-Ok "Zabbix Agent 2 started ($HostName -> $ZabbixServer)."
} catch {
    Write-Err "Zabbix Agent 2 deployment failed: $($_.Exception.Message)"
    exit 4
} finally {
    if (Test-Path $ZabbixMsi) { Remove-Item $ZabbixMsi -Force -ErrorAction SilentlyContinue }
}

# --- Block 4: Final service health summary ---
# Displays final service states so the operator can verify success immediately.
Write-Info "[4/4] Verifying final service status..."
$WazuhState = (Get-Service -Name "WazuhSvc" -ErrorAction SilentlyContinue).Status
$ZbxState   = (Get-Service -Name "Zabbix Agent 2" -ErrorAction SilentlyContinue).Status

Write-Info "Summary for '$HostName':"
Write-Info "  - Zabbix Agent 2 : $ZbxState"
Write-Info "  - WazuhSvc       : $WazuhState"

if ($WazuhState -eq "Running" -and $ZbxState -eq "Running") {
    Write-Ok "Deployment completed successfully."
    exit 0
} else {
    Write-Warn "One or more services are not running. Inspect Windows Event Viewer / service logs."
    exit 5
}
