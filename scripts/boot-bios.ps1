# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    Prompts for explicit YES confirmation and reboots directly into UEFI/BIOS firmware settings.
#>
[CmdletBinding()]
param()

if (-not [string]::IsNullOrEmpty($env:firmware_type) -and $env:firmware_type -ne 'UEFI') {
    Write-Warning "Detected firmware type '$($env:firmware_type)' (not UEFI). Direct firmware reboot (/fw) requires UEFI."
    exit 1
}

$confirm = Read-Host 'Type YES to reboot directly into UEFI/BIOS now'
if ($confirm -cne 'YES') {
    Write-Host 'Aborted. System will not reboot.' -ForegroundColor Yellow
    exit 0
}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if ($isAdmin) {
    & shutdown.exe /r /fw /t 0
} else {
    try {
        Start-Process -FilePath 'shutdown.exe' -ArgumentList '/r /fw /t 0' -Verb RunAs -ErrorAction Stop
    } catch {
        Write-Warning 'Elevation canceled. System will not reboot.'
        exit 1
    }
}
