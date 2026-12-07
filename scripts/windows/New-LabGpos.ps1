<#
.SYNOPSIS
  Creates the first lab GPOs and links them to the OUs made by New-LabAdStructure.ps1.

.DESCRIPTION
  Idempotent: existing GPOs and links are skipped; registry values are simply re-applied.

    GPO-Workstations-Baseline        computer policy, linked to OU=Workstations
        - machine inactivity limit (screen lock), default 900 s
    GPO-Corp-LogonBanner             computer policy, linked to OU=Corp (inherited by Workstations and Servers)
        - legal notice shown before sign-in
    GPO-Users-RestrictControlPanel   user policy, linked to the HR and Finance OUs
        - "Prohibit access to Control Panel and PC settings"

  All settings are registry values written with Set-GPRegistryValue. They show up in GPMC
  under "Extra Registry Settings", not as named policies.

.PARAMETER BackupPath
  Optional folder: each GPO is exported there with Backup-GPO (useful to version them in git).

.PARAMETER DryRun
  Print what would be done, change nothing.

.EXAMPLE
  .\New-LabGpos.ps1 -DryRun
  .\New-LabGpos.ps1 -BackupPath C:\Lab\GPO-Backups

.NOTES
  Run on a domain controller as a Domain Admin. Requires the OUs from New-LabAdStructure.ps1.
#>
[CmdletBinding()]
param(
    [string]$TopOU = 'Corp',
    [string[]]$RestrictedDepartments = @('HR', 'Finance'),
    [ValidateRange(60, 86400)][int]$InactivitySeconds = 900,
    [string]$BackupPath,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
Import-Module GroupPolicy

function Test-OU([string]$DN) {
    [bool](Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$DN'" -ErrorAction SilentlyContinue)
}

function Ensure-Gpo([string]$Name, [string]$Comment) {
    if (Get-GPO -Name $Name -ErrorAction SilentlyContinue) {
        Write-Host "  = GPO exists   : $Name"
    }
    elseif ($DryRun) {
        Write-Host "  + [dry-run] GPO: $Name"
    }
    else {
        $null = New-GPO -Name $Name -Comment $Comment
        Write-Host "  + GPO created  : $Name"
    }
}

function Set-GpoValue([string]$Name, [string]$Key, [string]$ValueName, [string]$Type, $Value) {
    if ($DryRun) {
        Write-Host "      [dry-run] set $Key\$ValueName = $Value"
        return
    }
    $null = Set-GPRegistryValue -Name $Name -Key $Key -ValueName $ValueName -Type $Type -Value $Value
    Write-Host "      set $ValueName = $Value"
}

function Ensure-Link([string]$Name, [string]$TargetDN) {
    if ($DryRun) {
        Write-Host "  + [dry-run] link: $Name -> $TargetDN"
        return
    }
    $existing = (Get-GPInheritance -Target $TargetDN).GpoLinks | Where-Object { $_.DisplayName -eq $Name }
    if ($existing) {
        Write-Host "  = Link exists  : $Name -> $TargetDN"
    }
    else {
        $null = New-GPLink -Name $Name -Target $TargetDN -LinkEnabled Yes
        Write-Host "  + Link created : $Name -> $TargetDN"
    }
}

# ---------------- main ----------------
$domain = Get-ADDomain
$root   = $domain.DistinguishedName
$corp   = "OU=$TopOU,$root"
$wks    = "OU=Workstations,$corp"
Write-Host "Domain: $($domain.DNSRoot)"
if ($DryRun) { Write-Host "DRY RUN: nothing will be changed." }

$needed = @($corp, $wks) + @($RestrictedDepartments | ForEach-Object { "OU=$_,OU=Users,$corp" })
foreach ($dn in $needed) {
    if (-not (Test-OU $dn)) { throw "Missing OU: $dn. Run New-LabAdStructure.ps1 first." }
}

Write-Host "`n== GPO-Workstations-Baseline =="
$g1 = 'GPO-Workstations-Baseline'
Ensure-Gpo $g1 'Lab baseline for workstations: screen lock after inactivity'
Set-GpoValue $g1 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'InactivityTimeoutSecs' 'DWord' $InactivitySeconds
Ensure-Link $g1 $wks

Write-Host "`n== GPO-Corp-LogonBanner =="
$g2 = 'GPO-Corp-LogonBanner'
Ensure-Gpo $g2 'Legal notice shown before sign-in on every computer under Corp'
Set-GpoValue $g2 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'legalnoticecaption' 'String' 'Authorized use only'
Set-GpoValue $g2 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'legalnoticetext' 'String' "This computer belongs to the $($domain.DNSRoot) lab. Activity may be monitored."
Ensure-Link $g2 $corp

Write-Host "`n== GPO-Users-RestrictControlPanel =="
$g3 = 'GPO-Users-RestrictControlPanel'
Ensure-Gpo $g3 'User policy: prohibit access to Control Panel and PC settings'
Set-GpoValue $g3 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoControlPanel' 'DWord' 1
foreach ($d in $RestrictedDepartments) { Ensure-Link $g3 "OU=$d,OU=Users,$corp" }

if ($BackupPath -and -not $DryRun) {
    Write-Host "`n== Backup =="
    $null = New-Item -ItemType Directory -Path $BackupPath -Force
    foreach ($n in @($g1, $g2, $g3)) {
        $null = Backup-GPO -Name $n -Path $BackupPath
        Write-Host "  backed up: $n -> $BackupPath"
    }
}

if (-not $DryRun) {
    Write-Host "`n== Result =="
    Get-GPO -All | Sort-Object DisplayName | Select-Object DisplayName, GpoStatus, ModificationTime | Format-Table -AutoSize
}
Write-Host "`nDone."
