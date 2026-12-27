# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    gd - Stop, start, and inspect Google Drive for Desktop with zero-Admin auto-resume (PS 5.1+).
.DESCRIPTION
    Cleanly quits Google Drive for Desktop (--quit with optional -Force fallback), arms a
    per-user zero-Admin Task Scheduler one-shot timer (GD_AutoResume, default 2h) via headless
    conhost.exe, resumes quietly to the tray (--startup_mode), and displays status including
    version, PID count, uptime, armed timer, and Task Manager StartupApproved boot state.
.PARAMETER RawArgs
    Positional action (status, off, on, help) plus optional duration for off (e.g. 45, 2h, 1.5h, 1h30m, 0).
.PARAMETER NoTimer
    With 'off', clear any armed GD_AutoResume task and keep Drive stopped until 'gd on' or reboot.
.PARAMETER Force
    With 'off', force-terminate GoogleDriveFS.exe if graceful --quit exceeds 15 seconds.
.PARAMETER Resume
    Silent internal entrypoint invoked by GD_AutoResume to relaunch Drive and clean up the task.
.PARAMETER Help
    Display the TrueColor rounded-box cheat sheet and usage examples (alias: -h).
.EXAMPLE
    gd
.EXAMPLE
    gd off
.EXAMPLE
    gd off 1h30m
.EXAMPLE
    gd off -NoTimer
.EXAMPLE
    gd on
#>
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$RawArgs,

    [switch]$NoTimer,
    [switch]$Force,
    [switch]$Resume,

    [Alias('h')]
    [switch]$Help
)

$origOutEnc = [Console]::OutputEncoding
$origInEnc  = [Console]::InputEncoding
$script:Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
try {
    [Console]::OutputEncoding = $script:Utf8NoBom
    [Console]::InputEncoding  = $script:Utf8NoBom
} catch {}

$script:ExitCode = 0
$script:UseColor = $false
try {
    if ($Host.UI.SupportsVirtualTerminal) { $script:UseColor = $true }
    elseif ($env:WT_SESSION -or $env:TERM_PROGRAM) { $script:UseColor = $true }
} catch {}
$script:Esc = [char]27

$script:TaskName       = 'GD_AutoResume'
$script:DefaultMinutes = 120
$script:MaxMinutes     = 10080
$script:QuitTimeoutMs  = 15000
$script:ForceTimeoutMs = 5000
$script:StartTimeoutMs = 8000
$script:UninstallKey   = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{6BBAE539-2232-434A-A4E5-9A33560C6283}'

$script:Sym = @{
    Dot   = [char]0x25CF
    Check = [char]0x2713
    Cross = [char]0x2717
    Arrow = [char]0x2192
    Mid   = [char]0x00B7
    TL    = [char]0x256D
    TR    = [char]0x256E
    BL    = [char]0x2570
    BR    = [char]0x256F
    H     = [char]0x2500
    V     = [char]0x2502
    Em    = [char]0x2014
}

$script:Pal = @{
    Cyan   = '38;2;56;189;248'
    Violet = '38;2;167;139;250'
    Green  = '38;2;74;222;128'
    Amber  = '38;2;251;191;36'
    Red    = '38;2;248;113;113'
    Muted  = '38;2;148;163;184'
    Bold   = '1;38;2;248;250;252'
    Dim    = '2'
}

function C {
    param([string]$Style, [string]$Text)
    if (-not $script:UseColor -or [string]::IsNullOrEmpty($Text)) { return $Text }
    return "$($script:Esc)[${Style}m$Text$($script:Esc)[0m"
}

function Show-BoxHeader {
    param(
        [string]$Title,
        [string]$BorderStyle = $script:Pal.Cyan,
        [int]$Width = 74
    )
    $S = $script:Sym
    $horiz = [string]::new($S.H, $Width)
    $hdr = "  $Title"
    if ($hdr.Length -gt $Width) { $hdr = $hdr.Substring(0, $Width - 3) + '...' }
    Write-Host ''
    Write-Host (C $BorderStyle ("  $($S.TL)$horiz$($S.TR)"))
    Write-Host ((C $BorderStyle "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($Width)) + (C $BorderStyle $S.V))
    Write-Host (C $BorderStyle ("  $($S.BL)$horiz$($S.BR)"))
}

function Write-StatusRow {
    param(
        [string]$Label,
        [string]$Value,
        [int]$LabelWidth = 14
    )
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted $Label.PadRight($LabelWidth)), $Value)
}

function Format-SpanCompact {
    param([TimeSpan]$Span)
    if ($Span.TotalSeconds -lt 0) { $Span = [TimeSpan]::Zero }
    $totalSec = [int][Math]::Floor($Span.TotalSeconds)
    if ($totalSec -lt 60) {
        return ("{0}s" -f $totalSec)
    }
    $days = [int][Math]::Floor($Span.TotalDays)
    $hrs  = $Span.Hours
    $mins = $Span.Minutes
    if ($days -gt 0) {
        if ($hrs -gt 0) { return ("{0}d {1}h {2}m" -f $days, $hrs, $mins) }
        return ("{0}d {1}m" -f $days, $mins)
    }
    $totalHrs = [int][Math]::Floor($Span.TotalHours)
    if ($totalHrs -gt 0) {
        if ($mins -gt 0) { return ("{0}h {1}m" -f $totalHrs, $mins) }
        return ("{0}h" -f $totalHrs)
    }
    return ("{0}m" -f $mins)
}

