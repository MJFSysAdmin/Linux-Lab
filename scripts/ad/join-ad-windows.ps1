<#
.SYNOPSIS
    Unión idempotente de un host Windows a Active Directory con Auto-Discovery.
.DESCRIPTION
    Barre las subredes locales buscando un DC (LDAP/389), lee su RootDSE para
    obtener el FQDN del dominio, lo muestra en pantalla y pide confirmación antes de unir.
.EXAMPLE
    .\join-ad-windows.ps1 -UseDpapiCache
#>
param(
    [string[]]$Subnets = @(),
    [string]$CredPath = "$env:USERPROFILE\.linux-lab-cred.xml",
    [switch]$UseDpapiCache,
    [switch]$Restart
)

$ErrorActionPreference = "Stop"
$cs = Get-CimInstance -ClassName Win32_ComputerSystem

if ($cs.PartOfDomain) {
    Write-Host "[ OK ] $env:COMPUTERNAME ya está unido al dominio: $($cs.Domain)"
    exit 0
}

function Test-PortOpen {
    param([string]$IP, [int]$Port = 389, [int]$TimeoutMs = 200)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $async = $client.BeginConnect($IP, $Port, $null, $null)
        if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            $client.EndConnect($async)
            return $true
        }
        return $false
    } catch { return $false } finally { $client.Close() }
}

# Autodetectar subred local si no se pasó por parámetro
if ($Subnets.Count -eq 0) {
    $localIps = Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" }
    $Subnets = @($localIps | ForEach-Object { ($_.IPAddress -split '\.')[0..2] -join '.' } | Sort-Object -Unique)
}

Write-Host ">>> [DISCOVERY] Barriendo subredes ($($Subnets -join ', ')) en busca de DC (LDAP/389)..."
$DcIP = $null
$Domain = $null

foreach ($prefix in $Subnets) {
    foreach ($i in 1..254) {
        $ip = "$prefix.$i"
        if (Test-PortOpen -IP $ip -Port 389 -TimeoutMs 150) {
            try {
                $rootDse = [ADSI]"LDAP://$ip/RootDSE"
                $nc = $rootDse.defaultNamingContext.ToString()
                if ($nc) {
                    $DcIP = $ip
                    $Domain = ($nc -replace 'DC=', '') -replace ',', '.'
                    break
                }
            } catch {}
        }
    }
    if ($Domain) { break }
}

if (-not $Domain) {
    Write-Warning "No se encontró ningún Domain Controller con LDAP/389 accesible."
    exit 1
}

Write-Host ""
Write-Host ">>> Dominio descubierto:"
Write-Host "    Domain : $Domain"
Write-Host "    DC IP  : $DcIP"
Write-Host ""

$confirm = Read-Host "¿Continuar y unir $env:COMPUTERNAME a $Domain? [s/N]"
if ($confirm -notmatch '^[sSyY]$') {
    Write-Host "[INFO] Operación cancelada por el usuario."
    exit 0
}

$nic = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -ne $null } | Select-Object -First 1
if ($nic) {
    Write-Host "[INFO] Configurando DNS ($DcIP) en $($nic.InterfaceAlias)..."
    Set-DnsClientServerAddress -InterfaceIndex $nic.InterfaceIndex -ServerAddresses $DcIP
}

if ($UseDpapiCache -and (Test-Path $CredPath)) {
    $Cred = Import-Clixml -Path $CredPath
    Write-Host "[ OK ] Credencial cargada desde cache DPAPI ($CredPath)"
} else {
    $Cred = Get-Credential -UserName "Administrator@$Domain" -Message "Credencial para unir $env:COMPUTERNAME a $Domain"
}

$params = @{
    DomainName = $Domain
    Credential = $Cred
    Force      = $true
}
if ($Restart) { $params["Restart"] = $true }
Add-Computer @params
Write-Host "[ OK ] $env:COMPUTERNAME unido a $Domain."
