# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    Flushes DNS and cycles active non-virtual network adapters (with optional -FullReset).
.PARAMETER FullReset
    Also runs netsh winsock reset and netsh int ip reset (requires a reboot afterward).
#>
[CmdletBinding()]
param(
    [switch]$FullReset
)

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
if (-not $isAdmin) {
    Write-Error 'Administrator privileges are required. Re-run PowerShell as Administrator.'
    exit 1
}

Write-Host 'Flushing DNS resolver cache...' -ForegroundColor Cyan
& ipconfig /flushdns | Out-Host

Write-Host 'Restarting active physical network adapters...' -ForegroundColor Cyan
$adapters = @(Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' })
if ($adapters.Count -eq 0) {
    Write-Warning 'No active physical network adapters found.'
} else {
    foreach ($adapter in $adapters) {
        Write-Host "  Cycling $($adapter.Name) ($($adapter.InterfaceDescription))..."
        try {
            Restart-NetAdapter -Name $adapter.Name -Confirm:$false -ErrorAction Stop
        } catch {
            Write-Warning "Failed to restart $($adapter.Name): $($_.Exception.Message)"
        }
    }
    Write-Host "Processed $($adapters.Count) adapter(s)." -ForegroundColor Green
}

if ($FullReset) {
    Write-Host "`nRunning full Winsock & IP stack reset..." -ForegroundColor Yellow
    & netsh winsock reset | Out-Host
    & netsh int ip reset | Out-Host
    Write-Warning 'Full network stack reset complete. A Windows reboot is required to finalize these changes.'
}
