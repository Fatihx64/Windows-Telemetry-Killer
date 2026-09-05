#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows Telemetry Killer v2.0
    Permanently stops, disables, blocks, and removes Windows telemetry components.

.DESCRIPTION
    A comprehensive tool to eliminate Windows 10 & 11 telemetry, background diagnostic
    collection, CompatTelRunner CPU spikes, and tracking services.

    Features:
    - Stops and permanently disables telemetry services (DiagTrack, dmwappushservice, DPS, etc.)
    - Safely disables 25+ telemetry and CEIP scheduled tasks (reversible)
    - Enforces strict privacy and zero-telemetry registry policies
    - Neutralizes CompatTelRunner.exe & DeviceCensus.exe (renames & IFEO debugger interception)
    - Fixes and preserves normal Windows Update functionality (removes destructive WSUS locks)
    - Adds outbound firewall blocking rules for telemetry binaries
    - Optionally blocks known Microsoft telemetry domains in the hosts file
    - Creates a Windows System Restore Point prior to modification (optional)

.PARAMETER NonInteractive
    Runs in silent/automated mode without interactive confirmation or Read-Host pauses.

.PARAMETER BlockHosts
    Appends Microsoft telemetry endpoints to %SystemRoot%\System32\drivers\etc\hosts.

.PARAMETER CreateRestorePoint
    Creates a Windows System Restore Point before making modifications.

.PARAMETER Force
    Skips interactive prompts and executes immediately.

.EXAMPLE
    .\TelemetryKiller.ps1
    Runs interactively with step-by-step progress display.

.EXAMPLE
    .\TelemetryKiller.ps1 -BlockHosts -CreateRestorePoint
    Applies all fixes, creates a restore point, and blocks telemetry domains.

.EXAMPLE
    .\TelemetryKiller.ps1 -NonInteractive -Force
    Runs silently in script/automation mode without pauses.
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$NonInteractive,
    [switch]$BlockHosts,
    [switch]$CreateRestorePoint,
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
        if ($BlockHosts) { $argList += " -BlockHosts" }
        if ($CreateRestorePoint) { $argList += " -CreateRestorePoint" }
        if ($Force) { $argList += " -Force" }
        Start-Process powershell.exe -ArgumentList $argList -Verb RunAs
        exit 0
    } catch {
        Write-Error "Yonetici haklari alinamadi. Lutfen PowerShell'i 'Yonetici olarak calistir' ile acin."
        exit 1
    }
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "        Windows Telemetry Killer v2.0" -ForegroundColor Cyan
Write-Host "   Advanced Windows Privacy & Anti-Telemetry Engine" -ForegroundColor DarkCyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host ""

# Optional: System Restore Point Creation
if ($CreateRestorePoint) {
    Write-Host "[*] Sistem Geri Yukleme Noktasi olusturuluyor (Creating Restore Point)..." -ForegroundColor Yellow
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description "Before Windows Telemetry Killer" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop | Out-Null
        Write-Host "    [OK] Geri yukleme noktasi olusturuldu." -ForegroundColor Green
    } catch {
        Write-Host "    [UYARI] Geri yukleme noktasi olusturulamadi: $_" -ForegroundColor Yellow
    }
    Write-Host ""
}

# --- 1. TELEMETRY SERVICES ---
$telemetryServices = @(
    @{ Name = "DiagTrack"; Desc = "Connected User Experiences and Telemetry" },
    @{ Name = "dmwappushservice"; Desc = "WAP Push Message Routing Service" },
    @{ Name = "DPS"; Desc = "Diagnostic Policy Service" },
    @{ Name = "WdiServiceHost"; Desc = "Diagnostic Service Host" },
    @{ Name = "WdiSystemHost"; Desc = "Diagnostic System Host" },
    @{ Name = "diagnosticshub.standardcollector.service"; Desc = "Microsoft Diagnostics Hub Standard Collector" },
    @{ Name = "RetailDemo"; Desc = "Retail Demo Service" }
)

Write-Host "[1/7] Telemetri hizmetleri durduruluyor ve devre disi birakiliyor..." -ForegroundColor Yellow
Write-Host "      (Stopping & disabling telemetry services...)" -ForegroundColor Gray

