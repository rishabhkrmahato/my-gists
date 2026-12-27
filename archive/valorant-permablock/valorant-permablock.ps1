# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    [Archived / Unmaintained] Blocks Riot Client, Valorant, and Vanguard via hosts markers, scoped firewall rules, and a Downloads cleanup task.
#>
[CmdletBinding()]
param()

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
if (-not $isAdmin) {
    Write-Error 'Administrator privileges are required. Re-run PowerShell as Administrator.'
    exit 1
}

$hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$beginMarker = '# BEGIN RIOTBLOCK'
$endMarker = '# END RIOTBLOCK'

$riotDomains = @(
    'riotgames.com',
    'www.riotgames.com',
    'auth.riotgames.com',
    'entitlements.auth.riotgames.com',
    'clientconfig.rpg.riotgames.com',
    'playvalorant.com',
    'www.playvalorant.com',
    'valorant.secure.dyn.riotcdn.net',
    'riotcdn.net',
    'vanguard.riotgames.com',
    'lion.riotgames.com',
    'geo.ng.riotgames.com',
    'playerpreferences.riotgames.com'
)

if (Test-Path -LiteralPath $hostsPath) {
    $hostsItem = Get-Item -LiteralPath $hostsPath -Force
    if ($hostsItem.IsReadOnly) {
        $hostsItem.IsReadOnly = $false
    }
    $existingLines = [System.IO.File]::ReadAllLines($hostsPath)
} else {
    $existingLines = @()
}

$keptLines = New-Object System.Collections.Generic.List[string]
$insideBlock = $false
foreach ($line in $existingLines) {
    if ($line.Trim() -eq $beginMarker) {
        $insideBlock = $true
        continue
    }
    if ($line.Trim() -eq $endMarker) {
        $insideBlock = $false
        continue
    }
    if (-not $insideBlock) {
        $keptLines.Add($line)
    }
}

$keptLines.Add($beginMarker)
foreach ($domain in $riotDomains) {
    $keptLines.Add("0.0.0.0 $domain")
}
$keptLines.Add($endMarker)

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllLines($hostsPath, $keptLines.ToArray(), $utf8NoBom)
Write-Host "Updated hosts file with $beginMarker .. $endMarker (kept writable)." -ForegroundColor Green

$programTargets = @(
    @{ Prefix = 'Block_VALORANT_Main'; Path = (Join-Path $env:SystemDrive '\Riot Games\VALORANT\live\VALORANT.exe') },
    @{ Prefix = 'Block_VALORANT_Win64'; Path = (Join-Path $env:SystemDrive '\Riot Games\VALORANT\live\ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe') },
    @{ Prefix = 'Block_RiotClientServices'; Path = (Join-Path $env:SystemDrive '\Riot Games\Riot Client\RiotClientServices.exe') },
    @{ Prefix = 'Block_RiotVanguard_vgtray'; Path = (Join-Path $env:ProgramFiles 'Riot Vanguard\vgtray.exe') },
    @{ Prefix = 'Block_RiotVanguard_vgc'; Path = (Join-Path $env:ProgramFiles 'Riot Vanguard\vgc.exe') }
)

foreach ($target in $programTargets) {
    foreach ($dir in @('Outbound', 'Inbound')) {
        $ruleName = "$($target.Prefix)_$dir"
        Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
        New-NetFirewallRule -DisplayName $ruleName -Direction $dir -Action Block -Program $target.Path -Profile Any -Enabled True | Out-Null
    }
}
Write-Host 'Created scoped Riot/Valorant/Vanguard firewall rules.' -ForegroundColor Green

$userDownloads = Join-Path $env:USERPROFILE 'Downloads'
$escapedDownloads = $userDownloads -replace "'", "''"
$helperDir = Join-Path $env:ProgramData 'RiotBlock'
if (-not (Test-Path -LiteralPath $helperDir)) {
    New-Item -ItemType Directory -Path $helperDir -Force | Out-Null
}
$cleanupScriptPath = Join-Path $helperDir 'cleanup-downloads.ps1'

$cleanupScript = @"
# Baked invoking user's Downloads path (avoids SYSTEM resolving to systemprofile)
`$targetDir = '$escapedDownloads'
if (Test-Path -LiteralPath `$targetDir) {
    Get-ChildItem -LiteralPath `$targetDir -File -ErrorAction SilentlyContinue |
        Where-Object { `$_.Name -match '(?i)(Install VALORANT|Riot Client|RiotVanguard)' } |
        Remove-Item -Force -ErrorAction SilentlyContinue
}
"@
[System.IO.File]::WriteAllText($cleanupScriptPath, $cleanupScript, $utf8NoBom)

$taskName = 'RiotBlock_CleanupDownloads'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$cleanupScriptPath`""
$trigger = New-ScheduledTaskTrigger -AtLogOn
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Force | Out-Null
Write-Host "Registered scheduled task '$taskName' targeting '$userDownloads'." -ForegroundColor Green
