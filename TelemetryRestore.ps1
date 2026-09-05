#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows Telemetry Restore v2.0
    Restores Windows telemetry settings, services, tasks, and files to defaults.

.DESCRIPTION
    Reverts all changes made by Windows Telemetry Killer:
    - Re-enables services and resets startup configurations
    - Re-enables scheduled tasks
    - Restores neutralized executable files from .bak backups
    - Removes IFEO debugger blocks
    - Removes outbound firewall blocking rules
    - Cleans up telemetry blocking rules from the hosts file
    - Reverts privacy and telemetry policy registry keys to Windows defaults
    - Ensures Windows Update operates smoothly without connection blocks

.PARAMETER NonInteractive
    Runs in silent mode without pausing for interactive confirmation.

.EXAMPLE
    .\TelemetryRestore.ps1
    Runs interactively with step-by-step restoration feedback.

.EXAMPLE
    .\TelemetryRestore.ps1 -NonInteractive
    Restores defaults silently without user interaction.
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$NonInteractive,
    [switch]$Force
)

# Set UTF-8 encoding for clean console output
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Check for Administrator privileges
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "[!] Bu betik Yonetici (Administrator) yetkileri gerektirir!" -ForegroundColor Red
    Write-Host "    This script requires Administrator privileges." -ForegroundColor Red
    Write-Host "[*] Yonetici olarak yeniden baslatiliyor (Relaunching elevated)..." -ForegroundColor Yellow
    try {
        $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
        if ($NonInteractive) { $argList += " -NonInteractive" }
        if ($Force) { $argList += " -Force" }
        Start-Process powershell.exe -ArgumentList $argList -Verb RunAs
        exit 0
    } catch {
        Write-Error "Yonetici haklari alinamadi. Lutfen PowerShell'i 'Yonetici olarak calistir' ile acin."
        exit 1
    }
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "        Windows Telemetry Restore v2.0" -ForegroundColor Cyan
Write-Host "       Restore Windows Settings to Defaults" -ForegroundColor DarkCyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host ""

# --- 1. RESTORE SERVICES ---
$servicesToRestore = @(
    @{ Name = "DPS"; Startup = "Automatic"; Start = 2 },
    @{ Name = "DiagTrack"; Startup = "Automatic"; Start = 2 },
    @{ Name = "dmwappushservice"; Startup = "Manual"; Start = 3 },
    @{ Name = "WdiServiceHost"; Startup = "Manual"; Start = 3 },
    @{ Name = "WdiSystemHost"; Startup = "Manual"; Start = 3 },
    @{ Name = "diagnosticshub.standardcollector.service"; Startup = "Manual"; Start = 3 }
)

Write-Host "[1/7] Hizmetler varsayilan baslangic turlerine geri donduruluyor..." -ForegroundColor Yellow
Write-Host "      (Restoring services to default startup types...)" -ForegroundColor Gray

