<#
.SYNOPSIS
    Unión idempotente de un host Windows al dominio Active Directory.
.EXAMPLE
    .\join-ad-windows.ps1 -Domain "corp.marcelolab.local" -DcIP "10.10.10.10" -UseDpapiCache
#>
param(
    [string]$Domain = "corp.marcelolab.local",
    [string]$DcIP = "10.10.10.10",
    [string]$CredPath = "$env:USERPROFILE\.linux-lab-cred.xml",
    [switch]$UseDpapiCache,
    [switch]$Restart
)

$ErrorActionPreference = "Stop"
$cs = Get-CimInstance -ClassName Win32_ComputerSystem

if ($cs.PartOfDomain -and $cs.Domain -ieq $Domain) {
    Write-Host "[ OK ] $env:COMPUTERNAME ya está unido a $Domain."
    exit 0
}

# Configurar DNS hacia el DC en la interfaz con gateway por defecto
$nic = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -ne $null } | Select-Object -First 1
if ($nic) {
    Write-Host "[INFO] Configurando DNS ($DcIP) en $($nic.InterfaceAlias)..."
    Set-DnsClientServerAddress -InterfaceIndex $nic.InterfaceIndex -ServerAddresses $DcIP
}

$Cred = $null
if ($UseDpapiCache -and (Test-Path $CredPath)) {
    $Cred = Import-Clixml -Path $CredPath
    Write-Host "[ OK ] Credencial cargada desde cache DPAPI ($CredPath)"
} else {
    $Cred = Get-Credential -UserName "Administrator@$Domain" -Message "Credencial con permisos para unir $env:COMPUTERNAME a $Domain"
}

Write-Host "[INFO] Uniendo $env:COMPUTERNAME a $Domain..."
$params = @{
    DomainName = $Domain
    Credential = $Cred
    Force      = $true
}
if ($Restart) { $params["Restart"] = $true }
Add-Computer @params
Write-Host "[ OK ] $env:COMPUTERNAME unido a $Domain. (Reiniciá el equipo si no usaste -Restart)."