function Format-MinutesLabel {
    param([int]$Minutes)
    if ($Minutes -le 0) { return '0m' }
    $h = [int][Math]::Floor($Minutes / 60)
    $m = $Minutes % 60
    if ($h -gt 0 -and $m -gt 0) { return ("{0}h {1}m" -f $h, $m) }
    if ($h -gt 0) { return ("{0}h" -f $h) }
    return ("{0}m" -f $m)
}

function Get-ExeVersionString {
    param([string]$ExePath)
    if ([string]::IsNullOrWhiteSpace($ExePath)) { return '' }
    try {
        if (Test-Path -LiteralPath $ExePath -PathType Leaf) {
            $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($ExePath)
            if (-not [string]::IsNullOrWhiteSpace($vi.ProductVersion)) { return $vi.ProductVersion.Trim() }
            if (-not [string]::IsNullOrWhiteSpace($vi.FileVersion)) { return $vi.FileVersion.Trim() }
        }
    } catch {}
    try {
        $parentName = Split-Path -Leaf (Split-Path -Parent $ExePath)
        if ($parentName -match '^\d+(\.\d+)+$') { return $parentName }
    } catch {}
    return ''
}

function Find-NewestVersionedExe {
    param([string]$BaseDir)
    if ([string]::IsNullOrWhiteSpace($BaseDir) -or -not (Test-Path -LiteralPath $BaseDir -PathType Container)) {
        return $null
    }

    $directExe = Join-Path $BaseDir 'GoogleDriveFS.exe'
    $candidates = @()
    try {
        $dirs = Get-ChildItem -LiteralPath $BaseDir -Directory -ErrorAction SilentlyContinue
        foreach ($d in $dirs) {
            if ($d.Name -match '^\d+(\.\d+)+$') {
                $parsed = $null
                if ([version]::TryParse($d.Name, [ref]$parsed)) {
                    $exe = Join-Path $d.FullName 'GoogleDriveFS.exe'
                    if (Test-Path -LiteralPath $exe -PathType Leaf) {
                        $candidates += [pscustomobject]@{
                            Version = $parsed
                            Path    = $exe
                        }
                    }
                }
            }
        }
    } catch {}

    if ($candidates.Count -gt 0) {
        $best = $candidates | Sort-Object -Property Version -Descending | Select-Object -First 1
        return [pscustomobject]@{
            Path    = $best.Path
            Kind    = 'exe'
            Source  = 'version-scan'
            Version = $best.Version.ToString()
        }
    }

    if (Test-Path -LiteralPath $directExe -PathType Leaf) {
        return [pscustomobject]@{
            Path    = $directExe
            Kind    = 'exe'
            Source  = 'direct'
            Version = (Get-ExeVersionString -ExePath $directExe)
        }
    }

    $batPath = Join-Path $BaseDir 'launch.bat'
    if (Test-Path -LiteralPath $batPath -PathType Leaf) {
        return [pscustomobject]@{
            Path    = $batPath
            Kind    = 'bat'
            Source  = 'launch.bat'
            Version = ''
        }
    }

    return $null
}

function Resolve-GoogleDriveExe {
    if (-not [string]::IsNullOrWhiteSpace($env:GDRIVE_DIR)) {
        $custom = $env:GDRIVE_DIR.Trim().Trim('"')
        if (Test-Path -LiteralPath $custom -PathType Leaf) {
            $leaf = Split-Path -Leaf $custom
            if ($leaf -ieq 'GoogleDriveFS.exe') {
                return [pscustomobject]@{
                    Path    = $custom
                    Kind    = 'exe'
                    Source  = 'GDRIVE_DIR'
                    Version = (Get-ExeVersionString -ExePath $custom)
                }
            }
            if ($leaf -ieq 'launch.bat') {
                return [pscustomobject]@{
                    Path    = $custom
                    Kind    = 'bat'
                    Source  = 'GDRIVE_DIR'
                    Version = ''
                }
            }
        }
        $foundCustom = Find-NewestVersionedExe -BaseDir $custom
        if ($null -ne $foundCustom) {
            $foundCustom.Source = 'GDRIVE_DIR'
            return $foundCustom
        }
        return $null
    }

    try {
        $reg = Get-ItemProperty -LiteralPath $script:UninstallKey -Name 'InstallLocation' -ErrorAction SilentlyContinue
        if ($reg -and -not [string]::IsNullOrWhiteSpace([string]$reg.InstallLocation)) {
            $loc = ([string]$reg.InstallLocation).Trim().Trim('"')
            if ($loc -match 'GoogleDriveFS\.exe$' -and (Test-Path -LiteralPath $loc -PathType Leaf)) {
                return [pscustomobject]@{
                    Path    = $loc
                    Kind    = 'exe'
                    Source  = 'registry'
                    Version = (Get-ExeVersionString -ExePath $loc)
                }
            }
            if (Test-Path -LiteralPath $loc -PathType Container) {
                $fromRegDir = Find-NewestVersionedExe -BaseDir $loc
                if ($null -ne $fromRegDir) {
                    $fromRegDir.Source = 'registry'
                    return $fromRegDir
                }
            }
        }
    } catch {}

    if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
        $defaultDir = Join-Path $env:ProgramFiles 'Google\Drive File Stream'
        return (Find-NewestVersionedExe -BaseDir $defaultDir)
    }

    return $null
}