$disabledServicesCount = 0
foreach ($svcItem in $telemetryServices) {
    $serviceName = $svcItem.Name
    try {
        $svc = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
        if ($svc) {
            Write-Host "  - $serviceName ($($svcItem.Desc))..." -NoNewline
            if ($svc.Status -ne "Stopped") {
                Stop-Service -Name $serviceName -Force -ErrorAction SilentlyContinue
            }
            Set-Service -Name $serviceName -StartupType Disabled -ErrorAction SilentlyContinue
            
            # Enforce via registry to prevent Windows Update from re-enabling
            $svcRegPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$serviceName"
            if (Test-Path $svcRegPath) {
                Set-ItemProperty -Path $svcRegPath -Name "Start" -Value 4 -Type DWord -Force -ErrorAction SilentlyContinue
            }
            Write-Host " [OK]" -ForegroundColor Green
            $disabledServicesCount++
        } else {
            Write-Host "  - $serviceName ($($svcItem.Desc)) bulunamadi [ATLANDI]" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host " [HATA: $_]" -ForegroundColor Red
    }
}

Write-Host ""

# --- 2. SCHEDULED TASKS ---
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

Write-Host "[2/7] Zamanlanmis gorevler guvenle devre disi birakiliyor..." -ForegroundColor Yellow
Write-Host "      (Safely disabling telemetry scheduled tasks...)" -ForegroundColor Gray

$disabledTasksCount = 0
foreach ($task in $telemetryTasks) {
    try {
        $taskPath = Split-Path $task -Parent
        $taskName = Split-Path $task -Leaf
        if (-not $taskPath.EndsWith("\")) { $taskPath += "\" }

        $t = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction SilentlyContinue
        if ($t) {
            Write-Host "  - $taskName devre disi birakiliyor..." -NoNewline
            Disable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null
            Write-Host " [OK]" -ForegroundColor Green
            $disabledTasksCount++
        } else {
            Write-Host "  - $taskName bulunamadi [ATLANDI]" -ForegroundColor DarkGray
        }
    } catch {
        Write-Host " [HATA]" -ForegroundColor Red
    }
}

Write-Host ""

# --- 3. REGISTRY PRIVACY & TELEMETRY POLICIES ---
$registrySettings = @(
    # DataCollection (0 = Security/Minimal, 1 = Basic, 2 = Enhanced, 3 = Full)
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "AllowTelemetry"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "MaxTelemetryAllowed"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "DoNotShowFeedbackNotifications"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "CommercialDataOptIn"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name = "DisableEnterpriseAuthProxy"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection"; Name = "AllowTelemetry"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection"; Name = "MaxTelemetryAllowed"; Value = 0; Type = "DWord" },

    # Application Compatibility & Inventory
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "AITEnable"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "DisableUAR"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "DisableInventory"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat"; Name = "DisablePCA"; Value = 1; Type = "DWord" },

    # Windows Error Reporting Telemetry Uploads
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting"; Name = "Disabled"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting"; Name = "DoNotSendAdditionalData"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting"; Name = "LoggingDisabled"; Value = 1; Type = "DWord" },

    # Customer Experience Improvement Program (CEIP) / SQM
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows"; Name = "CEIPEnable"; Value = 0; Type = "DWord" },

    # Cloud Content & Consumer Promotions
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent"; Name = "DisableWindowsConsumerFeatures"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent"; Name = "DisableSoftLanding"; Value = 1; Type = "DWord" },

    # Advertising ID
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo"; Name = "DisabledByGroupPolicy"; Value = 1; Type = "DWord" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo"; Name = "Enabled"; Value = 0; Type = "DWord" },

    # Activity History & Uploads
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name = "EnableActivityFeed"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name = "PublishUserActivities"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name = "UploadUserActivities"; Value = 0; Type = "DWord" },

    # Inking & Typing Data Harvesting (Keylogger/Telemetry)
    @{ Path = "HKCU:\Software\Microsoft\InputPersonalization"; Name = "RestrictImplicitInkCollection"; Value = 1; Type = "DWord" },
    @{ Path = "HKCU:\Software\Microsoft\InputPersonalization"; Name = "RestrictImplicitTextCollection"; Value = 1; Type = "DWord" },
    @{ Path = "HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore"; Name = "HarvestContacts"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization"; Name = "RestrictImplicitInkCollection"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization"; Name = "RestrictImplicitTextCollection"; Value = 1; Type = "DWord" },

    # Privacy & Diagnostic Feedback
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy"; Name = "TailoredExperiencesWithDiagnosticDataEnabled"; Value = 0; Type = "DWord" },
    @{ Path = "HKCU:\Software\Microsoft\Siuf\Rules"; Name = "NumberOfSIUFInPeriod"; Value = 0; Type = "DWord" },

    # Delivery Optimization (0 = HTTP/BITS only, disables P2P telemetry and uploading)
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization"; Name = "DODownloadMode"; Value = 0; Type = "DWord" },

    # Windows Search & Start Menu Telemetry
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "AllowCortana"; Value = 0; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "DisableWebSearch"; Value = 1; Type = "DWord" },
    @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"; Name = "ConnectedSearchUseWeb"; Value = 0; Type = "DWord" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"; Name = "BingSearchEnabled"; Value = 0; Type = "DWord" },
    @{ Path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"; Name = "CortanaConsent"; Value = 0; Type = "DWord" },

    # AutoLogger Listener
    @{ Path = "HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener"; Name = "Start"; Value = 0; Type = "DWord" }
)

