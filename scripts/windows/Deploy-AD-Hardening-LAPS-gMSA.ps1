<#
.SYNOPSIS
    Automated Active Directory Hardening, Windows LAPS, gMSA, and CIS Level 1 Baseline Deployment.

.DESCRIPTION
    This interactive script automates the deployment of enterprise identity security and endpoint
    hardening across an Active Directory domain (corp.marcelolab.local):
      1. Extends the AD Schema for native Windows LAPS and generates a KDS Root Key for gMSAs.
      2. Delegates LAPS self-update, password read/reset, and auditing permissions on target OUs.
      3. Creates and links the 'SEC - Windows LAPS Policy' GPO (encrypted AD storage, 16-char, 30-day rotation).
      4. Provisions a Group Managed Service Account (gMSA) to eliminate static service passwords.
      5. Deploys the 'SEC - CIS Baseline Hardening' GPO (SMBv1 disabled, NTLMv2 enforced, LSA PPL,
         SMB/LDAP signing, LLMNR disabled, UAC hardening, RDP NLA/encryption, PowerShell logging,
         and Windows Defender Firewall across all profiles).
      6. Configures Default Domain Password & Account Lockout policies aligned with CIS Benchmarks.

.NOTES
    Author:         Marcelo Javier Ferrari (MJFSysAdmin)
    Repository:     https://github.com/MJFSysAdmin/Linux-Lab
    Target OS:      Windows Server 2022 / 2025 Domain Controller
    Prerequisites:  Run as Domain Administrator with ActiveDirectory, GroupPolicy, and LAPS modules.
#>

#Requires -RunAsAdministrator
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Write-StepBanner {
    param(
        [string]$StepNumber,
        [string]$Title,
        [string]$Explanation
    )
    Write-Host "`n==========================================================================" -ForegroundColor Cyan
    Write-Host " [STEP $StepNumber] $Title" -ForegroundColor Yellow
    Write-Host "--------------------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host " $Explanation" -ForegroundColor Gray
    Write-Host "==========================================================================" -ForegroundColor Cyan
}

function Confirm-Execution {
    param([string]$PromptMessage = "Proceed with this step? (Y/N)")
    $choice = Read-Host "`n$PromptMessage [Default: Y]"
    if ([string]::IsNullOrWhiteSpace($choice)) { $choice = "Y" }
    return ($choice.Trim().ToUpper() -eq "Y")
}

Clear-Host
Write-Host "##########################################################################" -ForegroundColor Green
Write-Host "#   ENTERPRISE AD HARDENING, WINDOWS LAPS, gMSA & CIS BASELINE SCRIPT    #" -ForegroundColor Green
Write-Host "#   Lab Environment: corp.marcelolab.local (MJFSysAdmin/Linux-Lab)       #" -ForegroundColor Green
Write-Host "##########################################################################" -ForegroundColor Green

# ==============================================================================
# STEP 0: Pre-flight Module Validation & Interactive Parameter Prompts
# ==============================================================================
Write-StepBanner -StepNumber "0" `
    -Title "Pre-Flight Checks & Environment Configuration" `
    -Explanation "Validates required PowerShell modules (ActiveDirectory, GroupPolicy, LAPS) and collects target domain parameters."

foreach ($Module in @("ActiveDirectory", "GroupPolicy", "LAPS")) {
    if (-not (Get-Module -ListAvailable -Name $Module)) {
        throw "Required module '$Module' is not installed. Please install RSAT / LAPS tools before running this script."
    }
    Import-Module $Module -ErrorAction Stop
    Write-Host "[OK] Module '$Module' loaded." -ForegroundColor Green
}

$DomainObj = Get-ADDomain
$DefaultDomain = $DomainObj.DNSRoot
$DefaultDomainDN = $DomainObj.DistinguishedName

$DomainName = Read-Host "`nEnter Target AD Domain FQDN [Default: $DefaultDomain]"
if ([string]::IsNullOrWhiteSpace($DomainName)) { $DomainName = $DefaultDomain }

$DefaultWorkstationsOU = "OU=Workstations,OU=Corp,$DefaultDomainDN"
$WorkstationsOU = Read-Host "Enter Workstations OU DistinguishedName [Default: $DefaultWorkstationsOU]"
if ([string]::IsNullOrWhiteSpace($WorkstationsOU)) { $WorkstationsOU = $DefaultWorkstationsOU }

$DefaultServersOU = "OU=Servers,OU=Corp,$DefaultDomainDN"
$ServersOU = Read-Host "Enter Servers OU DistinguishedName [Default: $DefaultServersOU]"
if ([string]::IsNullOrWhiteSpace($ServersOU)) { $ServersOU = $DefaultServersOU }