function Get-DriveProcessInfo {
    $procs = @(Get-Process -Name 'GoogleDriveFS' -ErrorAction SilentlyContinue)
    if ($procs.Count -eq 0) {
        return [pscustomobject]@{
            Running   = $false
            Count     = 0
            StartTime = $null
            ExePath   = ''
            Version   = ''
        }
    }

    $earliest = $null
    $exePath  = ''
    $version  = ''
    foreach ($p in $procs) {
        try {
            $st = $p.StartTime
            if ($null -ne $st -and ($null -eq $earliest -or $st -lt $earliest)) {
                $earliest = $st
            }
        } catch {}
        if ([string]::IsNullOrWhiteSpace($exePath)) {
            try {
                if (-not [string]::IsNullOrWhiteSpace($p.Path)) {
                    $exePath = $p.Path
                }
            } catch {}
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($exePath)) {
        $version = Get-ExeVersionString -ExePath $exePath
    }

    return [pscustomobject]@{
        Running   = $true
        Count     = $procs.Count
        StartTime = $earliest
        ExePath   = $exePath
        Version   = $version
    }
}

function Get-StartupApprovedState {
    param(
        [string]$ApprovedKey,
        [string]$ValueName
    )
    if ([string]::IsNullOrWhiteSpace($ApprovedKey) -or -not (Test-Path -LiteralPath $ApprovedKey)) {
        return [pscustomobject]@{ Known = $false; Enabled = $true; ByteHex = '' }
    }
    try {
        $keyItem = Get-Item -LiteralPath $ApprovedKey -ErrorAction SilentlyContinue
        if ($null -eq $keyItem) {
            return [pscustomobject]@{ Known = $false; Enabled = $true; ByteHex = '' }
        }
        $bytes = $keyItem.GetValue($ValueName, $null)
        if ($bytes -is [byte[]] -and $bytes.Length -ge 1) {
            $b = [int]$bytes[0]
            $hex = ('0x{0:X2}' -f $b)
            if ($b -eq 0x02 -or $b -eq 0x06) {
                return [pscustomobject]@{ Known = $true; Enabled = $true; ByteHex = $hex }
            }
            if ($b -eq 0x03 -or $b -eq 0x07) {
                return [pscustomobject]@{ Known = $true; Enabled = $false; ByteHex = $hex }
            }
            return [pscustomobject]@{ Known = $true; Enabled = $null; ByteHex = $hex }
        }
    } catch {}
    return [pscustomobject]@{ Known = $false; Enabled = $true; ByteHex = '' }
}

function Get-BootAutoStartInfo {
    $runChecks = @(
        @{ Run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run';             Approved = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';   Label = 'HKCU Run' },
        @{ Run = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run';             Approved = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';   Label = 'HKLM Run' },
        @{ Run = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; Label = 'HKLM Run32' }
    )

    foreach ($rc in $runChecks) {
        if (-not (Test-Path -LiteralPath $rc.Run)) { continue }
        try {
            $props = Get-ItemProperty -LiteralPath $rc.Run -ErrorAction Stop
            foreach ($prop in $props.PSObject.Properties) {
                if ($prop.Name -match '^PS(Path|ParentPath|ChildName|Drive|Provider)$') { continue }
                $val = [string]$prop.Value
                if (($prop.Name -ieq 'GoogleDriveFS') -or ($val -match 'GoogleDriveFS\.exe|Drive File Stream')) {
                    $app = Get-StartupApprovedState -ApprovedKey $rc.Approved -ValueName $prop.Name
                    if ($app.Enabled -eq $true) {
                        return [pscustomobject]@{
                            State  = 'enabled'
                            Detail = "$($rc.Label)"
                        }
                    }
                    if ($app.Enabled -eq $false) {
                        return [pscustomobject]@{
                            State  = 'disabled'
                            Detail = "disabled in Task Manager ($($rc.Label))"
                        }
                    }
                    return [pscustomobject]@{
                        State  = 'unknown'
                        Detail = "$($rc.Label), StartupApproved=$($app.ByteHex)"
                    }
                }
            }
        } catch {}
    }

    $folders = @(
        @{ Dir = [Environment]::GetFolderPath('Startup');       Approved = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Label = 'Startup folder' },
        @{ Dir = [Environment]::GetFolderPath('CommonStartup'); Approved = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'; Label = 'All Users Startup' }
    )
    $wsh = $null
    try {
        foreach ($f in $folders) {
            if ([string]::IsNullOrWhiteSpace($f.Dir) -or -not (Test-Path -LiteralPath $f.Dir -PathType Container)) { continue }
            $items = @(Get-ChildItem -LiteralPath $f.Dir -File -ErrorAction SilentlyContinue)
            foreach ($item in $items) {
                $isMatch = $false
                if ($item.Extension -ieq '.lnk') {
                    try {
                        if ($null -eq $wsh) { $wsh = New-Object -ComObject WScript.Shell }
                        $sc = $wsh.CreateShortcut($item.FullName)
                        if (([string]$sc.TargetPath) -match 'GoogleDriveFS\.exe|Drive File Stream') {
                            $isMatch = $true
                        }
                    } catch {}
                } elseif ($item.Extension -match '^\.(bat|cmd)$' -and $item.Name -match 'Google\s*Drive|Drive\s*File\s*Stream') {
                    $isMatch = $true
                }
                if ($isMatch) {
                    $app = Get-StartupApprovedState -ApprovedKey $f.Approved -ValueName $item.Name
                    if ($app.Enabled -eq $true) {
                        return [pscustomobject]@{ State = 'enabled'; Detail = "$($f.Label): $($item.Name)" }
                    }
                    if ($app.Enabled -eq $false) {
                        return [pscustomobject]@{ State = 'disabled'; Detail = "disabled in Task Manager ($($f.Label))" }
                    }
                    return [pscustomobject]@{ State = 'unknown'; Detail = "$($f.Label), StartupApproved=$($app.ByteHex)" }
                }
            }
        }
    } finally {
        if ($null -ne $wsh) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($wsh) } catch {}
        }
    }

    return [pscustomobject]@{
        State  = 'disabled'
        Detail = 'not set in Run or Startup'
    }
}