Write-Host "[3/7] Registry gizlilik ve telemetri ilkeleri yapilandiriliyor..." -ForegroundColor Yellow
Write-Host "      (Configuring registry privacy and telemetry policies...)" -ForegroundColor Gray

$configuredRegCount = 0
foreach ($reg in $registrySettings) {
    try {
        if (-not (Test-Path $reg.Path)) {
            New-Item -Path $reg.Path -Force | Out-Null
        }
        Set-ItemProperty -Path $reg.Path -Name $reg.Name -Value $reg.Value -Type $reg.Type -Force -ErrorAction Stop
        Write-Host "  - $($reg.Name) = $($reg.Value)..." -NoNewline
        Write-Host " [OK]" -ForegroundColor Green
        $configuredRegCount++
    } catch {
        Write-Host "  - $($reg.Name) [HATA: $_]" -ForegroundColor Red
    }
}

Write-Host ""

# --- 4. REPAIR WINDOWS UPDATE SETTING (BUG FIX FROM v1.0) ---
Write-Host "[4/7] Windows Update ayarlari kontrol ediliyor ve onariliyor..." -ForegroundColor Yellow
Write-Host "      (Ensuring normal Windows Update connectivity remains functional...)" -ForegroundColor Gray

# In v1.0, DoNotConnectToWindowsUpdateInternetLocations was mistakenly set to 1, breaking Windows Updates.
# Here we safely remove it so Windows Update works normally while telemetry is blocked.
$wuPolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
if (Test-Path $wuPolicyPath) {
    $badSetting = Get-ItemProperty -Path $wuPolicyPath -Name "DoNotConnectToWindowsUpdateInternetLocations" -ErrorAction SilentlyContinue
    if ($badSetting) {
        Remove-ItemProperty -Path $wuPolicyPath -Name "DoNotConnectToWindowsUpdateInternetLocations" -Force -ErrorAction SilentlyContinue
        Write-Host "  - Eski DoNotConnectToWindowsUpdateInternetLocations kisitlamasi kaldirildi [DUZELTILDI]" -ForegroundColor Green
    } else {
        Write-Host "  - Windows Update baglanti politikasi temiz [OK]" -ForegroundColor Green
    }
} else {
    Write-Host "  - Windows Update politikasi varsayilan durumda [OK]" -ForegroundColor Green
}

Write-Host ""

# --- 5. TELEMETRY EXECUTABLES NEUTRALIZATION ---
Write-Host "[5/7] Telemetri calistirilabilir dosyalari etkisiz hale getiriliyor..." -ForegroundColor Yellow
Write-Host "      (Neutralizing telemetry binaries via rename and IFEO debugger redirection...)" -ForegroundColor Gray

