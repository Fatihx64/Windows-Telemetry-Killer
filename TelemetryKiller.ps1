#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Windows Telemetry Killer - Telemetri hizmetlerini tamamen sistemden kaldırır
.DESCRIPTION
    CompatTelRunner ve tüm Windows telemetri bileşenlerini durdurur, devre dışı bırakır ve siler
#>

$ErrorActionPreference = "SilentlyContinue"

Write-Host "======================================" -ForegroundColor Cyan
Write-Host "  Windows Telemetry Killer v1.0" -ForegroundColor Cyan
Write-Host "======================================" -ForegroundColor Cyan
Write-Host ""

# Telemetri ile ilgili hizmetler
$telemetryServices = @(
    "DiagTrack",                    # Connected User Experiences and Telemetry
    "dmwappushservice",             # WAP Push Message Routing Service
    "DPS",                          # Diagnostic Policy Service
    "WdiServiceHost",              # Diagnostic Service Host
    "WdiSystemHost",               # Diagnostic System Host
    "diagnosticshub.standardcollector.service" # Microsoft Diagnostics Hub
)

# Task Scheduler'daki telemetri görevleri
$telemetryTasks = @(
    "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser",
    "\Microsoft\Windows\Application Experience\ProgramDataUpdater",
    "\Microsoft\Windows\Application Experience\StartupAppTask",
    "\Microsoft\Windows\Application Experience\AitAgent",
    "\Microsoft\Windows\Autochk\Proxy",
    "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
    "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip",
    "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
    "\Microsoft\Windows\Maintenance\WinSAT",
    "\Microsoft\Windows\Application Experience\PcaPatchDbTask",
    "\Microsoft\Windows\Maps\MapsUpdateTask",
    "\Microsoft\Windows\Maps\MapsToastTask",
    "\Microsoft\Windows\Mobile Broadband Accounts\MNO Metadata Parser",
    "\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem",
    "\Microsoft\Windows\Shell\FamilySafetyMonitor",
    "\Microsoft\Windows\Shell\FamilySafetyRefresh",
    "\Microsoft\Windows\Shell\FamilySafetyUpload",
    "\Microsoft\Windows\Windows Error Reporting\QueueReporting"
)

# Registry ayarları
$registryPaths = @{
    "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" = @{
        "AllowTelemetry" = 0
        "DoNotShowFeedbackNotifications" = 1
        "MaxTelemetryAllowed" = 0
    }
    "HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat" = @{
        "AITEnable" = 0
        "DisableUAR" = 1
    }
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" = @{
        "AllowTelemetry" = 0
        "MaxTelemetryAllowed" = 0
    }
    "HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener" = @{
        "Start" = 0
    }
}

# Telemetri dosyaları
$telemetryFiles = @(
    "$env:SystemRoot\System32\CompatTelRunner.exe",
    "$env:SystemRoot\System32\DeviceCensus.exe",
    "$env:SystemRoot\System32\compattelrunner.exe.bak"
)

Write-Host "[1/6] Telemetri hizmetleri durduruluyor ve devre dışı bırakılıyor..." -ForegroundColor Yellow

