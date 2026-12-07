<#
.SYNOPSIS
  Installs the DHCP role on the domain controller, authorizes it in Active Directory
  and creates the lab scope for the isolated network (10.10.10.0/24).

.DESCRIPTION
  Idempotent: each step checks the current state first.
  Safe for the home LAN: this DHCP server lives on the isolated bridge vmbr1, which has
  no physical port, so its broadcasts never reach the home router's network.

    scope     10.10.10.100 - 10.10.10.200  (servers keep static IPs below .100)
    options   router 10.10.10.1 (Proxmox, NAT)  |  DNS 10.10.10.10 (DC01)  |  domain corp.marcelolab.local

.PARAMETER DryRun
  Print what would be done, change nothing.

.EXAMPLE
  .\New-LabDhcp.ps1 -DryRun
  .\New-LabDhcp.ps1

.NOTES
  Run on DC01 as a Domain Admin (Enterprise Admin is needed to authorize a DHCP server in AD).
#>
[CmdletBinding()]
param(
    [string]$ScopeId    = '10.10.10.0',
    [string]$StartRange = '10.10.10.100',
    [string]$EndRange   = '10.10.10.200',
    [string]$SubnetMask = '255.255.255.0',
    [string]$Router     = '10.10.10.1',
    [string]$ServerIp   = '10.10.10.10',
    [ValidateRange(1, 365)][int]$LeaseDays = 8,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # progress bars repaint over the console text
Import-Module ActiveDirectory

$dnsRoot = (Get-ADDomain).DNSRoot
$dnsName = "$($env:COMPUTERNAME).$dnsRoot"
Write-Host "Server: $dnsName  ($ServerIp)   Scope: $ScopeId  [$StartRange - $EndRange]"
if ($DryRun) { Write-Host "DRY RUN: nothing will be changed." }

# the server must really own the address it will hand out from
$ownIps = @(Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { $_.IPAddress })
if ($ownIps -notcontains $ServerIp) { throw "This computer has no IPv4 address $ServerIp (found: $($ownIps -join ', '))." }

Write-Host "`n== 1. DHCP role =="
$feature = Get-WindowsFeature -Name DHCP
if ($feature.Installed) {
    Write-Host "  = Role installed"
}
elseif ($DryRun) {
    Write-Host "  + [dry-run] would install the DHCP role"
}
else {
    $null = Install-WindowsFeature -Name DHCP -IncludeManagementTools
    Write-Host "  + Role installed"
}

$roleReady = (Get-WindowsFeature -Name DHCP).Installed
if (-not $roleReady) {
    Write-Host "`n== 2/3. Authorization and scope =="
    Write-Host "  + [dry-run] would authorize $dnsName ($ServerIp) in AD"
    Write-Host "  + [dry-run] would create scope $ScopeId [$StartRange - $EndRange], lease $LeaseDays days"
    Write-Host "  + [dry-run] would set router $Router, DNS $ServerIp, domain $dnsRoot"
    Write-Host "`nDone."
    return
}

Write-Host "`n== 2. Authorization in Active Directory =="
$authorized = @(Get-DhcpServerInDC | ForEach-Object { $_.IPAddress.IPAddressToString }) -contains $ServerIp
if ($authorized) {
    Write-Host "  = Already authorized"
}
elseif ($DryRun) {
    Write-Host "  + [dry-run] would authorize $dnsName ($ServerIp)"
}
else {
    Add-DhcpServerInDC -DnsName $dnsName -IPAddress $ServerIp
    Write-Host "  + Authorized"
}

Write-Host "`n== 3. Scope and options =="
$scope = Get-DhcpServerv4Scope -ScopeId $ScopeId -ErrorAction SilentlyContinue
if ($scope) {
    Write-Host "  = Scope exists : $ScopeId"
}
elseif ($DryRun) {
    Write-Host "  + [dry-run] would create scope $ScopeId"
}
else {
    Add-DhcpServerv4Scope -Name 'Lab-10.10.10' -StartRange $StartRange -EndRange $EndRange `
        -SubnetMask $SubnetMask -State Active -LeaseDuration ([TimeSpan]::FromDays($LeaseDays))
    Write-Host "  + Scope created: $ScopeId [$StartRange - $EndRange]"
}

if ($DryRun) {
    Write-Host "  + [dry-run] would set options: router $Router, DNS $ServerIp, domain $dnsRoot"
}
elseif (Get-DhcpServerv4Scope -ScopeId $ScopeId -ErrorAction SilentlyContinue) {
    Set-DhcpServerv4OptionValue -ScopeId $ScopeId -Router $Router -DnsServer $ServerIp -DnsDomain $dnsRoot
    Write-Host "  + Options set  : router $Router, DNS $ServerIp, domain $dnsRoot"
}

if (-not $DryRun) {
    Write-Host "`n== Result =="
    Get-DhcpServerInDC | Format-Table DnsName, IPAddress -AutoSize
    Get-DhcpServerv4Scope | Format-Table ScopeId, Name, State, StartRange, EndRange, LeaseDuration -AutoSize
    Get-DhcpServerv4OptionValue -ScopeId $ScopeId | Format-Table Name, Value -AutoSize
}
Write-Host "`nDone."