# First, terminate running telemetry processes to prevent file locks
$targetProcessNames = @("CompatTelRunner", "DeviceCensus")
foreach ($procName in $targetProcessNames) {
    $running = Get-Process -Name $procName -ErrorAction SilentlyContinue
    if ($running) {
        Write-Host "  - Calisan $procName islemi sonlandiriliyor..." -NoNewline
        Stop-Process -Name $procName -Force -ErrorAction SilentlyContinue
        Write-Host " [OK]" -ForegroundColor Green
    }
}

$telemetryFiles = @(
    "$env:SystemRoot\System32\CompatTelRunner.exe",
    "$env:SystemRoot\System32\DeviceCensus.exe"
)

# Neutralize via file rename (with language-neutral SID *S-1-5-32-544 for Administrators)
$neutralizedFilesCount = 0
foreach ($file in $telemetryFiles) {
    $fileName = [System.IO.Path]::GetFileName($file)
    $backup = "$file.bak"

    if (Test-Path $file) {
        try {
            Write-Host "  - $fileName sahipligi aliniyor ve izinler veriliyor..." -NoNewline
            takeown /F $file /A | Out-Null
            icacls $file /grant "*S-1-5-32-544:F" /c /q | Out-Null
            Write-Host " [OK]" -ForegroundColor Green

            Write-Host "  - $fileName -> $fileName.bak..." -NoNewline
            if (Test-Path $backup) {
                Remove-Item -Path $backup -Force -ErrorAction SilentlyContinue
            }
            Move-Item -Path $file -Destination $backup -Force -ErrorAction Stop
            Write-Host " [OK]" -ForegroundColor Green
            $neutralizedFilesCount++
        } catch {
            Write-Host " [HATA: $_]" -ForegroundColor Red
        }
    } elseif (Test-Path $backup) {
        Write-Host "  - $fileName zaten .bak olarak yeniden adlandirilmis [OK]" -ForegroundColor Green
        $neutralizedFilesCount++
    } else {
        Write-Host "  - $fileName bulunamadi [ATLANDI]" -ForegroundColor DarkGray
    }
}

# Apply IFEO (Image File Execution Options) Redirection
# Even if Windows Update or SFC restores the original binary, IFEO intercepts execution
Write-Host "  - IFEO (Image File Execution Options) hata ayiklayici engeli uygulaniyor..." -ForegroundColor Gray
$ifeoExecutables = @("CompatTelRunner.exe", "DeviceCensus.exe")
foreach ($exe in $ifeoExecutables) {
    try {
        $ifeoKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$exe"
        if (-not (Test-Path $ifeoKey)) {
            New-Item -Path $ifeoKey -Force | Out-Null
        }
        Set-ItemProperty -Path $ifeoKey -Name "Debugger" -Value "systray.exe" -Type String -Force
        Write-Host "    - $exe IFEO debugger engeli aktif [OK]" -ForegroundColor Green
    } catch {
        Write-Host "    - $exe IFEO engeli eklenemedi: $_" -ForegroundColor Red
    }
}

Write-Host ""

# --- 6. FIREWALL RULES ---
Write-Host "[6/7] Giden baglanti guvenlik duvari kurallari yapilandiriliyor..." -ForegroundColor Yellow
Write-Host "      (Adding outbound firewall blocking rules...)" -ForegroundColor Gray

$firewallRules = @(
    @{ Name = "Block CompatTelRunner"; Path = "$env:SystemRoot\System32\CompatTelRunner.exe" },
    @{ Name = "Block DeviceCensus"; Path = "$env:SystemRoot\System32\DeviceCensus.exe" }
)

$blockedFirewallCount = 0
foreach ($rule in $firewallRules) {
    try {
        Write-Host "  - $($rule.Name)..." -NoNewline
        # Remove existing rule to prevent duplicate entries
        Get-NetFirewallRule -DisplayName $rule.Name -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
        New-NetFirewallRule -DisplayName $rule.Name -Direction Outbound -Program $rule.Path -Action Block -Profile Any -ErrorAction Stop | Out-Null
        Write-Host " [OK]" -ForegroundColor Green
        $blockedFirewallCount++
    } catch {
        Write-Host " [HATA: $_]" -ForegroundColor Red
    }
}

Write-Host ""

# --- 7. HOSTS FILE TELEMETRY BLOCKING (OPTIONAL / BLOCKHOSTS) ---
$hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
$startMarker = "# [Windows-Telemetry-Killer START]"
$endMarker = "# [Windows-Telemetry-Killer END]"

