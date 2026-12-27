# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    [Archived / Unmaintained] Safely reverses valorant-permablock.ps1 without clobbering unrelated hosts or firewall rules.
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
$knownRiotDomainPattern = '(?i)\b([a-z0-9-]+\.)*(riotgames\.com|riotcdn\.net|playvalorant\.com|pvp\.net)\b'

if (Test-Path -LiteralPath $hostsPath) {
    $hostsItem = Get-Item -LiteralPath $hostsPath -Force
    if ($hostsItem.IsReadOnly) {
        $hostsItem.IsReadOnly = $false
    }

    $existingLines = [System.IO.File]::ReadAllLines($hostsPath)
    $cleanedLines = New-Object System.Collections.Generic.List[string]
    $insideBlock = $false

    foreach ($line in $existingLines) {
        $trimmed = $line.Trim()
        if ($trimmed -eq $beginMarker) {
            $insideBlock = $true
            continue
        }
        if ($trimmed -eq $endMarker) {
            $insideBlock = $false
            continue
        }
        if ($insideBlock) {
            continue
        }
        if ($trimmed -notmatch '^#' -and $trimmed -match $knownRiotDomainPattern) {
            continue
        }
        $cleanedLines.Add($line)
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllLines($hostsPath, $cleanedLines.ToArray(), $utf8NoBom)
    Write-Host 'Removed Riot/Valorant entries from hosts while preserving all other entries.' -ForegroundColor Green
} else {
    Write-Warning "Hosts file not found at $hostsPath."
}

$ruleFilters = @(
    'Block_VALORANT_*',
    'Block_RiotClientServices*',
    'Block_RiotVanguard_*'
)
$removedCount = 0
foreach ($pattern in $ruleFilters) {
    $rules = @(Get-NetFirewallRule -DisplayName $pattern -ErrorAction SilentlyContinue)
    foreach ($rule in $rules) {
        Remove-NetFirewallRule -Name $rule.Name -ErrorAction SilentlyContinue
        $removedCount++
    }
}
Write-Host "Removed $removedCount scoped Riot/Valorant/Vanguard firewall rule(s)." -ForegroundColor Green

$taskName = 'RiotBlock_CleanupDownloads'
if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Removed scheduled task '$taskName'." -ForegroundColor Green
}

$helperDir = Join-Path $env:ProgramData 'RiotBlock'
$cleanupScriptPath = Join-Path $helperDir 'cleanup-downloads.ps1'
if (Test-Path -LiteralPath $cleanupScriptPath) {
    Remove-Item -LiteralPath $cleanupScriptPath -Force -ErrorAction SilentlyContinue
}
if ((Test-Path -LiteralPath $helperDir) -and -not (Get-ChildItem -LiteralPath $helperDir -Force -ErrorAction SilentlyContinue)) {
    Remove-Item -LiteralPath $helperDir -Force -ErrorAction SilentlyContinue
}
