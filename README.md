# Windows Telemetry Killer

A comprehensive PowerShell script to permanently disable, remove, and block all Windows telemetry services, with a focus on eliminating the persistent **CompatTelRunner** process.

## 🎯 Purpose

This tool completely stops Windows from collecting and transmitting telemetry data to Microsoft by:
- Disabling all telemetry-related services
- Removing scheduled tasks that collect diagnostic data
- Blocking telemetry executables via firewall rules
- Renaming core telemetry binaries to prevent execution
- Configuring registry settings to disable data collection

## ✨ Features

### Services Disabled
- **DiagTrack** - Connected User Experiences and Telemetry
- **dmwappushservice** - WAP Push Message Routing Service
- **DPS** - Diagnostic Policy Service
- **WdiServiceHost** - Diagnostic Service Host
- **WdiSystemHost** - Diagnostic System Host
- **diagnosticshub.standardcollector.service** - Microsoft Diagnostics Hub

### Scheduled Tasks Removed
- Microsoft Compatibility Appraiser
- ProgramDataUpdater
- CompatTelRunner tasks
- Customer Experience Improvement Program (CEIP)
- Windows Error Reporting
- And 15+ other telemetry tasks

### Files Neutralized
- `CompatTelRunner.exe` → Renamed to `.bak`
- `DeviceCensus.exe` → Renamed to `.bak`

### Firewall Protection
- Outbound blocking rules for telemetry executables
- Prevents re-activation even if files are restored

## 📋 Requirements

- Windows 10/11 (any edition)
- Administrator privileges
- PowerShell 5.0 or later

## 🚀 Usage

### Option 1: Run Directly (Recommended)
```powershell
# Right-click PowerShell and select "Run as Administrator"
powershell -ExecutionPolicy Bypass -File "TelemetryKiller.ps1"
```

### Option 2: Set Execution Policy First
```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\TelemetryKiller.ps1
```

### Option 3: One-Liner
```powershell
powershell -ExecutionPolicy Bypass -Command "& { Invoke-Expression (Get-Content 'TelemetryKiller.ps1' -Raw) }"
```

## 📸 What to Expect

The script will:
1. ✅ Stop and disable 6+ telemetry services
2. ✅ Disable and unregister 18+ scheduled tasks
3. ✅ Configure registry keys to block telemetry at the policy level
4. ✅ Rename telemetry executables to prevent execution
5. ✅ Block Windows Update from reinstalling telemetry components
6. ✅ Add firewall rules to block outbound telemetry connections

### Sample Output
```
======================================
  Windows Telemetry Killer v1.0
======================================

[1/6] Stopping and disabling telemetry services...
  - DiagTrack stopping... [OK]
  - dmwappushservice stopping... [OK]
  
[2/6] Disabling Task Scheduler tasks...
  - Microsoft Compatibility Appraiser disabling... [OK]
  - ProgramDataUpdater disabling... [OK]

[3/6] Configuring registry settings...
  - AllowTelemetry = 0... [OK]
  - DoNotShowFeedbackNotifications = 1... [OK]

[4/6] Renaming telemetry files...
  - CompatTelRunner.exe -> .bak... [OK]

[5/6] Blocking via Windows Update...
  - Windows Update telemetry blocked [OK]

[6/6] Adding firewall rules...
  - CompatTelRunner.exe blocked... [OK]
  - DeviceCensus.exe blocked... [OK]

======================================
  Telemetry Cleanup Completed!
======================================

Note: A system restart is recommended for changes to take full effect.
```

## ⚠️ Impact & Considerations

### ✅ What's NOT Affected (Safe)
- Windows Update - Continues to work normally
- System Stability - No critical components are removed
- Core Features - All Windows features remain functional
- Performance - Actually improves (less background processes)

### ⚡ What MAY Be Affected (Minor)
- **Program Compatibility Assistant** - Automatic compatibility suggestions may not appear
- **Windows Feedback Hub** - Feedback submission will not work
- **Diagnostic Troubleshooters** - Some automated troubleshooters may be limited
- **WinSAT** - System performance rating tool will not run

> **Note:** These are non-critical features. Millions of users run Windows without telemetry services with no issues.

## 🔄 Reverting Changes

If you need to restore telemetry services (not recommended):

1. Re-enable services via Services console (`services.msc`)
2. Rename `.bak` files back to `.exe`
3. Remove firewall rules
4. Reset registry values to `1`
5. Re-enable scheduled tasks

A revert script can be created upon request.

## 🛡️ Privacy Benefits

- **Zero telemetry data** sent to Microsoft
- **Reduced CPU usage** from background processes
- **Less disk I/O** from diagnostic logging
- **Improved privacy** and control over your system

## 📝 Technical Details

### Registry Modifications
```
HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection
  - AllowTelemetry = 0
  - MaxTelemetryAllowed = 0

HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat
  - AITEnable = 0
  - DisableUAR = 1
```

### Services Modified
All targeted services are set to:
- **Status:** Stopped
- **Startup Type:** Disabled

### File Operations
Files are renamed (not deleted) to allow recovery if needed:
- Original: `C:\Windows\System32\CompatTelRunner.exe`
- Renamed: `C:\Windows\System32\CompatTelRunner.exe.bak`

## 🤝 Contributing

Feel free to submit issues or pull requests to improve this tool.

## ⚖️ License

MIT License - Use at your own risk

## ⚠️ Disclaimer

This script modifies system settings and disables Windows services. While thoroughly tested, use at your own discretion. The author is not responsible for any issues that may arise. Always create a system restore point before running system modification scripts.

## 📞 Support

If you encounter issues:
1. Ensure you're running as Administrator
2. Check Windows Event Viewer for errors
3. Verify PowerShell version: `$PSVersionTable.PSVersion`
4. Create a system restore point and try again

## 🌟 Credits

Created to combat the persistent CompatTelRunner process and reclaim system resources from unnecessary telemetry collection.

---

**Made with ❤️ for privacy-conscious Windows users**
