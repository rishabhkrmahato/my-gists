# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    Generates a concise report of Sleep, Wake, Clean Shutdown/Restart, Unexpected Shutdown, and BSOD events.
.PARAMETER Days
    Number of days to look back (default: 30; 0 = all available System logs).
.PARAMETER OutFile
    Output file path (default: Desktop\power-bsod-report.txt).
#>
[CmdletBinding()]
param(
    [ValidateRange(0, 36500)]
    [int]$Days = 30,

    [string]$OutFile = (Join-Path $env:USERPROFILE 'Desktop\power-bsod-report.txt')
)

$startTime = $null
if ($Days -gt 0) {
    $startTime = (Get-Date).AddDays(-$Days)
}

$readWarnings = New-Object System.Collections.Generic.List[string]

function Get-FilteredSystemEvents {
    param(
        [Parameter(Mandatory)][string]$ProviderName,
        [Parameter(Mandatory)][int]$EventId,
        [Nullable[datetime]]$Since,
        [switch]$IgnoreMissingProvider
    )

    $filter = @{
        LogName      = 'System'
        ProviderName = $ProviderName
        ID           = $EventId
    }
    if ($null -ne $Since) {
        $filter['StartTime'] = $Since
    }

    try {
        return @(Get-WinEvent -FilterHashtable $filter -ErrorAction Stop)
    } catch {
        $msg = $_.Exception.Message
        if ($msg -match 'No events were found') {
            return @()
        }
        if ($IgnoreMissingProvider -and $msg -match 'not an event provider|provider name|does not exist|not found') {
            return @()
        }
        if ($_.Exception -is [System.UnauthorizedAccessException] -or $msg -match 'Access is denied|unauthorized|privilege') {
            $readWarnings.Add("Access denied reading $ProviderName (ID $EventId). Run as Administrator if needed.")
            return @()
        }
        $readWarnings.Add("Could not query $ProviderName (ID $EventId): $msg")
        return @()
    }
}

$sleepEvents = Get-FilteredSystemEvents -ProviderName 'Microsoft-Windows-Kernel-Power' -EventId 42 -Since $startTime
$wakeEvents = Get-FilteredSystemEvents -ProviderName 'Microsoft-Windows-Power-Troubleshooter' -EventId 1 -Since $startTime
$user32Events = Get-FilteredSystemEvents -ProviderName 'User32' -EventId 1074 -Since $startTime
$unexpectedEvents = Get-FilteredSystemEvents -ProviderName 'Microsoft-Windows-Kernel-Power' -EventId 41 -Since $startTime

$bsodWer = Get-FilteredSystemEvents -ProviderName 'Microsoft-Windows-WER-SystemErrorReporting' -EventId 1001 -Since $startTime
$bsodBugCheck = Get-FilteredSystemEvents -ProviderName 'BugCheck' -EventId 1001 -Since $startTime -IgnoreMissingProvider
$bsodEvents = @($bsodWer + $bsodBugCheck | Sort-Object RecordId -Unique | Sort-Object TimeCreated -Descending)

$cleanRestarts = New-Object System.Collections.Generic.List[object]
$cleanShutdowns = New-Object System.Collections.Generic.List[object]

foreach ($ev in $user32Events) {
    $actionVal = ''
    if ($ev.Properties -and $ev.Properties.Count -gt 4 -and $null -ne $ev.Properties[4].Value) {
        $actionVal = ([string]$ev.Properties[4].Value).Trim()
    }

    if ($actionVal -match 'restart' -or ([string]::IsNullOrEmpty($actionVal) -and $ev.Message -match '\brestart\b')) {
        $cleanRestarts.Add($ev)
    } elseif ($actionVal -match 'power off|shutdown' -or ([string]::IsNullOrEmpty($actionVal) -and $ev.Message -match '\b(power off|shut\s*down)\b')) {
        $cleanShutdowns.Add($ev)
    } elseif ($ev.Message -match '\brestart\b') {
        $cleanRestarts.Add($ev)
    } else {
        $cleanShutdowns.Add($ev)
    }
}