foreach ($service in $telemetryServices) {
    try {
        $svc = Get-Service -Name $service -ErrorAction SilentlyContinue
        if ($svc) {
            Write-Host "  - $service durduruluyor..." -NoNewline
            Stop-Service -Name $service -Force -ErrorAction SilentlyContinue
            Set-Service -Name $service -StartupType Disabled -ErrorAction SilentlyContinue
            Write-Host " [OK]" -ForegroundColor Green
        } else {
            Write-Host "  - $service bulunamadı [ATLANDI]" -ForegroundColor Gray
        }
    } catch {
        Write-Host " [HATA]" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "[2/6] Task Scheduler görevleri devre dışı bırakılıyor..." -ForegroundColor Yellow

foreach ($task in $telemetryTasks) {
    try {
        $taskExists = Get-ScheduledTask -TaskPath ($task.Substring(0, $task.LastIndexOf('\')+1)) -TaskName ($task.Substring($task.LastIndexOf('\')+1)) -ErrorAction SilentlyContinue
        if ($taskExists) {
            Write-Host "  - $($task.Substring($task.LastIndexOf('\')+1)) devre dışı bırakılıyor..." -NoNewline
            Disable-ScheduledTask -TaskPath ($task.Substring(0, $task.LastIndexOf('\')+1)) -TaskName ($task.Substring($task.LastIndexOf('\')+1)) -ErrorAction SilentlyContinue | Out-Null
            Unregister-ScheduledTask -TaskPath ($task.Substring(0, $task.LastIndexOf('\')+1)) -TaskName ($task.Substring($task.LastIndexOf('\')+1)) -Confirm:$false -ErrorAction SilentlyContinue
            Write-Host " [OK]" -ForegroundColor Green
        } else {
            Write-Host "  - $($task.Substring($task.LastIndexOf('\')+1)) bulunamadı [ATLANDI]" -ForegroundColor Gray
        }
    } catch {
        Write-Host " [HATA]" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "[3/6] Registry ayarları yapılandırılıyor..." -ForegroundColor Yellow

foreach ($path in $registryPaths.Keys) {
    try {
        if (-not (Test-Path $path)) {
            Write-Host "  - Registry yolu oluşturuluyor: $path" -ForegroundColor Gray
            New-Item -Path $path -Force | Out-Null
        }
        
        foreach ($key in $registryPaths[$path].Keys) {
            $value = $registryPaths[$path][$key]
            Write-Host "  - $key = $value..." -NoNewline
            Set-ItemProperty -Path $path -Name $key -Value $value -Type DWord -Force
            Write-Host " [OK]" -ForegroundColor Green
        }
    } catch {
        Write-Host " [HATA]" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "[4/6] Telemetri dosyaları yeniden adlandırılıyor..." -ForegroundColor Yellow

foreach ($file in $telemetryFiles) {
    if (Test-Path $file) {
        try {
            $backup = "$file.bak"
            Write-Host "  - $([System.IO.Path]::GetFileName($file)) -> .bak..." -NoNewline
            
            # Dosya sahipliğini al
            takeown /F $file /A | Out-Null
            icacls $file /grant Administrators:F | Out-Null
            
            # Dosyayı yeniden adlandır
            Move-Item -Path $file -Destination $backup -Force
            Write-Host " [OK]" -ForegroundColor Green
        } catch {
            Write-Host " [HATA]" -ForegroundColor Red
        }
    }
}

Write-Host ""
Write-Host "[5/6] Windows Update üzerinden telemetri engelleniyor..." -ForegroundColor Yellow

# Windows Update üzerinden telemetri bileşenlerinin güncellenmesini engelle
$wuPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
if (-not (Test-Path $wuPath)) {
    New-Item -Path $wuPath -Force | Out-Null
}
Set-ItemProperty -Path $wuPath -Name "DoNotConnectToWindowsUpdateInternetLocations" -Value 1 -Type DWord -Force
Write-Host "  - Windows Update telemetri engellendi [OK]" -ForegroundColor Green

Write-Host ""
Write-Host "[6/6] Firewall kuralları ekleniyor..." -ForegroundColor Yellow

# CompatTelRunner için firewall kuralı
try {
    Write-Host "  - CompatTelRunner.exe engelleniyor..." -NoNewline
    New-NetFirewallRule -DisplayName "Block CompatTelRunner" -Direction Outbound -Program "$env:SystemRoot\System32\CompatTelRunner.exe" -Action Block -ErrorAction SilentlyContinue | Out-Null
    Write-Host " [OK]" -ForegroundColor Green
} catch {
    Write-Host " [ATLANDI]" -ForegroundColor Gray
}

# DeviceCensus için firewall kuralı
try {
    Write-Host "  - DeviceCensus.exe engelleniyor..." -NoNewline
    New-NetFirewallRule -DisplayName "Block DeviceCensus" -Direction Outbound -Program "$env:SystemRoot\System32\DeviceCensus.exe" -Action Block -ErrorAction SilentlyContinue | Out-Null
    Write-Host " [OK]" -ForegroundColor Green
} catch {
    Write-Host " [ATLANDI]" -ForegroundColor Gray
}

Write-Host ""
Write-Host "======================================" -ForegroundColor Green
Write-Host "  Telemetri Temizleme Tamamlandı!" -ForegroundColor Green
Write-Host "======================================" -ForegroundColor Green
Write-Host ""
Write-Host "Not: Değişikliklerin tam olarak etkinleşmesi için sistemi yeniden başlatmanız önerilir." -ForegroundColor Yellow
Write-Host ""
Read-Host "Devam etmek için Enter'a basın"