$telemetryDomains = @(
    "v10.events.data.microsoft.com",
    "v20.events.data.microsoft.com",
    "telemetry.microsoft.com",
    "watson.telemetry.microsoft.com",
    "settings-win.data.microsoft.com",
    "diagnostics.support.microsoft.com",
    "feedback.microsoft-ho.com",
    "feedback.search.microsoft.com",
    "rads.msn.com",
    "preview.msn.com",
    "df.telemetry.microsoft.com",
    "reports.wes.df.telemetry.microsoft.com",
    "cs1.wpc.v0cdn.net",
    "v10.vortex-win.data.microsoft.com",
    "settings-sandbox.data.microsoft.com",
    "oca.telemetry.microsoft.com",
    "oca.telemetry.microsoft.com.nsatc.net",
    "wes.df.telemetry.microsoft.com",
    "services.wes.df.telemetry.microsoft.com",
    "sqm.df.telemetry.microsoft.com",
    "telemetry.urs.microsoft.com",
    "telemetry.appex.bing.net",
    "telecommand.telemetry.microsoft.com",
    "telecommand.telemetry.microsoft.com.nsatc.net",
    "activity.windows.com"
)

Write-Host "[7/7] Hosts dosyasi telemetri alan adi engelleme kontrol ediliyor..." -ForegroundColor Yellow
Write-Host "      (Checking hosts file domain-level blocking...)" -ForegroundColor Gray

if ($BlockHosts) {
    try {
        Write-Host "  - Hosts dosyasina telemetri alan adlari ekleniyor..." -NoNewline
        $currentHosts = if (Test-Path $hostsPath) { Get-Content -Path $hostsPath -Raw } else { "" }

        # Remove existing block section if present
        if ($currentHosts -match "(?s)$([regex]::Escape($startMarker)).*?$([regex]::Escape($endMarker))\r?\n?") {
            $currentHosts = $currentHosts -replace "(?s)$([regex]::Escape($startMarker)).*?$([regex]::Escape($endMarker))\r?\n?", ""
        }

        $blockContent = "`r`n$startMarker`r`n"
        foreach ($domain in $telemetryDomains) {
            $blockContent += "0.0.0.0 $domain`r`n"
        }
        $blockContent += "$endMarker`r`n"

        $newHosts = $currentHosts.TrimEnd() + $blockContent
        Set-Content -Path $hostsPath -Value $newHosts -Encoding ASCII -Force
        Write-Host " [OK] ($($telemetryDomains.Count) alan adi engellendi)" -ForegroundColor Green
    } catch {
        Write-Host " [HATA: $_]" -ForegroundColor Red
    }
} else {
    Write-Host "  - Hosts engelleme atlandi (Etkinlestirmek icin -BlockHosts parametresini kullanin)" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "==========================================================" -ForegroundColor Green
Write-Host "         Telemetri Temizleme Tamamlandi!" -ForegroundColor Green
Write-Host "         Telemetry Cleanup Completed Successfully!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Green
Write-Host ""
Write-Host "Ozet / Summary:" -ForegroundColor Cyan
Write-Host "  - Devre disi birakilan hizmetler (Services): $disabledServicesCount" -ForegroundColor White
Write-Host "  - Kapatilan gorevler (Tasks):               $disabledTasksCount" -ForegroundColor White
Write-Host "  - Yapilandirilan ilkeler (Policies):         $configuredRegCount" -ForegroundColor White
Write-Host "  - Etkisiz kilinan dosyalar (Files):          $neutralizedFilesCount" -ForegroundColor White
Write-Host "  - Guvenlik duvari kurallari (Firewall):      $blockedFirewallCount" -ForegroundColor White
Write-Host ""
Write-Host "Not: Degisikliklerin tam etkili olmasi icin bilgisayarinizi yeniden baslatmaniz onerilir." -ForegroundColor Yellow
Write-Host "Tip: Geri almak isterseniz 'TelemetryRestore.ps1' betigini calistirabilirsiniz." -ForegroundColor Yellow
Write-Host ""

if (-not $NonInteractive) {
    Read-Host "Devam etmek ve cikmak icin Enter'a basin (Press Enter to exit)"
}