function Append-EventSection {
    param(
        [System.Text.StringBuilder]$Builder,
        [string]$Title,
        [object[]]$Events
    )
    [void]$Builder.AppendLine("=== $Title ($($Events.Count)) ===")
    if ($Events.Count -eq 0) {
        [void]$Builder.AppendLine('  (none)')
        [void]$Builder.AppendLine('')
        return
    }
    foreach ($ev in ($Events | Sort-Object TimeCreated -Descending)) {
        $ts = $ev.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss')
        $firstLine = (($ev.Message -split "`r?`n")[0]).Trim()
        if ([string]::IsNullOrWhiteSpace($firstLine)) {
            $firstLine = '(no message)'
        }
        if ($firstLine.Length -gt 140) {
            $firstLine = $firstLine.Substring(0, 137) + '...'
        }
        [void]$Builder.AppendLine("  [$ts] ($($ev.ProviderName) / $($ev.Id)) $firstLine")
    }
    [void]$Builder.AppendLine('')
}

$scopeLabel = if ($Days -gt 0) { "Last $Days days (since $($startTime.ToString('yyyy-MM-dd HH:mm')))" } else { 'All available System logs' }

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('Windows Power & BSOD Event Report')
[void]$sb.AppendLine("Generated : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
[void]$sb.AppendLine("Scope     : $scopeLabel")
[void]$sb.AppendLine('------------------------------------------------------------')
[void]$sb.AppendLine("Sleep (Kernel-Power 42)            : $($sleepEvents.Count)")
[void]$sb.AppendLine("Wake (Power-Troubleshooter 1)      : $($wakeEvents.Count)")
[void]$sb.AppendLine("Clean Shutdown (User32 1074)       : $($cleanShutdowns.Count)")
[void]$sb.AppendLine("Clean Restart (User32 1074)        : $($cleanRestarts.Count)")
[void]$sb.AppendLine("Unexpected Shutdown (Kernel 41)    : $($unexpectedEvents.Count)")
[void]$sb.AppendLine("BSOD / BugCheck (1001)             : $($bsodEvents.Count)")
[void]$sb.AppendLine('')

if ($readWarnings.Count -gt 0) {
    [void]$sb.AppendLine('=== Warnings ===')
    foreach ($w in $readWarnings) {
        [void]$sb.AppendLine("  ! $w")
    }
    [void]$sb.AppendLine('')
}

Append-EventSection -Builder $sb -Title 'BSOD / BugCheck (1001)' -Events $bsodEvents
Append-EventSection -Builder $sb -Title 'Unexpected Shutdown (Kernel-Power 41)' -Events $unexpectedEvents
Append-EventSection -Builder $sb -Title 'Clean Shutdown (User32 1074)' -Events $cleanShutdowns.ToArray()
Append-EventSection -Builder $sb -Title 'Clean Restart (User32 1074)' -Events $cleanRestarts.ToArray()
Append-EventSection -Builder $sb -Title 'Wake (Power-Troubleshooter 1)' -Events $wakeEvents
Append-EventSection -Builder $sb -Title 'Sleep (Kernel-Power 42)' -Events $sleepEvents

$outDir = Split-Path -Path $OutFile -Parent
if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}
$resolvedOut = if ($outDir) {
    Join-Path (Resolve-Path -LiteralPath $outDir).Path (Split-Path -Path $OutFile -Leaf)
} else {
    Join-Path (Get-Location).Path $OutFile
}

[System.IO.File]::WriteAllText($resolvedOut, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))

Write-Host "`nPower & BSOD Summary ($scopeLabel)" -ForegroundColor Cyan
Write-Host ("  {0,-32} {1,5}" -f 'Sleep (Kernel-Power 42):', $sleepEvents.Count)
Write-Host ("  {0,-32} {1,5}" -f 'Wake (Power-Troubleshooter 1):', $wakeEvents.Count)
Write-Host ("  {0,-32} {1,5}" -f 'Clean Shutdown (User32 1074):', $cleanShutdowns.Count)
Write-Host ("  {0,-32} {1,5}" -f 'Clean Restart (User32 1074):', $cleanRestarts.Count)
Write-Host ("  {0,-32} {1,5}" -f 'Unexpected Shutdown (KP 41):', $unexpectedEvents.Count)
Write-Host ("  {0,-32} {1,5}" -f 'BSOD / BugCheck (1001):', $bsodEvents.Count)
foreach ($w in $readWarnings) {
    Write-Warning $w
}
Write-Host "`nReport saved to: $resolvedOut" -ForegroundColor Green