function Get-AutoResumeTaskInfo {
    $task = Get-ScheduledTask -TaskName $script:TaskName -ErrorAction SilentlyContinue
    if ($null -eq $task) {
        return [pscustomobject]@{
            Armed   = $false
            State   = ''
            FireAt  = $null
            Overdue = $false
        }
    }

    $fireAt = $null
    try {
        foreach ($trig in @($task.Triggers)) {
            if (-not [string]::IsNullOrWhiteSpace([string]$trig.StartBoundary)) {
                $parsed = [DateTime]::MinValue
                if ([DateTime]::TryParse([string]$trig.StartBoundary, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::RoundtripKind, [ref]$parsed)) {
                    $fireAt = if ($parsed.Kind -eq [DateTimeKind]::Utc) { $parsed.ToLocalTime() } else { $parsed }
                    break
                }
            }
        }
    } catch {}

    if ($null -eq $fireAt) {
        try {
            $tInfo = Get-ScheduledTaskInfo -TaskName $script:TaskName -ErrorAction SilentlyContinue
            if ($tInfo -and $tInfo.NextRunTime -and $tInfo.NextRunTime.Year -ge 2000) {
                $fireAt = $tInfo.NextRunTime
            }
        } catch {}
    }

    $overdue = ($null -ne $fireAt -and $fireAt -lt (Get-Date))
    return [pscustomobject]@{
        Armed   = $true
        State   = [string]$task.State
        FireAt  = $fireAt
        Overdue = $overdue
    }
}

function ConvertTo-PauseMinutes {
    param([string]$InputText)
    $raw = if ($null -eq $InputText) { '' } else { $InputText.Trim() }
    $inv = [System.Globalization.CultureInfo]::InvariantCulture

    if ([string]::IsNullOrEmpty($raw)) {
        return [pscustomobject]@{ Ok = $false; Minutes = 0; Error = 'Duration cannot be empty.' }
    }
    if ($raw -match '^-\d') {
        return [pscustomobject]@{ Ok = $false; Minutes = 0; Error = "Duration cannot be negative ('$raw')." }
    } elseif ($raw.StartsWith('-')) {
        return [pscustomobject]@{ Ok = $false; Minutes = 0; Error = "Unrecognized flag '$raw'. Valid flags for 'gd off': -NoTimer, -Force." }
    }

    $totalMin = 0.0
    if ($raw -match '^(\d+(?:\.\d+)?)$') {
        $totalMin = [double]::Parse($Matches[1], $inv)
    } elseif ($raw -imatch '^(\d+(?:\.\d+)?)m$') {
        $totalMin = [double]::Parse($Matches[1], $inv)
    } elseif ($raw -imatch '^(\d+(?:\.\d+)?)h$') {
        $totalMin = [double]::Parse($Matches[1], $inv) * 60.0
    } elseif ($raw -imatch '^(\d+)h(\d+)m$') {
        $h = [double]::Parse($Matches[1], $inv)
        $m = [double]::Parse($Matches[2], $inv)
        $totalMin = ($h * 60.0) + $m
    } else {
        return [pscustomobject]@{
            Ok      = $false
            Minutes = 0
            Error   = "Invalid duration '$raw'. Use e.g. 45, 90m, 2h, 1.5h, 1h30m, or 0."
        }
    }

    if ($totalMin -eq 0.0) {
        return [pscustomobject]@{ Ok = $true; Minutes = 0; Error = '' }
    }
    if ($totalMin -lt 1.0) {
        return [pscustomobject]@{ Ok = $false; Minutes = 0; Error = "Positive duration must be at least 1m (got '$raw'). Use 0 or -NoTimer to skip timer." }
    }
    if ($totalMin -gt $script:MaxMinutes) {
        return [pscustomobject]@{
            Ok      = $false
            Minutes = 0
            Error   = "Duration '$raw' exceeds maximum 7d ($($script:MaxMinutes)m)."
        }
    }
    $rounded = [int][Math]::Round($totalMin)
    return [pscustomobject]@{ Ok = $true; Minutes = $rounded; Error = '' }
}

