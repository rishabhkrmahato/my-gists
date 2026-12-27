# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    Creates a Windows System Restore Point and displays the last 5 checkpoints.
.PARAMETER Description
    Optional custom description for the restore point.
#>
[CmdletBinding()]
param(
    [string]$Description = "Manual Checkpoint $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
)

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
if (-not $isAdmin) {
    Write-Error 'Administrator privileges are required. Re-run PowerShell as Administrator.'
    exit 1
}

if ([string]::IsNullOrWhiteSpace($Description)) {
    $Description = "Manual Checkpoint $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
}

$warnings = $null
try {
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
    Checkpoint-Computer -Description $Description -RestorePointType MODIFY_SETTINGS -WarningAction SilentlyContinue -WarningVariable warnings -ErrorAction Stop

    if ($warnings) {
        Write-Warning "Windows throttled or skipped the restore point (built-in 24-hour / 1440-minute limit): $warnings"
    } else {
        Write-Host "System Restore Point created: $Description" -ForegroundColor Green
    }
} catch {
    $msg = $_.Exception.Message
    if ($msg -match '1440|frequency|already been created') {
        Write-Warning "Restore point skipped by Windows' built-in 24-hour throttle. ($msg)"
    } else {
        Write-Error "Failed to create restore point: $msg"
        exit 1
    }
}

Write-Host "`nRecent Restore Points (Last 5):" -ForegroundColor Cyan
try {
    $points = Get-ComputerRestorePoint -ErrorAction Stop | Select-Object -Last 5 SequenceNumber,
        @{ Name = 'Created'; Expression = { $_.ConvertToDateTime($_.CreationTime).ToString('yyyy-MM-dd HH:mm') } },
        Description
    if ($points) {
        $points | Format-Table -AutoSize
    } else {
        Write-Host 'No restore points found.' -ForegroundColor Yellow
    }
} catch {
    Write-Warning "Could not list restore points: $($_.Exception.Message)"
}
