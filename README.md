# Windows Telemetry Killer v2.0 🛡️

A comprehensive, safe, and reversible PowerShell privacy suite to permanently disable, block, and neutralize Windows telemetry, diagnostic data collection, and persistent background processes like **CompatTelRunner** on Windows 10 and 11.

---

[English](#english) | [Türkçe](#türkçe)

---

<a name="english"></a>
## 🎯 Overview (English)

Windows 10 and 11 continuously collect diagnostic, app usage, system inventory, and user activity data in the background. The **CompatTelRunner.exe** and **DeviceCensus.exe** processes frequently cause high CPU, memory, and disk I/O spikes.

**Windows Telemetry Killer v2.0** eliminates telemetry at every layer:
1. **Services Layer**: Stops and permanently disables telemetry services (`DiagTrack`, `dmwappushservice`, `DPS`, etc.).
2. **Task Scheduler Layer**: Safely disables 25+ telemetry and CEIP scheduled tasks without deleting system definitions.
3. **Registry & Policy Layer**: Enforces strict zero-telemetry group policies (DataCollection, Advertising ID, Activity History, Inking/Typing, Windows Error Reporting).
4. **Binary Neutralization Layer**: Terminates running processes, grants permissions via language-neutral SIDs, renames binaries to `.bak`, and applies **IFEO (Image File Execution Options)** debugger redirection so binaries cannot run even if restored by Windows updates.
5. **Firewall Protection**: Adds outbound firewall rules blocking telemetry executables.
6. **Domain Blocking (Optional)**: Blocks 25+ known Microsoft telemetry endpoints directly via `%SystemRoot%\System32\drivers\etc\hosts`.
7. **Complete Reversibility**: Includes `TelemetryRestore.ps1` to restore Windows default settings at any time.

---

## ✨ Features & What's New in v2.0

- 🛠️ **Windows Update Safety Fix**: Fixed an issue where previous scripts blocked Windows Update internet locations. In v2.0, Windows Update works normally while telemetry is stopped.
- 🔒 **IFEO Debugger Interception**: Even if Windows Update or `sfc /scannow` restores `CompatTelRunner.exe`, Windows intercepts and terminates it instantly via Image File Execution Options.
- 🌐 **Multi-Language Windows Compatibility**: File ownership and ACLs now use universal SIDs (`*S-1-5-32-544`), working seamlessly on Turkish, English, German, French, and all other Windows localized editions.
- 🌐 **Hosts-Level Domain Blocking (`-BlockHosts`)**: Optional domain sinkholing for known telemetry and diagnostics servers.
- 💾 **System Restore Point Integration (`-CreateRestorePoint`)**: Create a system restore point with one switch before applying changes.
- ⚡ **Non-Interactive Automation (`-NonInteractive`)**: Suitable for deployment scripts, automated provisioning, and sysprep workflows.
- 🔄 **Dedicated Restore Tool (`TelemetryRestore.ps1`)**: Complete restoration script that returns all services, tasks, files, registry keys, and firewall rules to original Windows defaults.

---

## 📋 Requirements

- Windows 10 or Windows 11 (Home, Pro, Enterprise, Education)
- Administrator privileges
- PowerShell 5.1 or later / PowerShell 7+

---

## 🚀 Usage

### 1. Kill Telemetry (Standard Interactive Mode)
Right-click PowerShell and select **Run as Administrator**, then execute:
```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\TelemetryKiller.ps1
```

### 2. Maximum Privacy (With Hosts Blocking & Restore Point)
```powershell
.\TelemetryKiller.ps1 -BlockHosts -CreateRestorePoint
```

### 3. Silent / Automation Mode (No prompts)
```powershell
powershell.exe -ExecutionPolicy Bypass -File ".\TelemetryKiller.ps1" -NonInteractive -Force
```

### 4. Restore Defaults (Undo Changes)
If you ever want to revert all changes back to Windows defaults:
```powershell
.\TelemetryRestore.ps1
```

---

## ⚙️ Parameters

### `TelemetryKiller.ps1`

| Parameter | Description |
|---|---|
| `-BlockHosts` | Appends known Microsoft telemetry endpoints to `hosts` file (`0.0.0.0`) |
| `-CreateRestorePoint` | Creates a Windows System Restore Point prior to making modifications |
| `-NonInteractive` | Runs silently without interactive prompts or `Read-Host` pauses |
| `-Force` | Suppresses confirmation prompts and executes immediately |

### `TelemetryRestore.ps1`

| Parameter | Description |
|---|---|
| `-NonInteractive` | Runs silently without pause prompts |
| `-Force` | Suppresses confirmation prompts |

---

## 🛡️ Privacy & Performance Benefits

- **Zero Diagnostic Data Transmission**: Blocks outgoing diagnostic packets and CEIP reports.
- **Eliminates High CPU Spikes**: CompatTelRunner and DeviceCensus cannot run in the background.
- **Reduced Disk & Network I/O**: Diagnostic logging and Delivery Optimization P2P uploads are stopped.
- **Normal Windows Update**: Windows security and feature updates continue to download and install normally.

---
---

<a name="türkçe"></a>
## 🎯 Genel Bakış (Türkçe)

Windows 10 ve 11, arka planda sürekli olarak tanılama, uygulama kullanımı, sistem envanteri ve kullanıcı etkinliği verilerini toplar. Özellikle **CompatTelRunner.exe** ve **DeviceCensus.exe** işlemleri sık sık yüksek CPU, RAM ve disk kullanımına (takılma ve donmalara) yol açar.

**Windows Telemetry Killer v2.0**, telemetriyi her katmanda ortadan kaldırır:
1. **Hizmetler Katmanı**: Telemetri hizmetlerini (`DiagTrack`, `dmwappushservice`, `DPS` vb.) durdurur ve kalıcı olarak devre dışı bırakır.
2. **Görev Zamanlayıcı Katmanı**: 25'ten fazla telemetri görevini sistemden silmeden güvenle devre dışı bırakır (istenildiğinde kolayca geri açılabilir).
3. **Kayıt Defteri & Politika Katmanı**: Sıfır telemetri ilkelerini (Veri toplama, Reklam Kimliği, Etkinlik Geçmişi, Yazma/Mürekkep telemetrisi, Hata Raporlama) uygular.
4. **Çalıştırılabilir Dosya Engeli**: Çalışan işlemleri sonlandırır, Türkçe dahil tüm dillerde geçerli SID ile sahipliği alır, dosyaları `.bak` olarak yeniden adlandırır ve **IFEO** ile Windows Güncellemeleri dosyayı geri yüklese dahi çalışmasını engeller.
5. **Güvenlik Duvarı**: Telemetri dosyalarının internete çıkışını giden bağlantı kurallarıyla engeller.
6. **Alan Adı Engelleme (İsteğe Bağlı)**: Microsoft telemetri sunucularını `hosts` dosyası üzerinden engeller (`-BlockHosts`).
7. **Eksiksiz Geri Alma**: İstenildiği an tüm ayarları fabrika varsayılanlarına döndüren `TelemetryRestore.ps1` betiğini içerir.

---

## 🚀 Kullanım (Türkçe)

### 1. Telemetriyi Temizleme (Normal Çalıştırma)
PowerShell'i sağ tıklayıp **Yönetici olarak çalıştır**ın:
```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\TelemetryKiller.ps1
```

### 2. Tam Koruma (Hosts Engelleme + Geri Yükleme Noktası ile)
```powershell
.\TelemetryKiller.ps1 -BlockHosts -CreateRestorePoint
```

### 3. Ayarları Fabrika Varsayılanlarına Geri Yükleme
Tüm ayarları, görevleri ve hizmetleri eski haline döndürmek için:
```powershell
.\TelemetryRestore.ps1
```

---

## ⚖️ Lisans

Bu proje [MIT Lisansı](LICENSE) altında sunulmaktadır.
Kullanmadan önce Sistem Geri Yükleme Noktası oluşturulması önerilir (`-CreateRestorePoint`).