function Register-AutoResumeTask {
    param([int]$Minutes)
    $scriptPath = $PSCommandPath
    if ([string]::IsNullOrWhiteSpace($scriptPath) -or -not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
        throw 'Could not resolve path to gd.ps1.'
    }

    $fireAt = (Get-Date).AddMinutes($Minutes)
    $actionArgs = '--headless powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{0}" -Resume' -f $scriptPath
    $act  = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument $actionArgs
    $trig = New-ScheduledTaskTrigger -Once -At $fireAt
    $set  = New-ScheduledTaskSettingsSet -StartWhenAvailable `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -ExecutionTimeLimit (New-TimeSpan -Minutes 5) `
        -MultipleInstances IgnoreNew
    $userId = if ($env:USERDOMAIN) { "$env:USERDOMAIN\$env:USERNAME" } else { $env:USERNAME }
    $prin = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited

    Register-ScheduledTask -TaskName $script:TaskName -Action $act -Trigger $trig -Settings $set -Principal $prin `
        -Description 'GD auto-resume Google Drive for Desktop after pause timer' -Force | Out-Null

    return $fireAt
}

function Unregister-AutoResumeTask {
    $existing = Get-ScheduledTask -TaskName $script:TaskName -ErrorAction SilentlyContinue
    if ($null -eq $existing) { return $false }
    Unregister-ScheduledTask -TaskName $script:TaskName -Confirm:$false -ErrorAction Stop
    return $true
}

function Invoke-DriveQuitSignal {
    param([pscustomobject]$Target)
    $workDir = Split-Path -Parent $Target.Path
    if ($Target.Kind -eq 'bat') {
        $psi = [System.Diagnostics.ProcessStartInfo]::new('cmd.exe', ('/d /c ""' + $Target.Path + '" --quit >nul 2>&1"'))
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.WorkingDirectory = $workDir
        $psi.RedirectStandardInput = $true
        $p = [System.Diagnostics.Process]::Start($psi)
        try {
            try { $p.StandardInput.Close() } catch {}
            $null = $p.WaitForExit(4000)
        } finally {
            if ($null -ne $p) { $p.Dispose() }
        }
        return
    }

    $psi = [System.Diagnostics.ProcessStartInfo]::new($Target.Path, '--quit')
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.WorkingDirectory = $workDir
    $p = [System.Diagnostics.Process]::Start($psi)
    if ($null -ne $p) {
        try { $null = $p.WaitForExit(3000) } catch {}
        $p.Dispose()
    }
}

function Start-DriveDetached {
    param([pscustomobject]$Target)
    $workDir = Split-Path -Parent $Target.Path
    if ($Target.Kind -eq 'bat') {
        Start-Process -FilePath 'cmd.exe' `
            -ArgumentList ('/d /c ""' + $Target.Path + '" --startup_mode"') `
            -WorkingDirectory $workDir `
            -WindowStyle Hidden
        return
    }
    Start-Process -FilePath $Target.Path `
        -ArgumentList '--startup_mode' `
        -WorkingDirectory $workDir
}

function Wait-DriveState {
    param(
        [bool]$WantRunning,
        [int]$TimeoutMs
    )
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
        $alive = @(Get-Process -Name 'GoogleDriveFS' -ErrorAction SilentlyContinue).Count -gt 0
        if ($alive -eq $WantRunning) {
            $sw.Stop()
            return $true
        }
        Start-Sleep -Milliseconds 250
    }
    $sw.Stop()
    return (@(Get-Process -Name 'GoogleDriveFS' -ErrorAction SilentlyContinue).Count -gt 0) -eq $WantRunning
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    Show-BoxHeader -Title "GD  $($S.Mid)  Google Drive Pause & Auto-Resume" -BorderStyle $script:Pal.Cyan -Width 74
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'USAGE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd | gd status              '), 'Show process, auto-resume timer & boot status')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd off [duration] [flags]   '), 'Quit Drive cleanly & arm auto-resume (def: 2h)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd on                       '), 'Clear timer & launch Drive quietly to tray')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'COMMANDS & FLAGS'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green  'status            '), 'Process version/PIDs/uptime, timer & boot state')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber  'off [dur]         '), '45 (min), 90m, 2h, 1.5h, 1h30m, 0 (max 7d)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber  '-NoTimer          '), 'With off: clear timer (stay off until gd on)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Red    '-Force            '), 'With off: force-kill GoogleDriveFS after 15s')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green  'on                '), 'Clear GD_AutoResume & launch (--startup_mode)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted  '-Resume           '), 'Silent internal entrypoint for GD_AutoResume')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted  '-h, -Help, help   '), 'Show this command reference and cheat sheet')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'ENVIRONMENT'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet 'GDRIVE_DIR        '), 'Optional override for Drive File Stream dir/exe')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd                '), (C $script:Pal.Muted '# Inspect Drive status card'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd off            '), (C $script:Pal.Muted '# Pause Drive for 2h (auto-resumes silently)'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd off 1h30m      '), (C $script:Pal.Muted '# Pause Drive for 1h 30m'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd off -NoTimer   '), (C $script:Pal.Muted '# Stop until gd on or reboot'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'gd on             '), (C $script:Pal.Muted '# Resume now and clear armed timer'))
    Write-Host ''
}