$DefaultServiceOU = "OU=ServiceAccounts,OU=Corp,$DefaultDomainDN"
$ServiceAccountsOU = Read-Host "Enter Service Accounts OU DistinguishedName [Default: $DefaultServiceOU]"
if ([string]::IsNullOrWhiteSpace($ServiceAccountsOU)) { $ServiceAccountsOU = $DefaultServiceOU }

$GmsaName = Read-Host "Enter gMSA Account Name [Default: gmsa_svc_ops]"
if ([string]::IsNullOrWhiteSpace($GmsaName)) { $GmsaName = "gmsa_svc_ops" }

$TargetOUs = @($WorkstationsOU, $ServersOU)

# ==============================================================================
# STEP 1: Extend AD Schema for Windows LAPS & Create KDS Root Key
# ==============================================================================
Write-StepBanner -StepNumber "1" `
    -Title "AD Schema Extension (Windows LAPS) & KDS Root Key Creation" `
    -Explanation "Adds msLAPS-* attributes to Active Directory to store encrypted local admin passwords and creates an immediately effective KDS Root Key required for gMSA password generation."

if (Confirm-Execution "Execute AD Schema update and KDS Root Key check?") {
    Update-LapsADSchema -Confirm:$false
    Write-Host "[OK] Active Directory schema verified/updated for native Windows LAPS." -ForegroundColor Green

    $ExistingKds = Get-KdsRootKey -ErrorAction SilentlyContinue
    if (-not $ExistingKds) {
        Add-KdsRootKey -EffectiveTime (Get-Date).AddHours(-10) | Out-Null
        Write-Host "[OK] New KDS Root Key created (backdated 10 hours for immediate replication)." -ForegroundColor Green
    } else {
        Write-Host "[INFO] KDS Root Key already exists. Skipping creation." -ForegroundColor Cyan
    }
}

# ==============================================================================
# STEP 2: Delegate Windows LAPS Permissions & Auditing on Target OUs
# ==============================================================================
Write-StepBanner -StepNumber "2" `
    -Title "Delegate Windows LAPS Permissions & Auditing" `
    -Explanation "Grants computer objects permission to update their own LAPS passwords and restricts password read/reset/audit rights on target OUs to Domain Admins."

if (Confirm-Execution "Delegate LAPS permissions on Workstations and Servers OUs?") {
    foreach ($OU in $TargetOUs) {
        Set-LapsADComputerSelfPermission -Identity $OU | Out-Null
        Set-LapsADReadPasswordPermission -Identity $OU -AllowedPrincipals @("Domain Admins") | Out-Null
        Set-LapsADResetPasswordPermission -Identity $OU -AllowedPrincipals @("Domain Admins") | Out-Null
        Set-LapsADAuditing -Identity $OU -AuditedPrincipals @("Domain Admins") | Out-Null
        Write-Host "[OK] LAPS permissions & auditing delegated on: $OU" -ForegroundColor Green
    }
}

# ==============================================================================
# STEP 3: Create and Link 'SEC - Windows LAPS Policy' GPO
# ==============================================================================
Write-StepBanner -StepNumber "3" `
    -Title "Configure & Link Windows LAPS Group Policy Object" `
    -Explanation "Enforces encrypted Active Directory backup (BackupDirectory=2), 16-character complex passwords, and automatic 30-day rotation."

if (Confirm-Execution "Create/update and link 'SEC - Windows LAPS Policy'?") {
    $LapsGpoName = "SEC - Windows LAPS Policy"
    $LapsGpo = Get-GPO -Name $LapsGpoName -ErrorAction SilentlyContinue
    if (-not $LapsGpo) {
        $LapsGpo = New-GPO -Name $LapsGpoName
    }

    $LapsRegKey = "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\LAPS"
    Set-GPRegistryValue -Name $LapsGpoName -Key $LapsRegKey -ValueName "BackupDirectory" -Type DWord -Value 2 | Out-Null
    Set-GPRegistryValue -Name $LapsGpoName -Key $LapsRegKey -ValueName "PasswordComplexity" -Type DWord -Value 4 | Out-Null
    Set-GPRegistryValue -Name $LapsGpoName -Key $LapsRegKey -ValueName "PasswordLength" -Type DWord -Value 16 | Out-Null
    Set-GPRegistryValue -Name $LapsGpoName -Key $LapsRegKey -ValueName "PasswordAgeDays" -Type DWord -Value 30 | Out-Null
    Set-GPRegistryValue -Name $LapsGpoName -Key $LapsRegKey -ValueName "ADPasswordEncryptionEnabled" -Type DWord -Value 1 | Out-Null

    foreach ($OU in $TargetOUs) {
        $Linked = (Get-GPInheritance -Target $OU).GpoLinks | Where-Object { $_.DisplayName -eq $LapsGpoName }
        if (-not $Linked) {
            New-GPLink -Name $LapsGpoName -Target $OU | Out-Null
        }
        Write-Host "[OK] Linked '$LapsGpoName' to: $OU" -ForegroundColor Green
    }
}

