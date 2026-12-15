[← Back to `my-gists` Index](../README.md)

# Windows Maintenance Scripts (PowerShell 5.1+)

Four lightweight, hardened PowerShell 5.1 scripts replacing brittle `.bat`/`.cmd` and deprecated WMI command-line legacy helpers.

---

## Script Overview

| Script | Purpose | Admin Required? | Key Flags / Defaults |
| :--- | :--- | :--- | :--- |
| [`system-restore-point.ps1`](../scripts/system-restore-point.ps1) | Enable System Restore on `%SystemDrive%`, create a checkpoint, and show the last 5 restore points | **Yes** | `-Description "..."` *(defaults to `Manual Checkpoint YYYY-MM-DD HH:mm`)* |
| [`bsod-power-report.ps1`](../scripts/bsod-power-report.ps1) | Export Sleep, Wake, Clean Shutdown/Restart (`1074` split), Unexpected Shutdown (`41`), and BSOD (`1001`) events | **No** *(warns gracefully if a log denies access)* | `-Days 30` (`0` = all), `-OutFile` *(default: `Desktop\power-bsod-report.txt`)* |
| [`network-refresh.ps1`](../scripts/network-refresh.ps1) | Flush DNS cache and cycle active non-virtual adapters via `Restart-NetAdapter` | **Yes** | `-FullReset` *(also runs `netsh winsock/ip reset`; requires reboot)* |
| [`boot-bios.ps1`](../scripts/boot-bios.ps1) | Prompt for exact `YES` confirmation, verify UEFI, and reboot straight into UEFI/BIOS | **Auto-elevates** *(prompts UAC if non-admin)* | None *(interactive `YES` guard)* |

---

## Download & Prerequisites

Windows PowerShell 5.1+ is built into Windows. Clone this repo or download all four scripts into your current folder:

<details>
<summary>One-Command Download (PowerShell 5.1+)</summary>

```powershell
$base = 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts'
foreach ($f in @('system-restore-point.ps1', 'bsod-power-report.ps1', 'network-refresh.ps1', 'boot-bios.ps1')) {
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$f" -OutFile $f
}
```

</details>

<details>
<summary>How to open PowerShell as Administrator</summary>

Press `Win + X` → **Terminal (Admin)** (or press `Win`, type `PowerShell`, right-click **Windows PowerShell**, and click **Run as administrator**).

</details>

---

## Quick Usage

Run scripts from the folder containing them (or prepend `.\scripts\` if running from the `my-gists` repo root):

### Read-Only Diagnostics (No Admin Needed)

<!-- copy: lines -->
```powershell
powershell -ExecutionPolicy Bypass -File .\bsod-power-report.ps1
powershell -ExecutionPolicy Bypass -File .\bsod-power-report.ps1 -Days 0 -OutFile .\full-power-log.txt
```

### Everyday Admin Maintenance (Run in Admin PowerShell)

Create a System Restore Point:
<!-- inputs: DESC="Restore point label|Before GPU Driver Update" -->
```powershell
powershell -ExecutionPolicy Bypass -File .\system-restore-point.ps1 -Description "<DESC>"
```

Flush DNS and cycle active non-virtual network adapters:
```powershell
powershell -ExecutionPolicy Bypass -File .\network-refresh.ps1
```

### High-Impact / Reboot Commands

> [!CAUTION]
> Both commands below either require a reboot or immediately restart your PC into UEFI/BIOS firmware settings.

Deep Winsock + TCP/IP stack reset (Admin PowerShell, requires reboot afterward):
```powershell
powershell -ExecutionPolicy Bypass -File .\network-refresh.ps1 -FullReset
```

Reboot straight into UEFI/BIOS firmware settings (auto-elevates; prompts for exact uppercase `YES`):
```powershell
powershell -ExecutionPolicy Bypass -File .\boot-bios.ps1
```

---

## Notes & Safeguards

* **24-hour Restore Point throttle:** Windows skips creating a new restore point if one was created within the last 1,440 minutes (`SystemRestorePointCreationFrequency`). `system-restore-point.ps1` catches and surfaces this clearly instead of failing silently.
* **No duplicate `1074` counts:** `bsod-power-report.ps1` separates `User32` event `1074` into **Clean Restart** vs **Clean Shutdown** using event properties (`Properties[4]`) with message regex fallback.
* **Modern adapter cycling:** `network-refresh.ps1` uses `Get-NetAdapter` / `Restart-NetAdapter`, keeping it compatible with Windows 11 24H2+ where legacy WMI CLI tools are removed.