function Show-StatusCard {
    $S = $script:Sym
    $proc   = Get-DriveProcessInfo
    $timer  = Get-AutoResumeTaskInfo
    $boot   = Get-BootAutoStartInfo
    $target = Resolve-GoogleDriveExe

    $border = if ($proc.Running) { $script:Pal.Green } elseif ($timer.Armed) { $script:Pal.Amber } else { $script:Pal.Cyan }
    Show-BoxHeader -Title "GD  $($S.Mid)  Google Drive for Desktop Status" -BorderStyle $border -Width 74
    Write-Host ''

    if ($proc.Running) {
        $ver = if ($proc.Version) { $proc.Version } elseif ($target -and $target.Version) { $target.Version } else { '' }
        $parts = @()
        if ($ver) { $parts += "v$ver" }
        $pidWord = if ($proc.Count -eq 1) { 'PID' } else { 'PIDs' }
        $parts += "$($proc.Count) $pidWord"
        if ($null -ne $proc.StartTime) {
            $up = Format-SpanCompact -Span ((Get-Date) - $proc.StartTime)
            $parts += "up $up"
        }
        $procVal = (C $script:Pal.Green "$($S.Dot) Running") + (C $script:Pal.Muted ("  (" + ($parts -join " $($S.Mid) ") + ")"))
    } else {
        $verSuffix = if ($target -and $target.Version) { "  (v$($target.Version) installed)" } elseif ($null -eq $target) { '  (install not found)' } else { '' }
        $procVal = (C $script:Pal.Muted "$($S.Dot) Stopped") + (C $script:Pal.Muted $verSuffix)
    }
    Write-StatusRow -Label 'Process' -Value $procVal -LabelWidth 15

    if ($timer.Armed) {
        if ($null -ne $timer.FireAt) {
            $hhmm = $timer.FireAt.ToString('HH:mm')
            $isDiffDay = ($timer.FireAt.Date -ne (Get-Date).Date)
            $when = if ($isDiffDay) { "$($timer.FireAt.ToString('dd-MM-yyyy')) $hhmm" } else { $hhmm }
            if ($timer.Overdue) {
                $timerVal = (C $script:Pal.Amber "$($S.Dot) Armed $($S.Arrow) $when") + (C $script:Pal.Amber ' (overdue, awaiting resume)')
            } else {
                $rem = Format-SpanCompact -Span ($timer.FireAt - (Get-Date))
                $timerVal = (C $script:Pal.Amber "$($S.Dot) Armed $($S.Arrow) $when") + (C $script:Pal.Muted " (in $rem)")
            }
        } else {
            $timerVal = (C $script:Pal.Amber "$($S.Dot) Armed") + (C $script:Pal.Muted " ($($timer.State))")
        }
    } else {
        $timerVal = C $script:Pal.Muted "$($S.Dot) None"
    }
    Write-StatusRow -Label 'Auto-resume' -Value $timerVal -LabelWidth 15

    if ($boot.State -eq 'enabled') {
        $bootVal = (C $script:Pal.Green "$($S.Dot) Enabled") + (C $script:Pal.Muted " ($($boot.Detail))")
    } elseif ($boot.State -eq 'disabled') {
        $bootVal = (C $script:Pal.Amber "$($S.Dot) Disabled") + (C $script:Pal.Muted " ($($boot.Detail))")
    } else {
        $bootVal = (C $script:Pal.Muted "$($S.Dot) Unknown") + (C $script:Pal.Muted " ($($boot.Detail))")
    }
    Write-StatusRow -Label 'Boot auto-start' -Value $bootVal -LabelWidth 15
    Write-Host ''
}