# ==============================================================================
# STEP 4: Provision Group Managed Service Account (gMSA)
# ==============================================================================
Write-StepBanner -StepNumber "4" `
    -Title "Provision Group Managed Service Account (gMSA)" `
    -Explanation "Creates '$GmsaName' with 240-bit automatically rotated passwords managed by Active Directory, eliminating static service credentials."

if (Confirm-Execution "Provision gMSA '$GmsaName' in '$ServiceAccountsOU'?") {
    $ExistingGmsa = Get-ADServiceAccount -Filter "Name -eq '$GmsaName'" -ErrorAction SilentlyContinue
    if (-not $ExistingGmsa) {
        New-ADServiceAccount -Name $GmsaName `
            -DNSHostName "$GmsaName.$DomainName" `
            -Path $ServiceAccountsOU `
            -PrincipalsAllowedToRetrieveManagedPassword @("Domain Computers", "Domain Admins") `
            -Description "gMSA for automated tasks and services without static credentials"
        Write-Host "[OK] gMSA '$GmsaName' created successfully." -ForegroundColor Green
    } else {
        Write-Host "[INFO] gMSA '$GmsaName' already exists. Skipping creation." -ForegroundColor Cyan
    }
}

# ==============================================================================
# STEP 5: Deploy CIS Benchmark Level 1 Hardening GPO & Domain Password Policy
# ==============================================================================
Write-StepBanner -StepNumber "5" `
    -Title "Deploy CIS Benchmark Level 1 Hardening GPO & Account Lockout Policy" `
    -Explanation "Applies CIS-aligned registry controls (SMBv1 off, NTLMv2 only, LSA PPL, SMB/LDAP signing, LLMNR off, UAC hardening, RDP NLA/encryption, PowerShell logging, Firewall profiles) and enforces domain password/lockout rules."

