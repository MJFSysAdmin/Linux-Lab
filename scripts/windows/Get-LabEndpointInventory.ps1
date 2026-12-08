<#
.SYNOPSIS
    Audits domain workstations in OU=Workstations, DNS A records, and active DHCP leases.
.DESCRIPTION
    Read-only inventory script for Stage 03 (Endpoint Management & Automation) in corp.marcelolab.local.
.PARAMETER ExportCsv
    Optional path to export the workstation inventory as a CSV report.
#>
[CmdletBinding()]
param (
    [string]$ExportCsv
)

$ErrorActionPreference = "Stop"

$TargetOU = "OU=Workstations,OU=Corp,DC=corp,DC=marcelolab,DC=local"
$ZoneName = "corp.marcelolab.local"
$ScopeId  = "10.10.10.0"

$computers = Get-ADComputer -SearchBase $TargetOU -Filter * -Properties OperatingSystem, LastLogonDate, IPv4Address, Enabled |
    Sort-Object Name

$report = foreach ($c in $computers) {
    $dnsRecord = Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $c.Name -RRType A -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty RecordData

    [PSCustomObject]@{
        ComputerName = $c.Name
        Enabled      = $c.Enabled
        OS           = $c.OperatingSystem
        LastLogon    = $c.LastLogonDate
        AD_IP        = $c.IPv4Address
        DNS_A_IP     = if ($dnsRecord) { $dnsRecord.IPv4Address.IPAddressToString } else { "MISSING" }
        DnsMatch     = if ($dnsRecord -and $c.IPv4Address) { ($dnsRecord.IPv4Address.IPAddressToString -eq $c.IPv4Address) } else { $false }
    }
}

Write-Host "=== WORKSTATION INVENTORY ($TargetOU) ===" -ForegroundColor Cyan
$report | Format-Table -AutoSize

if (Get-Command Get-DhcpServerv4Lease -ErrorAction SilentlyContinue) {
    Write-Host "=== ACTIVE DHCP LEASES ($ScopeId) ===" -ForegroundColor Cyan
    Get-DhcpServerv4Lease -ScopeId $ScopeId -ErrorAction SilentlyContinue |
        Select-Object IPAddress, HostName, ClientId, AddressState, LeaseExpiryTime |
        Format-Table -AutoSize
}

if ($ExportCsv) {
    $report | Export-Csv -Path $ExportCsv -NoTypeInformation -Encoding UTF8
    Write-Host "Exported inventory to: $ExportCsv" -ForegroundColor Green
}