function Invoke-PauseDrive {
    param([string[]]$ActionArgs)
    $S = $script:Sym

    if ($ActionArgs.Count -gt 1) {
        $extra = $ActionArgs -join ' '
        Write-Host (C $script:Pal.Amber "  $($S.Dot) Too many arguments for 'gd off': $extra")
        Write-Host (C $script:Pal.Muted "  Hint: run 'gd off [duration] [-NoTimer] [-Force]' or 'gd -h'.")
        return 1
    }

    $minutes = $script:DefaultMinutes
    $hadDuration = ($ActionArgs.Count -eq 1)
    if ($hadDuration) {
        $parsed = ConvertTo-PauseMinutes -InputText $ActionArgs[0]
        if (-not $parsed.Ok) {
            Write-Host (C $script:Pal.Amber "  $($S.Dot) $($parsed.Error)")
            Write-Host (C $script:Pal.Muted "  Hint: examples $($S.Em) 'gd off', 'gd off 45', 'gd off 1.5h', 'gd off 1h30m', 'gd off -NoTimer'.")
            return 1
        }
        $minutes = $parsed.Minutes
    }

    $useNoTimer = ($NoTimer -or $minutes -eq 0)
    if ($NoTimer -and $hadDuration -and $minutes -gt 0) {
        Write-Host (C $script:Pal.Muted "  Note: -NoTimer overrides duration '$($ActionArgs[0])'.")
    }

    $proc = Get-DriveProcessInfo
    $alreadyStopped = (-not $proc.Running)
    $forceKilled = $false

    if ($proc.Running) {
        $target = $null
        if (-not [string]::IsNullOrWhiteSpace($proc.ExePath) -and (Test-Path -LiteralPath $proc.ExePath -PathType Leaf)) {
            $target = [pscustomobject]@{ Path = $proc.ExePath; Kind = 'exe'; Source = 'process'; Version = $proc.Version }
        } else {
            $target = Resolve-GoogleDriveExe
        }

        if ($null -ne $target) {
            try {
                Write-Host ("  {0} Sending graceful --quit to Google Drive..." -f (C $script:Pal.Cyan $S.Dot))
                Invoke-DriveQuitSignal -Target $target
                $stopped = Wait-DriveState -WantRunning $false -TimeoutMs $script:QuitTimeoutMs
            } catch {
                $stopped = $false
                Write-Host (C $script:Pal.Amber "  $($S.Dot) Failed to send --quit: $($_.Exception.Message)")
            }
        } else {
            $stopped = $false
            Write-Host (C $script:Pal.Amber "  $($S.Dot) Could not resolve GoogleDriveFS.exe path to send --quit.")
        }

        if (-not $stopped) {
            if (-not $Force) {
                $rem = @(Get-Process -Name 'GoogleDriveFS' -ErrorAction SilentlyContinue).Count
                Write-Host (C $script:Pal.Amber "  $($S.Dot) Google Drive is still running ($rem PID(s)) after 15s.")
                Write-Host (C $script:Pal.Muted "  Hint: wait for active sync to finish, or run 'gd off -Force' (auto-resume timer unchanged).")
                return 1
            }
            Write-Host (C $script:Pal.Amber "  $($S.Dot) Graceful quit timed out; forcing GoogleDriveFS exit (-Force)...")
            Stop-Process -Name 'GoogleDriveFS' -Force -ErrorAction SilentlyContinue
            if (-not (Wait-DriveState -WantRunning $false -TimeoutMs $script:ForceTimeoutMs)) {
                Write-Host (C $script:Pal.Red "  $($S.Cross) GoogleDriveFS did not exit even after -Force.")
                return 1
            }
            $forceKilled = $true
        }
    }

    if ($useNoTimer) {
        $cleared = $false
        try {
            $cleared = Unregister-AutoResumeTask
        } catch {
            Write-Host (C $script:Pal.Amber "  $($S.Dot) Warning: failed to remove $($script:TaskName): $($_.Exception.Message)")
        }

        Write-Host ''
        if ($alreadyStopped) {
            Write-Host ("  {0} Google Drive is already stopped." -f (C $script:Pal.Muted $S.Dot))
        } elseif ($forceKilled) {
            Write-Host ("  {0} Google Drive stopped (forced)." -f (C $script:Pal.Green $S.Check))
        } else {
            Write-Host ("  {0} Google Drive stopped cleanly." -f (C $script:Pal.Green $S.Check))
        }
        if ($cleared) {
            Write-Host ("  {0} Cleared existing {1} timer." -f (C $script:Pal.Muted $S.Mid), $script:TaskName)
        }
        Write-Host (C $script:Pal.Amber "  $($S.Dot) No auto-resume timer set $($S.Em) Drive stays off until 'gd on' or reboot.")
        Write-Host ''
        return 0
    }

    if ($null -eq (Resolve-GoogleDriveExe)) {
        Write-Host (C $script:Pal.Red "  $($S.Cross) GoogleDriveFS.exe not found; cannot arm $($script:TaskName).")
        Write-Host (C $script:Pal.Amber "  Hint: install Google Drive for Desktop or set GDRIVE_DIR to its folder.")
        return 1
    }

    try {
        $fireAt = Register-AutoResumeTask -Minutes $minutes
    } catch {
        Write-Host (C $script:Pal.Red "  $($S.Cross) Failed to register $($script:TaskName): $($_.Exception.Message)")
        Write-Host (C $script:Pal.Muted "  Hint: check Task Scheduler service availability and retry 'gd off'.")
        return 1
    }

    $durLabel = Format-MinutesLabel -Minutes $minutes
    $when = if ($fireAt.Date -ne (Get-Date).Date) { "$($fireAt.ToString('dd-MM-yyyy')) $($fireAt.ToString('HH:mm'))" } else { $fireAt.ToString('HH:mm') }

    Write-Host ''
    if ($alreadyStopped) {
        Write-Host ("  {0} Google Drive is already stopped." -f (C $script:Pal.Muted $S.Dot))
    } elseif ($forceKilled) {
        Write-Host ("  {0} Google Drive stopped (forced)." -f (C $script:Pal.Green $S.Check))
    } else {
        Write-Host ("  {0} Google Drive stopped cleanly." -f (C $script:Pal.Green $S.Check))
    }
    Write-Host ("  {0} Auto-resume armed {1} {2} (in {3})  {4}  {5}" -f (C $script:Pal.Amber $S.Dot), (C $script:Pal.Muted $S.Arrow), (C $script:Pal.Bold $when), $durLabel, (C $script:Pal.Muted $S.Mid), (C $script:Pal.Muted "task: $($script:TaskName)"))
    Write-Host ''
    return 0
}

