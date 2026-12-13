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

## Quick Usage

Run any script from Windows PowerShell (`powershell -ExecutionPolicy Bypass -File ...`):

```powershell
# 1. Create a manual System Restore Point (Admin PowerShell)
.\scripts\system-restore-point.ps1 -Description "Before GPU Driver Update"

# 2. Export a 30-day Power & BSOD report to your Desktop (no Admin needed)
.\scripts\bsod-power-report.ps1

# 3. Export all available logs to a custom path
.\scripts\bsod-power-report.ps1 -Days 0 -OutFile ".\full-power-log.txt"

# 4. Everyday DNS flush + active NIC restart (Admin PowerShell)
.\scripts\network-refresh.ps1

# 5. Deep Winsock + TCP/IP reset when everyday refresh isn't enough (Admin PowerShell)
.\scripts\network-refresh.ps1 -FullReset

# 6. Reboot into UEFI/BIOS firmware settings (requires typing exact uppercase YES)
.\scripts\boot-bios.ps1
```

---

## Notes & Safeguards

* **24-hour Restore Point throttle:** Windows skips creating a new restore point if one was created within the last 1,440 minutes (`SystemRestorePointCreationFrequency`). `system-restore-point.ps1` catches and surfaces this clearly instead of failing silently.
* **No duplicate `1074` counts:** `bsod-power-report.ps1` separates `User32` event `1074` into **Clean Restart** vs **Clean Shutdown** using event properties (`Properties[4]`) with message regex fallback.
* **Modern adapter cycling:** `network-refresh.ps1` uses `Get-NetAdapter` / `Restart-NetAdapter`, keeping it compatible with Windows 11 24H2+ where legacy WMI CLI tools are removed.
