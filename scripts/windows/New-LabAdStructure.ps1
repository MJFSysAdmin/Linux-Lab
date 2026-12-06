<#
.SYNOPSIS
  Creates the lab OU tree, department security groups and test users
  in the current domain (corp.marcelolab.local).

.DESCRIPTION
  Idempotent: objects that already exist are skipped, so it is safe to re-run.
  No password is stored in this file: it is asked for at run time.
  OUs are created protected from accidental deletion.
  Test users are plain accounts (no admin rights).

.PARAMETER DryRun
  Print what would be created, create nothing, ask for no password.

.EXAMPLE
  .\New-LabAdStructure.ps1 -DryRun
  .\New-LabAdStructure.ps1

.NOTES
  Run on a domain controller as a Domain Admin (PowerShell 5.1, ActiveDirectory module).
#>
[CmdletBinding()]
param(
    [string[]]$Departments = @('HR', 'Finance', 'IT', 'Operations'),
    [ValidateRange(0, 20)][int]$UsersPerDepartment = 2,
    [string]$TopOU = 'Corp',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

function ConvertTo-PlainText([securestring]$Secure) {
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
    try { [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

function Ensure-OU {
    param([string]$Name, [string]$ParentDN)
    $dn = "OU=$Name,$ParentDN"
    if (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'" -ErrorAction SilentlyContinue) {
        Write-Host "  = OU exists    : $dn"
    }
    elseif ($DryRun) {
        Write-Host "  + [dry-run] OU : $dn"
    }
    else {
        New-ADOrganizationalUnit -Name $Name -Path $ParentDN -ProtectedFromAccidentalDeletion $true
        Write-Host "  + OU created   : $dn"
    }
    return $dn
}

function Ensure-Group {
    param([string]$Name, [string]$PathDN, [string]$Description)
    if (Get-ADGroup -Filter "SamAccountName -eq '$Name'" -ErrorAction SilentlyContinue) {
        Write-Host "  = Group exists : $Name"
    }
    elseif ($DryRun) {
        Write-Host "  + [dry-run] group: $Name"
    }
    else {
        New-ADGroup -Name $Name -SamAccountName $Name -GroupScope Global -GroupCategory Security `
                    -Path $PathDN -Description $Description
        Write-Host "  + Group created: $Name"
    }
}

function Ensure-User {
    param([string]$Sam, [string]$Given, [string]$Surname, [string]$PathDN, [string]$Department, [string]$Group)
    if (Get-ADUser -Filter "SamAccountName -eq '$Sam'" -ErrorAction SilentlyContinue) {
        Write-Host "  = User exists  : $Sam"
    }
    elseif ($DryRun) {
        Write-Host "  + [dry-run] user: $Sam -> $Group"
        return
    }
    else {
        try {
            New-ADUser -Name "$Given $Surname" -GivenName $Given -Surname $Surname `
                       -SamAccountName $Sam -UserPrincipalName "$Sam@$($script:Dns)" `
                       -Path $PathDN -Department $Department `
                       -AccountPassword $script:Pw -Enabled $true -ChangePasswordAtLogon $false
        }
        catch {
            # When the password is rejected, New-ADUser can leave the account behind (disabled).
            # It did not exist before this call, so it is safe to remove: otherwise a re-run would skip it.
            if (Get-ADUser -Filter "SamAccountName -eq '$Sam'" -ErrorAction SilentlyContinue) {
                Remove-ADUser -Identity $Sam -Confirm:$false
            }
            throw "Could not create $Sam (does the password satisfy the domain policy?): $($_.Exception.Message)"
        }
        Write-Host "  + User created : $Sam"
    }
    $members = @(Get-ADGroupMember -Identity $Group | Select-Object -ExpandProperty SamAccountName)
    if ($members -notcontains $Sam) {
        Add-ADGroupMember -Identity $Group -Members $Sam
        Write-Host "      added to $Group"
    }
}

# ---------------- main ----------------
$domain = Get-ADDomain
$root   = $domain.DistinguishedName
$script:Dns = $domain.DNSRoot
Write-Host "Domain: $($script:Dns)  [$root]"
if ($DryRun) { Write-Host "DRY RUN: nothing will be created." }

$script:Pw = $null
if (-not $DryRun -and $UsersPerDepartment -gt 0) {
    $p1 = Read-Host -AsSecureString "Password for the test users (must satisfy the domain policy)"
    $p2 = Read-Host -AsSecureString "Repeat the password"
    if ((ConvertTo-PlainText $p1) -ne (ConvertTo-PlainText $p2)) { throw "The passwords do not match." }
    $script:Pw = $p1
}

Write-Host "`n== Organizational units =="
$corp     = Ensure-OU $TopOU $root
$usersOU  = Ensure-OU 'Users' $corp
$deptOU   = @{}
foreach ($d in $Departments) { $deptOU[$d] = Ensure-OU $d $usersOU }
$groupsOU = Ensure-OU 'Groups' $corp
$null     = Ensure-OU 'Workstations' $corp
$null     = Ensure-OU 'Servers' $corp
$null     = Ensure-OU 'ServiceAccounts' $corp

Write-Host "`n== Security groups =="
foreach ($d in $Departments) { Ensure-Group "GG-$d" $groupsOU "Members of the $d department" }

Write-Host "`n== Test users =="
foreach ($d in $Departments) {
    for ($i = 1; $i -le $UsersPerDepartment; $i++) {
        $sam = ('{0}.user{1}' -f $d.ToLower(), $i)
        Ensure-User -Sam $sam -Given $d -Surname "User$i" -PathDN $deptOU[$d] -Department $d -Group "GG-$d"
    }
}

if (-not $DryRun) {
    Write-Host "`n== Result =="
    Get-ADOrganizationalUnit -Filter * -SearchBase $corp | Sort-Object DistinguishedName |
        Select-Object Name, DistinguishedName | Format-Table -AutoSize
    Get-ADUser -Filter * -SearchBase $corp | Select-Object SamAccountName, Enabled, DistinguishedName |
        Format-Table -AutoSize
}
Write-Host "`nDone."