function Invoke-StartDrive {
    $S = $script:Sym
    $cleared = $false
    try {
        $cleared = Unregister-AutoResumeTask
    } catch {
        Write-Host (C $script:Pal.Amber "  $($S.Dot) Warning: failed to remove $($script:TaskName): $($_.Exception.Message)")
    }

    $proc = Get-DriveProcessInfo
    if ($proc.Running) {
        Write-Host ''
        $msg = "Google Drive is already running."
        if ($cleared) { $msg += " Cleared $($script:TaskName) timer." }
        Write-Host ("  {0} {1}" -f (C $script:Pal.Green $S.Check), $msg)
        Show-StatusCard
        return 0
    }

    $target = Resolve-GoogleDriveExe
    if ($null -eq $target) {
        Write-Host (C $script:Pal.Red "  $($S.Cross) GoogleDriveFS.exe not found.")
        Write-Host (C $script:Pal.Amber "  Hint: install Google Drive for Desktop or set GDRIVE_DIR to its folder.")
        return 1
    }

    try {
        Start-DriveDetached -Target $target
    } catch {
        Write-Host (C $script:Pal.Red "  $($S.Cross) Failed to launch Google Drive: $($_.Exception.Message)")
        return 1
    }

    $started = Wait-DriveState -WantRunning $true -TimeoutMs $script:StartTimeoutMs
    if (-not $started) {
        Write-Host (C $script:Pal.Amber "  $($S.Dot) Launched $($target.Path), but GoogleDriveFS did not appear within 8s.")
        Write-Host (C $script:Pal.Muted "  Hint: check 'gd status' in a moment or inspect the system tray.")
        return 1
    }

    Write-Host ''
    $okMsg = 'Google Drive launched (--startup_mode).'
    if ($cleared) { $okMsg += " Cleared $($script:TaskName) timer." }
    Write-Host ("  {0} {1}" -f (C $script:Pal.Green $S.Check), $okMsg)
    Show-StatusCard
    return 0
}

function Invoke-ResumeSilent {
    $exitCode = 0
    try {
        $proc = Get-DriveProcessInfo
        if (-not $proc.Running) {
            $target = Resolve-GoogleDriveExe
            if ($null -ne $target) {
                Start-DriveDetached -Target $target
            } else {
                $exitCode = 1
            }
        }
    } catch {
        $exitCode = 1
    } finally {
        try { [void](Unregister-AutoResumeTask) } catch {}
    }
    return $exitCode
}

function Main {
    $tokens = @($RawArgs | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $helpTokens = @('--help', '-help', '/?', '-?', '/h', '-h', 'help')

    if ($Resume) {
        if ($Help -or $NoTimer -or $Force -or $tokens.Count -gt 0) {
            $script:ExitCode = 1
            return
        }
        $script:ExitCode = Invoke-ResumeSilent
        return
    }

    if ($Help -or ($tokens.Count -gt 0 -and $helpTokens -contains $tokens[0].ToLowerInvariant())) {
        Show-HelpCheatSheet
        return
    }

    $action = if ($tokens.Count -eq 0) { 'status' } else { $tokens[0].ToLowerInvariant() }
    $rest = if ($tokens.Count -gt 1) { @($tokens[1..($tokens.Count - 1)]) } else { @() }

    switch ($action) {
        'status' {
            if ($NoTimer -or $Force -or $rest.Count -gt 0) {
                Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Unexpected argument(s) for 'gd status'.")
                Write-Host (C $script:Pal.Muted "  Hint: run 'gd' or 'gd -h' for usage.")
                $script:ExitCode = 1
                return
            }
            Show-StatusCard
        }
        'off' {
            $script:ExitCode = Invoke-PauseDrive -ActionArgs $rest
        }
        'on' {
            if ($NoTimer -or $Force -or $rest.Count -gt 0) {
                Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Unexpected argument(s) for 'gd on'.")
                Write-Host (C $script:Pal.Muted "  Hint: run 'gd on' or 'gd -h' for usage.")
                $script:ExitCode = 1
                return
            }
            $script:ExitCode = Invoke-StartDrive
        }
        default {
            Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Unrecognized action '$($tokens[0])'.")
            Write-Host (C $script:Pal.Muted "  Hint: valid commands are status, off, on, help (run 'gd -h').")
            $script:ExitCode = 1
        }
    }
}

try {
    Main
} finally {
    try {
        [Console]::OutputEncoding = $origOutEnc
        [Console]::InputEncoding  = $origInEnc
    } catch {}
}
exit $script:ExitCode