if (Confirm-Execution "Deploy 'SEC - CIS Baseline Hardening' GPO and Domain Lockout Policy?") {
    $CisGpo = "SEC - CIS Baseline Hardening"
    $ExistingCis = Get-GPO -Name $CisGpo -ErrorAction SilentlyContinue
    if (-not $ExistingCis) {
        New-GPO -Name $CisGpo | Out-Null
    }

    # 5.1 Protocol & Authentication Hardening (SMBv1, NTLMv2, LSA PPL, SMB/LDAP Signing, LLMNR)
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters" -ValueName "SMB1" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SYSTEM\CurrentControlSet\Services\mrxsmb10" -ValueName "Start" -Type DWord -Value 4 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" -ValueName "LmCompatibilityLevel" -Type DWord -Value 5 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" -ValueName "RunAsPPL" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters" -ValueName "RequireSecuritySignature" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SYSTEM\CurrentControlSet\Services\LDAP" -ValueName "LDAPClientIntegrity" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" -ValueName "EnableMulticast" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" -ValueName "NoDriveTypeAutoRun" -Type DWord -Value 255 | Out-Null

    # 5.2 UAC & Interactive Logon Hardening (CIS 2.3.17.x)
    $UacKey = "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "ConsentPromptBehaviorAdmin" -Type DWord -Value 2 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "ConsentPromptBehaviorUser" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "EnableInstallerDetection" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "EnableLUA" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "EnableSecureUIAPaths" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "EnableUIADesktopToggle" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "EnableVirtualization" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "PromptOnSecureDesktop" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "FilterAdministratorToken" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "DontDisplayLastUserName" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $UacKey -ValueName "InactivityTimeoutSecs" -Type DWord -Value 900 | Out-Null

    # 5.3 Anonymous Restriction & NTLM Session Security (CIS 2.3.10.x / 2.3.11.x)
    $LsaKey = "HKLM\SYSTEM\CurrentControlSet\Control\Lsa"
    Set-GPRegistryValue -Name $CisGpo -Key $LsaKey -ValueName "RestrictAnonymous" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $LsaKey -ValueName "RestrictAnonymousSAM" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $LsaKey -ValueName "EveryoneIncludesAnonymous" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $LsaKey -ValueName "NoLMHash" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $LsaKey -ValueName "LimitBlankPasswordUse" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $LsaKey -ValueName "DisableDomainCreds" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $LsaKey -ValueName "SCENoApplyLegacyAuditPolicy" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "$LsaKey\MSV1_0" -ValueName "NTLMMinClientSec" -Type DWord -Value 537395200 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "$LsaKey\MSV1_0" -ValueName "NTLMMinServerSec" -Type DWord -Value 537395200 | Out-Null

    # 5.4 Remote Desktop Services & Remote Assistance Hardening (CIS 18.9.x)
    $RdpKey = "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services"
    Set-GPRegistryValue -Name $CisGpo -Key $RdpKey -ValueName "fPromptForPassword" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $RdpKey -ValueName "MinEncryptionLevel" -Type DWord -Value 3 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $RdpKey -ValueName "UserAuthentication" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $RdpKey -ValueName "SecurityLayer" -Type DWord -Value 2 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $RdpKey -ValueName "fAllowUnsolicited" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $RdpKey -ValueName "fAllowToGetHelp" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key $RdpKey -ValueName "fDisableCdm" -Type DWord -Value 1 | Out-Null

    # 5.5 SmartScreen, Windows Installer, PowerShell Auditing & Lock Screen (CIS 18.x)
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" -ValueName "EnableSmartScreen" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\System" -ValueName "ShellSmartScreenLevel" -Type String -Value "Block" | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\Installer" -ValueName "AlwaysInstallElevated" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\Installer" -ValueName "EnableUserControl" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging" -ValueName "EnableScriptBlockLogging" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging" -ValueName "EnableModuleLogging" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -ValueName "AllowTelemetry" -Type DWord -Value 0 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" -ValueName "NoLockScreenCamera" -Type DWord -Value 1 | Out-Null
    Set-GPRegistryValue -Name $CisGpo -Key "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" -ValueName "NoLockScreenSlideshow" -Type DWord -Value 1 | Out-Null

    # 5.6 Windows Defender Firewall Profiles & Packet Logging (CIS 9.x)
    foreach ($Profile in @("DomainProfile", "PrivateProfile", "StandardProfile")) {
        $FwKey = "HKLM\SOFTWARE\Policies\Microsoft\WindowsFirewall\$Profile"
        Set-GPRegistryValue -Name $CisGpo -Key $FwKey -ValueName "EnableFirewall" -Type DWord -Value 1 | Out-Null
        Set-GPRegistryValue -Name $CisGpo -Key $FwKey -ValueName "DisableNotifications" -Type DWord -Value 1 | Out-Null
        Set-GPRegistryValue -Name $CisGpo -Key $FwKey -ValueName "DefaultInboundAction" -Type DWord -Value 1 | Out-Null
        Set-GPRegistryValue -Name $CisGpo -Key $FwKey -ValueName "DefaultOutboundAction" -Type DWord -Value 0 | Out-Null
        Set-GPRegistryValue -Name $CisGpo -Key "$FwKey\Logging" -ValueName "LogFileSize" -Type DWord -Value 16384 | Out-Null
        Set-GPRegistryValue -Name $CisGpo -Key "$FwKey\Logging" -ValueName "LogDroppedPackets" -Type DWord -Value 1 | Out-Null
        Set-GPRegistryValue -Name $CisGpo -Key "$FwKey\Logging" -ValueName "LogSuccessfulConnections" -Type DWord -Value 1 | Out-Null
    }

    foreach ($OU in $TargetOUs) {
        $LinkedCis = (Get-GPInheritance -Target $OU).GpoLinks | Where-Object { $_.DisplayName -eq $CisGpo }
        if (-not $LinkedCis) {
            New-GPLink -Name $CisGpo -Target $OU | Out-Null
        }
        Write-Host "[OK] Linked '$CisGpo' to: $OU" -ForegroundColor Green
    }

    # 5.7 Default Domain Password & Account Lockout Policy (CIS 1.1.x / 1.2.x)
    Set-ADDefaultDomainPasswordPolicy -Identity $DomainName `
        -LockoutThreshold 5 `
        -LockoutDuration (New-TimeSpan -Minutes 15) `
        -LockoutObservationWindow (New-TimeSpan -Minutes 15) `
        -MinPasswordLength 14 `
        -PasswordHistoryCount 24
    Write-Host "[OK] Default Domain Password & Account Lockout Policies updated." -ForegroundColor Green
}

Write-Host "`n==========================================================================" -ForegroundColor Green
Write-Host " [COMPLETED] AD Hardening, Windows LAPS, gMSA & CIS Baseline Applied!" -ForegroundColor Green
Write-Host " Next on Target Endpoints: Run 'gpupdate /force', 'Invoke-LapsPolicyProcessing'," -ForegroundColor White
Write-Host " 'Install-ADServiceAccount -Identity $GmsaName', and restart WazuhSvc for SCA." -ForegroundColor White
Write-Host "==========================================================================" -ForegroundColor Green