$restoredServicesCount = 0
foreach ($svcItem in $servicesToRestore) {
    $serviceName = $svcItem.Name
    try {
        $svc = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
        if ($svc) {
            Write-Host "  - $serviceName ($($svcItem.Startup))..." -NoNewline
            Set-Service -Name $serviceName -StartupType $svcItem.Startup -ErrorAction SilentlyContinue
            
            $svcRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$serviceName"
            if (Test-Path $svcRegPath) {
                Set-ItemProperty -Path $svcRegPath -Name "Start" -Value $svcItem.Start -Type DWord -Force -ErrorAction SilentlyContinue
            }

            if ($svcItem.Startup -eq "Automatic" -and $svc.Status -ne "Running") {
                Start-Service -Name $serviceName -ErrorAction SilentlyContinue
            }
            Write-Host " [OK]" -ForegroundColor Green
            $restoredServicesCount++
        } else {
            Write-Host "  - $serviceName bulunamadi [ATLANDI]" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host " [HATA: $_]" -ForegroundColor Red
    }
}

Write-Host ""

# --- 2. RESTORE SCHEDULED TASKS ---
$telemetryTasks = @(
    "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser",
    "\Microsoft\Windows\Application Experience\ProgramDataUpdater",
    "\Microsoft\Windows\Application Experience\StartupAppTask",
    "\Microsoft\Windows\Application Experience\AitAgent",
    "\Microsoft\Windows\Application Experience\PcaPatchDbTask",
    "\Microsoft\Windows\Autochk\Proxy",
    "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
    "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip",
    "\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask",
    "\Microsoft\Windows\Customer Experience Improvement Program\BthSQM",
    "\Microsoft\Windows\Customer Experience Improvement Program\TelTask",
    "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
    "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticResolver",
    "\Microsoft\Windows\Maintenance\WinSAT",
    "\Microsoft\Windows\Maps\MapsUpdateTask",
    "\Microsoft\Windows\Maps\MapsToastTask",
    "\Microsoft\Windows\Mobile Broadband Accounts\MNO Metadata Parser",
    "\Microsoft\Windows\NetTrace\GatherNetworkInfo",
    "\Microsoft\Windows\PI\Sqm-Tasks",
    "\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem",
    "\Microsoft\Windows\Shell\FamilySafetyMonitor",
    "\Microsoft\Windows\Shell\FamilySafetyRefresh",
    "\Microsoft\Windows\Shell\FamilySafetyUpload",
    "\Microsoft\Windows\Windows Error Reporting\QueueReporting",
    "\Microsoft\Windows\Feedback\Siuf\DmClient",
    "\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload",
    "\Microsoft\Windows\CloudExperienceHost\CreateObjectTask"
)

Write-Host "[2/7] Zamanlanmis gorevler yeniden etkinlestiriliyor..." -ForegroundColor Yellow
Write-Host "      (Re-enabling scheduled tasks...)" -ForegroundColor Gray

$restoredTasksCount = 0
foreach ($task in $telemetryTasks) {
    try {
        $taskPath = Split-Path $task -Parent
        $taskName = Split-Path $task -Leaf
        if (-not $taskPath.EndsWith("\")) { $taskPath += "\" }

        $t = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction SilentlyContinue
        if ($t) {
            Write-Host "  - $taskName etkinlestiriliyor..." -NoNewline
            Enable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null
            Write-Host " [OK]" -ForegroundColor Green
            $restoredTasksCount++
        } else {
            Write-Host "  - $taskName bulunamadi [ATLANDI]" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host " [HATA]" -ForegroundColor Red
    }
}

Write-Host ""

# --- 3. RESTORE FILES & REMOVE IFEO BLOCKS ---
Write-Host "[3/7] Dosyalar geri yukleniyor ve IFEO engelleri kaldiriliyor..." -ForegroundColor Yellow
Write-Host "      (Restoring files from .bak and removing IFEO debugger blocks...)" -ForegroundColor Gray

# Remove IFEO Debuggers
$ifeoExecutables = @("CompatTelRunner.exe", "DeviceCensus.exe")
foreach ($exe in $ifeoExecutables) {
    try {
        $ifeoKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$exe"
        if (Test-Path $ifeoKey) {
            Remove-ItemProperty -Path $ifeoKey -Name "Debugger" -Force -ErrorAction SilentlyContinue
            Write-Host "  - $exe IFEO debugger engeli kaldirildi [OK]" -ForegroundColor Green
        }
    } catch {
        Write-Host "  - $exe IFEO kaldirilamadi: $_" -ForegroundColor Red
    }
}

# Restore files from .bak
$telemetryFiles = @(
    "$env:SystemRoot\System32\CompatTelRunner.exe",
    "$env:SystemRoot\System32\DeviceCensus.exe"
)

$restoredFilesCount = 0
foreach ($file in $telemetryFiles) {
    $fileName = [System.IO.Path]::GetFileName($file)
    $backup = "$file.bak"

    if (Test-Path $backup) {
        try {
            Write-Host "  - $fileName.bak -> $fileName geri donduruluyor..." -NoNewline
            takeown /F $backup /A | Out-Null
            icacls $backup /grant "*S-1-5-32-544:F" /c /q | Out-Null
            
            if (Test-Path $file) {
                Remove-Item -Path $file -Force -ErrorAction SilentlyContinue
            }
            Move-Item -Path $backup -Destination $file -Force -ErrorAction Stop
            Write-Host " [OK]" -ForegroundColor Green
            $restoredFilesCount++
        } catch {
            Write-Host " [HATA: $_]" -ForegroundColor Red
        }
    } else {
        Write-Host "  - $fileName.bak yedegi bulunamadi [ATLANDI]" -ForegroundColor DarkGray
    }
}

Write-Host ""

# --- 4. REMOVE FIREWALL RULES ---
Write-Host "[4/7] Guvenlik duvari telemetri engelleme kurallari kaldiriliyor..." -ForegroundColor Yellow
Write-Host "      (Removing firewall blocking rules...)" -ForegroundColor Gray

$firewallRuleNames = @("Block CompatTelRunner", "Block DeviceCensus")
$removedFirewallCount = 0
foreach ($ruleName in $firewallRuleNames) {
    try {
        $rule = Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue
        if ($rule) {
            Write-Host "  - $ruleName kaldiriliyor..." -NoNewline
            $rule | Remove-NetFirewallRule -ErrorAction Stop
            Write-Host " [OK]" -ForegroundColor Green
            $removedFirewallCount++
        } else {
            Write-Host "  - $ruleName bulunamadi [ATLANDI]" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host " [HATA: $_]" -ForegroundColor Red
    }
}

Write-Host ""

# --- 5. CLEAN UP HOSTS FILE ---
Write-Host "[5/7] Hosts dosyasindaki telemetri engelleri temizleniyor..." -ForegroundColor Yellow
Write-Host "      (Removing telemetry blocklist from hosts file...)" -ForegroundColor Gray

$hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
$startMarker = "# [Windows-Telemetry-Killer START]"
$endMarker = "# [Windows-Telemetry-Killer END]"

if (Test-Path $hostsPath) {
    try {
        $hostsContent = Get-Content -Path $hostsPath -Raw
        if ($hostsContent -match "(?s)$([regex]::Escape($startMarker)).*?$([regex]::Escape($endMarker))\r?\n?") {
            $cleanedContent = $hostsContent -replace "(?s)$([regex]::Escape($startMarker)).*?$([regex]::Escape($endMarker))\r?\n?", ""
            Set-Content -Path $hostsPath -Value $cleanedContent.TrimEnd() -Encoding ASCII -Force
            Write-Host "  - Hosts dosyasindaki telemetri kayitlari basariyla silindi [OK]" -ForegroundColor Green
        } else {
            Write-Host "  - Hosts dosyasinda ozel telemetri engeli bulunamadi [OK]" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host "  - Hosts dosyasi temizlenemedi: $_" -ForegroundColor Red
    }
}

Write-Host ""

# --- 6. RESTORE REGISTRY POLICIES ---
Write-Host "[6/7] Registry politikalari varsayilana donduruluyor..." -ForegroundColor Yellow
Write-Host "      (Reverting registry policies to Windows defaults...)" -ForegroundColor Gray

$registryRemovals = @(
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "AllowTelemetry" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "MaxTelemetryAllowed" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "DoNotShowFeedbackNotifications" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "CommercialDataOptIn" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "DisableEnterpriseAuthProxy" },
    @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection"; Name = "AllowTelemetry" },
    @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection"; Name = "MaxTelemetryAllowed" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "AITEnable" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "DisableUAR" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "DisableInventory" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "DisablePCA" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting"; Name = "Disabled" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting"; Name = "DoNotSendAdditionalData" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting"; Name = "LoggingDisabled" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows"; Name = "CEIPEnable" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent"; Name = "DisableWindowsConsumerFeatures" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent"; Name = "DisableSoftLanding" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo"; Name = "DisabledByGroupPolicy" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo"; Name = "Enabled" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name = "EnableActivityFeed" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name = "PublishUserActivities" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name = "UploadUserActivities" },
    @{ Path = "HKCU:\Software\Microsoft\InputPersonalization"; Name = "RestrictImplicitInkCollection" },
    @{ Path = "HKCU:\Software\Microsoft\InputPersonalization"; Name = "RestrictImplicitTextCollection" },
    @{ Path = "HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore"; Name = "HarvestContacts" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization"; Name = "RestrictImplicitInkCollection" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization"; Name = "RestrictImplicitTextCollection" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy"; Name = "TailoredExperiencesWithDiagnosticDataEnabled" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization"; Name = "DODownloadMode" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "AllowCortana" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "DisableWebSearch" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "ConnectedSearchUseWeb" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"; Name = "BingSearchEnabled" }
)

$clearedPoliciesCount = 0
foreach ($item in $registryRemovals) {
    if (Test-Path $item.Path) {
        $p = Get-ItemProperty -Path $item.Path -Name $item.Name -ErrorAction SilentlyContinue
        if ($p) {
            Remove-ItemProperty -Path $item.Path -Name $item.Name -Force -ErrorAction SilentlyContinue
            $clearedPoliciesCount++
        }
    }
}
Write-Host "  - $clearedPoliciesCount adet ozel politika kaldirildi [OK]" -ForegroundColor Green

# Reset AutoLogger-Diagtrack-Listener
$autoLoggerPath = "HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener"
if (Test-Path $autoLoggerPath) {
    Set-ItemProperty -Path $autoLoggerPath -Name "Start" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
    Write-Host "  - AutoLogger-Diagtrack-Listener baslatildi [OK]" -ForegroundColor Green
}

Write-Host ""

# --- 7. VERIFY WINDOWS UPDATE FUNCTIONALITY ---
Write-Host "[7/7] Windows Update baglanti ayarlari dogrulaniyor..." -ForegroundColor Yellow
Write-Host "      (Ensuring Windows Update is fully unblocked...)" -ForegroundColor Gray

$wuPolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
if (Test-Path $wuPolicyPath) {
    $badSetting = Get-ItemProperty -Path $wuPolicyPath -Name "DoNotConnectToWindowsUpdateInternetLocations" -ErrorAction SilentlyContinue
    if ($badSetting) {
        Remove-ItemProperty -Path $wuPolicyPath -Name "DoNotConnectToWindowsUpdateInternetLocations" -Force -ErrorAction SilentlyContinue
        Write-Host "  - Windows Update engeli kaldirildi [DUZELTILDI]" -ForegroundColor Green
    } else {
        Write-Host "  - Windows Update baglanti ayarlari saglikli [OK]" -ForegroundColor Green
    }
} else {
    Write-Host "  - Windows Update varsayilan durumda [OK]" -ForegroundColor Green
}

Write-Host ""
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "         Ayarlar Basariyla Geri Yuklendi!" -ForegroundColor Green
Write-Host "         Windows Settings Restored Successfully!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Write-Host ""
Write-Host "Ozet / Summary:" -ForegroundColor Cyan
Write-Host "  - Etkinlestirilen hizmetler (Services): $restoredServicesCount" -ForegroundColor White
Write-Host "  - Etkinlestirilen gorevler (Tasks):    $restoredTasksCount" -ForegroundColor White
Write-Host "  - Geri dondurulen dosyalar (Files):    $restoredFilesCount" -ForegroundColor White
Write-Host "  - Kaldirilan guvenlik duvari kurali:   $removedFirewallCount" -ForegroundColor White
Write-Host "  - Sifirlanan politikalar (Policies):    $clearedPoliciesCount" -ForegroundColor White
Write-Host ""
Write-Host "Not: Degisikliklerin tam etkili olmasi icin bilgisayarinizi yeniden baslatmaniz onerilir." -ForegroundColor Yellow
Write-Host ""

if (-not $NonInteractive) {
    Read-Host "Devam etmek ve cikmak icin Enter'a basin (Press Enter to exit)"
}
