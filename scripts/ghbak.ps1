# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    ghbak - Ultra 7-Zip backup (excludes top-level _diffs by default) & zero-Admin Smart Daily scheduler for Windows (PS 5.1+).
.DESCRIPTION
    Snapshots SourceDir (default: CTX_ROOT_DIR or %USERPROFILE%\Documents\GitHub) into a single
    Ultra LZMA2 7-Zip archive (default: Documents\BAK_Github.7z) excluding top-level _diffs by
    default (pass -IncludeDiffs to include), with CRC verification, atomic swap, single-instance
    mutex, and a per-user Scheduled Task engine.
.PARAMETER ExtraArgs
    Captures raw help tokens (--help, -help, /?, -?, /h) and rejects unknown flags.
.PARAMETER SourceDir
    Folder to snapshot (default: CTX_ROOT_DIR or $env:USERPROFILE\Documents\GitHub).
.PARAMETER OutDir
    Destination folder for the archive (default: GHBAK_OUT_DIR or $env:USERPROFILE\Documents).
.PARAMETER ArchiveName
    Archive filename placed inside OutDir (default: BAK_Github.7z).
.PARAMETER Status
    Show archive health, last Smart Daily run state, and GHBak_Daily task status.
.PARAMETER Test
    Verify integrity of the existing archive via 7z.exe t.
.PARAMETER Reveal
    Select the archive in File Explorer (standalone or with -Status / -Test; does not trigger a rebuild).
.PARAMETER Install
    Register zero-Admin per-user GHBak_Daily scheduled task via headless conhost.exe.
.PARAMETER Uninstall
    Remove the GHBak_Daily scheduled task if installed.
.PARAMETER Auto
    Run the Smart Daily gate sequence and log output to %LOCALAPPDATA%\ghbak\last.log.
.PARAMETER Force
    Allow atomic swap when 7z.exe returns exit code 1 (non-fatal locked-file warning).
.PARAMETER NoVerify
    Skip the 7z.exe t CRC verification pass before swapping.
.PARAMETER IncludeDiffs
    Include top-level _diffs inside SourceDir (excluded by default).
.PARAMETER Threads
    Override LZMA2 thread count (default: 0 -> 2 for -Auto, 4 for manual).
.PARAMETER SettleMin
    Minimum system uptime in minutes before -Auto runs (default: 15).
.PARAMETER IntervalMin
    Scheduled task repetition interval in minutes for -Install (default: 30).
.PARAMETER Help
    Display the TrueColor rounded-box cheat sheet and options reference.
.EXAMPLE
    ghbak
.EXAMPLE
    ghbak -Status
.EXAMPLE
    ghbak -Test -Reveal
.EXAMPLE
    ghbak -Install -SettleMin 15 -IntervalMin 30
#>
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs,

    [string]$SourceDir = $(if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }),
    [string]$OutDir = $(if ($env:GHBAK_OUT_DIR) { $env:GHBAK_OUT_DIR } else { Join-Path $env:USERPROFILE 'Documents' }),
    [string]$ArchiveName = 'BAK_Github.7z',

    [Alias('s')]
    [switch]$Status,

    [Alias('t')]
    [switch]$Test,

    [Alias('r')]
    [switch]$Reveal,

    [switch]$Install,
    [switch]$Uninstall,
    [switch]$Auto,

    [switch]$Force,
    [switch]$NoVerify,
    [switch]$IncludeDiffs,
    [int]$Threads = 0,

    [int]$SettleMin = 15,
    [int]$IntervalMin = 30,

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

$script:TaskName  = 'GHBak_Daily'
$script:MutexName = 'Local\GHBak_SingleInstance'
$script:StateDir  = Join-Path $env:LOCALAPPDATA 'ghbak'
$script:StatePath = Join-Path $script:StateDir 'state.json'
$script:LogPath   = Join-Path $script:StateDir 'last.log'

$script:Sym = @{
    Dot   = [char]0x25CF
    Check = [char]0x2713
    Cross = [char]0x2717
    Arrow = [char]0x2192
    Up    = [char]0x2191
    Down  = [char]0x2193
    Mid   = [char]0x00B7
    TL    = [char]0x256D
    TR    = [char]0x256E
    BL    = [char]0x2570
    BR    = [char]0x256F
    H     = [char]0x2500
    V     = [char]0x2502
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

function Format-Bytes {
    param([long]$Bytes)
    if ($Bytes -lt 0) { $Bytes = 0 }
    if ($Bytes -lt 1024) { return "$Bytes B" }
    if ($Bytes -lt 1048576) { return ('{0:N1} KB' -f ($Bytes / 1024)) }
    if ($Bytes -lt 1073741824) { return ('{0:N2} MB' -f ($Bytes / 1048576)) }
    return ('{0:N2} GB' -f ($Bytes / 1073741824))
}

function Format-Duration {
    param([double]$Seconds)
    if ($Seconds -lt 0) { $Seconds = 0 }
    if ($Seconds -lt 60) { return ('{0:N1}s' -f $Seconds) }
    $totalSec = [int][Math]::Round($Seconds)
    if ($totalSec -lt 3600) {
        $m = [Math]::Floor($totalSec / 60)
        $s = $totalSec % 60
        return ("{0}m {1}s" -f $m, $s)
    }
    $h = [Math]::Floor($totalSec / 3600)
    $m = [Math]::Floor(($totalSec % 3600) / 60)
    return ("{0}h {1}m" -f $h, $m)
}

function Format-Age {
    param([datetime]$Timestamp)
    $span = (Get-Date) - $Timestamp
    if ($span.TotalSeconds -lt 60) { return 'just now' }
    if ($span.TotalMinutes -lt 60) { return ("{0}m ago" -f [int][Math]::Floor($span.TotalMinutes)) }
    if ($span.TotalHours -lt 24) {
        $h = [int][Math]::Floor($span.TotalHours)
        $m = $span.Minutes
        return ("{0}h {1}m ago" -f $h, $m)
    }
    $d = [int][Math]::Floor($span.TotalDays)
    $h = $span.Hours
    return ("{0}d {1}h ago" -f $d, $h)
}

function Format-RatioTag {
    param([long]$Raw, [long]$Arc)
    if ($Raw -le 0) { return 'n/a' }
    if ($Arc -le $Raw) {
        return ('{0:N1}% saved' -f ((1.0 - ($Arc / [double]$Raw)) * 100.0))
    }
    return ('+{0:N1}% overhead' -f ((($Arc - $Raw) / [double]$Raw) * 100.0))
}

function ConvertTo-Win32Arg {
    param([AllowEmptyString()][string]$Arg)
    if ($null -eq $Arg -or $Arg -eq '') { return '""' }
    if ($Arg -notmatch '[\s"]') { return $Arg }
    return '"' + ($Arg -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Resolve-NormalizedDir {
    param([string]$PathValue, [string]$BaseDir)
    if ([string]::IsNullOrWhiteSpace($PathValue)) { return '' }
    $combined = if ([System.IO.Path]::IsPathRooted($PathValue)) { $PathValue } else { Join-Path $BaseDir $PathValue }
    $full = [System.IO.Path]::GetFullPath($combined)
    if ($full -match '^[A-Za-z]:\\$') { return $full }
    return $full.TrimEnd('\', '/')
}

function Get-ArchivePaths {
    param([string]$OutDirFull, [string]$Name)
    $destPath = Join-Path $OutDirFull $Name
    $tmpName  = if ($Name -match '\.7z$') { $Name -replace '\.7z$', '.tmp.7z' } else { "$Name.tmp.7z" }
    $tmpPath  = Join-Path $OutDirFull $tmpName
    $prevPath = "$destPath.prev"
    return [pscustomobject]@{
        Dest = $destPath
        Tmp  = $tmpPath
        Prev = $prevPath
    }
}

function Show-BoxHeader {
    param([string]$Title, [int]$Width = 74)
    $S = $script:Sym
    $horiz = [string]::new($S.H, $Width)
    Write-Host ""
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  $Title"
    if ($hdr.Length -gt $Width) { $hdr = $hdr.Substring(0, $Width - 3) + '...' }
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($Width)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    Show-BoxHeader -Title "GHBAK  $($S.Mid)  Ultra 7-Zip Backup & Smart Daily Scheduler" -Width 74
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'USAGE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'ghbak                          '), 'Snapshot SourceDir (excl. top-level _diffs) w/ CRC')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'ghbak -Status | -Test | -Reveal'), 'Inspect health, verify CRC, or open in Explorer')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'ghbak -Install | -Uninstall    '), 'Manage zero-Admin GHBak_Daily scheduled task')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'ACTIONS'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Status, -s        '), 'Show archive health, state.json & task schedule')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Test, -t          '), 'Run 7z.exe t integrity check on existing archive')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Reveal, -r        '), 'Select archive in File Explorer (no rebuild)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'SCHEDULER'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-Install           '), 'Register per-user headless GHBak_Daily task')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-Uninstall         '), 'Remove GHBak_Daily scheduled task')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-Auto              '), 'Run Smart Daily gate checks (logs to last.log)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-SettleMin <N>     '), 'Min uptime minutes before -Auto runs (def: 15)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-IntervalMin <N>   '), 'Repeat check interval minutes for -Install (def: 30)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'OPTIONS'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-SourceDir <path>  '), 'Source root (def: CTX_ROOT_DIR or Documents\GitHub)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-OutDir <path>     '), 'Output dir (def: GHBAK_OUT_DIR or Documents)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-ArchiveName <fn>  '), 'Archive filename (def: BAK_Github.7z)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Threads <N>       '), 'LZMA2 threads (def: 0 -> 2 auto, 4 manual)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-Force             '), 'Swap even if 7z returns warning code 1')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-NoVerify          '), 'Skip 7z.exe t CRC check before atomic swap')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-IncludeDiffs      '), 'Include top-level _diffs (excluded by default)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-Help, -h          '), 'Show this command reference and cheat sheet')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ghbak                           '), (C $script:Pal.Muted '# Manual Ultra snapshot (excl. _diffs)'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ghbak -s -r                     '), (C $script:Pal.Muted '# Show status card & reveal archive'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ghbak -Test                     '), (C $script:Pal.Muted '# Verify CRC of BAK_Github.7z'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ghbak -Install                  '), (C $script:Pal.Muted '# Enable zero-Admin Smart Daily task'))
    Write-Host ""
}

function Initialize-AutoLog {
    try {
        [void][System.IO.Directory]::CreateDirectory($script:StateDir)
        $header = ("[{0}] ghbak -Auto started`n" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
        [System.IO.File]::WriteAllText($script:LogPath, $header, $script:Utf8NoBom)
    } catch {}
}

function Write-AutoLog {
    param([string]$Message)
    try {
        [void][System.IO.Directory]::CreateDirectory($script:StateDir)
        $line = ("[{0}] {1}`n" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message)
        [System.IO.File]::AppendAllText($script:LogPath, $line, $script:Utf8NoBom)
    } catch {}
}

function Read-State {
    if (-not (Test-Path -LiteralPath $script:StatePath -PathType Leaf)) { return $null }
    try {
        $raw = [System.IO.File]::ReadAllText($script:StatePath, $script:Utf8NoBom)
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        return ($raw | ConvertFrom-Json)
    } catch {
        return $null
    }
}

function Save-State {
    param([System.Collections.IDictionary]$StateObj)
    try {
        [void][System.IO.Directory]::CreateDirectory($script:StateDir)
        $json = ($StateObj | ConvertTo-Json -Depth 4) -replace "`r`n", "`n"
        $tmpState = "$($script:StatePath).tmp"
        [System.IO.File]::WriteAllText($tmpState, $json + "`n", $script:Utf8NoBom)
        if (Test-Path -LiteralPath $script:StatePath -PathType Leaf) {
            [System.IO.File]::Replace($tmpState, $script:StatePath, [NullString]::Value, $true)
        } else {
            [System.IO.File]::Move($tmpState, $script:StatePath)
        }
    } catch {
        if ($Auto) { Write-AutoLog "Warning: failed to save state.json: $($_.Exception.Message)" }
    }
}

function Update-StateMeta {
    param(
        [object]$Existing,
        [string]$StatusText,
        [string]$Reason,
        [string]$LastBackupDate = '',
        [string]$Fingerprint = '',
        [long]$RawBytes = -1,
        [long]$ArchiveBytes = -1,
        [double]$DurationSec = -1
    )
    $obj = [ordered]@{
        lastBackupDate = if ($LastBackupDate) { $LastBackupDate } elseif ($Existing -and $Existing.lastBackupDate) { [string]$Existing.lastBackupDate } else { '' }
        lastRunUtc     = [DateTime]::UtcNow.ToString('o')
        lastStatus     = $StatusText
        lastReason     = $Reason
        fingerprint    = if ($Fingerprint) { $Fingerprint } elseif ($Existing -and $Existing.fingerprint) { [string]$Existing.fingerprint } else { '' }
        rawBytes       = if ($RawBytes -ge 0) { $RawBytes } elseif ($Existing -and $null -ne $Existing.rawBytes) { [long]$Existing.rawBytes } else { 0L }
        archiveBytes   = if ($ArchiveBytes -ge 0) { $ArchiveBytes } elseif ($Existing -and $null -ne $Existing.archiveBytes) { [long]$Existing.archiveBytes } else { 0L }
        durationSec    = if ($DurationSec -ge 0) { [Math]::Round($DurationSec, 2) } elseif ($Existing -and $null -ne $Existing.durationSec) { [double]$Existing.durationSec } else { 0.0 }
    }
    Save-State -StateObj $obj
}

function Find-SevenZip {
    $cmd = Get-Command '7z.exe' -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source -and (Test-Path -LiteralPath $cmd.Source -PathType Leaf)) {
        return $cmd.Source
    }
    $candidates = @(
        'C:\Program Files\7-Zip\7z.exe',
        'C:\Program Files (x86)\7-Zip\7z.exe'
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
    }
    try {
        $reg = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\7-Zip' -Name 'Path' -ErrorAction SilentlyContinue
        if ($reg -and $reg.Path) {
            $regExe = Join-Path $reg.Path '7z.exe'
            if (Test-Path -LiteralPath $regExe -PathType Leaf) { return $regExe }
        }
    } catch {}
    return $null
}

function Invoke-SevenZip {
    param(
        [string]$SevenZipPath,
        [string[]]$Arguments,
        [bool]$IsAuto
    )
    if (-not $IsAuto) {
        & $SevenZipPath @Arguments
        return [pscustomobject]@{ Code = [int]$LASTEXITCODE; Out = ''; Err = '' }
    }

    $argStr = ($Arguments | ForEach-Object { ConvertTo-Win32Arg $_ }) -join ' '
    $psi = [System.Diagnostics.ProcessStartInfo]::new($SevenZipPath, $argStr)
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $script:Utf8NoBom
    $psi.StandardErrorEncoding = $script:Utf8NoBom

    $proc = [System.Diagnostics.Process]::Start($psi)
    try {
        try { $proc.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::BelowNormal } catch {}
        $outTask = $proc.StandardOutput.ReadToEndAsync()
        $errTask = $proc.StandardError.ReadToEndAsync()
        $proc.WaitForExit()
        return [pscustomobject]@{
            Code = [int]$proc.ExitCode
            Out  = $outTask.Result
            Err  = $errTask.Result
        }
    } finally {
        if ($null -ne $proc) { $proc.Dispose() }
    }
}

function Get-TreeFingerprint {
    param(
        [string]$RootDir,
        [bool]$ExcludeDiffs = $true
    )
    $rootFull = Resolve-NormalizedDir -PathValue $RootDir -BaseDir (Get-Location).ProviderPath
    $prefixLen = if ($rootFull.EndsWith('\')) { $rootFull.Length } else { $rootFull.Length + 1 }

    $entries = New-Object 'System.Collections.Generic.List[string]'
    $stack = New-Object 'System.Collections.Generic.Stack[string]'
    $stack.Push($rootFull)
    $totalBytes = 0L
    $fileCount = 0
    $dirCount = 0
    $inaccessible = 0

    while ($stack.Count -gt 0) {
        $curr = $stack.Pop()
        $items = $null
        try {
            $di = [System.IO.DirectoryInfo]::new($curr)
            $items = $di.EnumerateFileSystemInfos()
        } catch {
            $inaccessible++
            $relErr = if ($curr.Length -gt $prefixLen) { $curr.Substring($prefixLen) } else { '.' }
            $entries.Add("E|$relErr")
            continue
        }

        foreach ($item in $items) {
            $fullPath = $item.FullName
            $rel = if ($fullPath.Length -ge $prefixLen) { $fullPath.Substring($prefixLen) } else { $item.Name }
            if ($item -is [System.IO.DirectoryInfo]) {
                if ($ExcludeDiffs -and ($curr -ieq $rootFull) -and ($item.Name -ieq '_diffs')) {
                    continue
                }
                $dirCount++
                $entries.Add("D|$rel")
                $isReparse = (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
                if (-not $isReparse) {
                    $stack.Push($fullPath)
                }
            } else {
                $fileCount++
                try {
                    $len = $item.Length
                    $ticks = $item.LastWriteTimeUtc.Ticks
                    $totalBytes += $len
                    $entries.Add("F|$rel|$len|$ticks")
                } catch {
                    $inaccessible++
                    $entries.Add("E|$rel")
                }
            }
        }
    }

    $entries.Sort([System.StringComparer]::Ordinal)
    $payload = [string]::Join("`n", $entries)
    $bytes = $script:Utf8NoBom.GetBytes($payload)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hashBytes = $sha.ComputeHash($bytes)
        $hex = [System.BitConverter]::ToString($hashBytes).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }

    return [pscustomobject]@{
        Hash         = $hex
        TotalBytes   = $totalBytes
        FileCount    = $fileCount
        DirCount     = $dirCount
        Inaccessible = $inaccessible
    }
}

function Find-ActiveGitLock {
    param([string]$RootDir)
    $rootFull = Resolve-NormalizedDir -PathValue $RootDir -BaseDir (Get-Location).ProviderPath
    $prefixLen = if ($rootFull.EndsWith('\')) { $rootFull.Length } else { $rootFull.Length + 1 }

    $stack = New-Object 'System.Collections.Generic.Stack[string]'
    $stack.Push($rootFull)

    while ($stack.Count -gt 0) {
        $curr = $stack.Pop()
        $dirs = $null
        try {
            $di = [System.IO.DirectoryInfo]::new($curr)
            $dirs = $di.EnumerateDirectories()
        } catch {
            continue
        }

        foreach ($d in $dirs) {
            $isReparse = (($d.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
            if ($d.Name -ieq '.git') {
                $lockPath = Join-Path $d.FullName 'index.lock'
                if (Test-Path -LiteralPath $lockPath -PathType Leaf) {
                    $rel = if ($lockPath.Length -ge $prefixLen) { $lockPath.Substring($prefixLen) } else { $lockPath }
                    return $rel
                }
                continue
            }
            if (-not $isReparse) {
                $stack.Push($d.FullName)
            }
        }
    }
    return $null
}

function Enter-SingleInstanceMutex {
    param([bool]$IsAuto)
    $mutex = $null
    $acquired = $false
    try {
        $mutex = [System.Threading.Mutex]::new($false, $script:MutexName)
        try {
            $acquired = $mutex.WaitOne(0)
        } catch [System.Threading.AbandonedMutexException] {
            $acquired = $true
        }
    } catch {
        if ($null -ne $mutex) { $mutex.Dispose() }
        return [pscustomobject]@{ Acquired = $false; Mutex = $null; Error = $_.Exception.Message }
    }

    if (-not $acquired) {
        $mutex.Dispose()
        if ($IsAuto) {
            Write-AutoLog 'Skipped: Another ghbak instance is already running.'
        } else {
            Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Another ghbak backup instance is already running.")
        }
        return [pscustomobject]@{ Acquired = $false; Mutex = $null; Error = 'busy' }
    }
    return [pscustomobject]@{ Acquired = $true; Mutex = $mutex; Error = '' }
}

function Exit-SingleInstanceMutex {
    param([System.Threading.Mutex]$Mutex)
    if ($null -eq $Mutex) { return }
    try { $Mutex.ReleaseMutex() } catch {}
    try { $Mutex.Dispose() } catch {}
}

function Invoke-RevealArchive {
    param([string]$DestPath)
    if (Test-Path -LiteralPath $DestPath -PathType Leaf) {
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"' + $DestPath + '"')
        Write-Host ("  {0} Revealed in Explorer: {1}" -f (C $script:Pal.Green $script:Sym.Check), (C $script:Pal.Cyan $DestPath))
        return $true
    }
    Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Archive does not exist yet: $DestPath")
    Write-Host (C $script:Pal.Muted "  Hint: run 'ghbak' to create it.")
    return $false
}

function Test-PreflightPaths {
    param(
        [string]$SrcFull,
        [string]$OutFull,
        [string]$DestPath,
        [bool]$IsAuto
    )
    if (-not (Test-Path -LiteralPath $SrcFull -PathType Container)) {
        $msg = "Source directory not found: $SrcFull"
        if ($IsAuto) { Write-AutoLog "Error: $msg" }
        else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg") }
        return [pscustomobject]@{ Ok = $false; Reason = $msg }
    }

    $srcTrim = $SrcFull.TrimEnd('\')
    $outTrim = $OutFull.TrimEnd('\')
    $isSelf = ($outTrim -ieq $srcTrim)
    $isInside = $outTrim.StartsWith($srcTrim + '\', [System.StringComparison]::OrdinalIgnoreCase)
    if ($isSelf -or $isInside) {
        $msg = "OutDir cannot equal or sit inside SourceDir ($OutFull)."
        if ($IsAuto) { Write-AutoLog "Error: $msg" }
        else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg") }
        return [pscustomobject]@{ Ok = $false; Reason = $msg }
    }

    try {
        [void][System.IO.Directory]::CreateDirectory($OutFull)
    } catch {
        $msg = "Failed to create OutDir '$OutFull': $($_.Exception.Message)"
        if ($IsAuto) { Write-AutoLog "Error: $msg" }
        else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg") }
        return [pscustomobject]@{ Ok = $false; Reason = $msg }
    }

    $existingBytes = 0L
    if (Test-Path -LiteralPath $DestPath -PathType Leaf) {
        $existingBytes = ([System.IO.FileInfo]::new($DestPath)).Length
    }
    $requiredBytes = [Math]::Max([long]268435456, [long][Math]::Ceiling($existingBytes * 1.25))

    $root = [System.IO.Path]::GetPathRoot($OutFull)
    if ($root -match '^[A-Za-z]:\\$') {
        try {
            $drive = [System.IO.DriveInfo]::new($root)
            if ($drive.AvailableFreeSpace -lt $requiredBytes) {
                $msg = ("Insufficient disk space on {0}: {1} free, need at least {2}." -f $root, (Format-Bytes $drive.AvailableFreeSpace), (Format-Bytes $requiredBytes))
                if ($IsAuto) { Write-AutoLog "Error: $msg" }
                else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg") }
                return [pscustomobject]@{ Ok = $false; Reason = $msg }
            }
        } catch {
            if (-not $IsAuto) {
                Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Warning: could not query free space for $root.")
            }
        }
    }

    if (-not $IsAuto) {
        $gd = Get-Process -Name 'GoogleDriveFS' -ErrorAction SilentlyContinue
        if ($gd) {
            Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Warning: GoogleDriveFS is running and may lock $ArchiveName during final swap.")
        }
    }

    return [pscustomobject]@{ Ok = $true; Reason = '' }
}

function Invoke-BackupRun {
    param(
        [string]$SevenZipPath,
        [string]$SrcFull,
        [string]$OutFull,
        [string]$Name,
        [bool]$IsAuto,
        [object]$FingerprintInfo = $null,
        [bool]$ExcludeDiffs = $true
    )
    $paths = Get-ArchivePaths -OutDirFull $OutFull -Name $Name
    $destPath = $paths.Dest
    $tmpPath  = $paths.Tmp
    $prevPath = $paths.Prev

    $effThreads = if ($Threads -gt 0) { $Threads } elseif ($IsAuto) { 2 } else { 4 }
    $srcClean = $SrcFull

    if (Test-Path -LiteralPath $tmpPath -PathType Leaf) {
        try {
            Remove-Item -LiteralPath $tmpPath -Force -ErrorAction Stop
            if ($IsAuto) { Write-AutoLog "Removed stale temp archive: $tmpPath" }
            else { Write-Host (C $script:Pal.Muted "  Removed stale temp archive: $tmpPath") }
        } catch {
            $msg = "Failed to remove stale temp archive '$tmpPath': $($_.Exception.Message)"
            if ($IsAuto) { Write-AutoLog "Error: $msg" }
            else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg") }
            return [pscustomobject]@{ Ok = $false; Code = 1; Reason = $msg; RawBytes = 0L; ArchiveBytes = 0L; DurationSec = 0.0 }
        }
    }

    $scopeNote = if ($ExcludeDiffs) { 'excluding top-level _diffs' } else { 'including _diffs' }
    if (-not $IsAuto) {
        Write-Host ""
        Write-Host ("  {0} {1} {2} {3}" -f (C $script:Pal.Cyan $script:Sym.Dot), (C $script:Pal.Bold $srcClean), (C $script:Pal.Muted $script:Sym.Arrow), (C $script:Pal.Cyan $destPath))
        Write-Host (C $script:Pal.Muted ("    Profile: LZMA2 Ultra (-mx=9 -ms=on -mmt=$effThreads -ssw)  {0}  {1}  {0}  Verify: {2}" -f $script:Sym.Mid, $scopeNote, $(if ($NoVerify) { 'OFF' } else { 'ON' })))
        Write-Host ""
    } else {
        Write-AutoLog "Compressing '$srcClean' -> '$tmpPath' (threads=$effThreads, $scopeNote)"
    }

    $zArgs = @('a', '-t7z', '-m0=lzma2', '-mx=9', '-ms=on', "-mmt=$effThreads", '-ssw')
    if ($ExcludeDiffs) {
        $srcLeaf = [System.IO.Path]::GetFileName($srcClean.TrimEnd('\'))
        $excludeArg = if ($srcLeaf) { "-x!$srcLeaf\_diffs" } else { '-x!_diffs' }
        $zArgs += $excludeArg
    }
    if ($IsAuto) { $zArgs += '-bd' } else { $zArgs += '-bb0' }
    $zArgs += @('--', $tmpPath, $srcClean)

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $compRes = Invoke-SevenZip -SevenZipPath $SevenZipPath -Arguments $zArgs -IsAuto $IsAuto
    if ($IsAuto) {
        if (-not [string]::IsNullOrWhiteSpace($compRes.Out)) { Write-AutoLog ("7z a stdout:`n" + $compRes.Out.TrimEnd()) }
        if (-not [string]::IsNullOrWhiteSpace($compRes.Err)) { Write-AutoLog ("7z a stderr:`n" + $compRes.Err.TrimEnd()) }
    }

    if ($compRes.Code -ge 2) {
        $sw.Stop()
        if (Test-Path -LiteralPath $tmpPath -PathType Leaf) {
            Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
        }
        $msg = "7z compression failed with fatal exit code $($compRes.Code)."
        if ($IsAuto) { Write-AutoLog "Error: $msg" }
        else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg Existing archive kept untouched.") }
        return [pscustomobject]@{ Ok = $false; Code = $compRes.Code; Reason = $msg; RawBytes = 0L; ArchiveBytes = 0L; DurationSec = $sw.Elapsed.TotalSeconds }
    }

    $hadWarning = ($compRes.Code -eq 1)
    if ($hadWarning -and -not $Force) {
        $sw.Stop()
        if (Test-Path -LiteralPath $tmpPath -PathType Leaf) {
            Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
        }
        $msg = '7z reported exit code 1 (non-fatal warning / locked file); swap aborted.'
        if ($IsAuto) { Write-AutoLog "Warning: $msg" }
        else {
            Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) $msg Existing archive kept untouched.")
            Write-Host (C $script:Pal.Muted '  Hint: close locking apps and retry, or pass -Force to accept warnings.')
        }
        return [pscustomobject]@{ Ok = $false; Code = 1; Reason = $msg; RawBytes = 0L; ArchiveBytes = 0L; DurationSec = $sw.Elapsed.TotalSeconds }
    }

    if ($hadWarning -and $Force) {
        if ($IsAuto) { Write-AutoLog 'Proceeding despite 7z warning exit code 1 (-Force).' }
        else { Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Warning: 7z returned exit code 1; continuing due to -Force.") }
    }

    if (-not (Test-Path -LiteralPath $tmpPath -PathType Leaf)) {
        $sw.Stop()
        $msg = "Expected temporary archive missing: $tmpPath"
        if ($IsAuto) { Write-AutoLog "Error: $msg" }
        else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg") }
        return [pscustomobject]@{ Ok = $false; Code = 2; Reason = $msg; RawBytes = 0L; ArchiveBytes = 0L; DurationSec = $sw.Elapsed.TotalSeconds }
    }

    $verifyLabel = 'Skipped (-NoVerify)'
    if (-not $NoVerify) {
        if (-not $IsAuto) {
            Write-Host ""
            Write-Host (C $script:Pal.Muted "  Verifying CRC integrity (7z t)...")
        } else {
            Write-AutoLog "Verifying CRC integrity: $tmpPath"
        }
        $tArgs = @('t')
        if ($IsAuto) { $tArgs += '-bd' }
        $tArgs += @('--', $tmpPath)
        $testRes = Invoke-SevenZip -SevenZipPath $SevenZipPath -Arguments $tArgs -IsAuto $IsAuto
        if ($IsAuto) {
            if (-not [string]::IsNullOrWhiteSpace($testRes.Out)) { Write-AutoLog ("7z t stdout:`n" + $testRes.Out.TrimEnd()) }
            if (-not [string]::IsNullOrWhiteSpace($testRes.Err)) { Write-AutoLog ("7z t stderr:`n" + $testRes.Err.TrimEnd()) }
        }
        if ($testRes.Code -ne 0) {
            $sw.Stop()
            Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
            $msg = "CRC verification failed (exit code $($testRes.Code)); temp archive removed."
            if ($IsAuto) { Write-AutoLog "Error: $msg" }
            else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg Existing archive kept untouched.") }
            return [pscustomobject]@{ Ok = $false; Code = $testRes.Code; Reason = $msg; RawBytes = 0L; ArchiveBytes = 0L; DurationSec = $sw.Elapsed.TotalSeconds }
        }
        $verifyLabel = 'PASS (CRC OK)'
    }

    try {
        if (-not (Test-Path -LiteralPath $destPath -PathType Leaf)) {
            [System.IO.File]::Move($tmpPath, $destPath)
        } else {
            [System.IO.File]::Replace($tmpPath, $destPath, $prevPath, $true)
            try {
                if (Test-Path -LiteralPath $prevPath -PathType Leaf) {
                    Remove-Item -LiteralPath $prevPath -Force -ErrorAction Stop
                }
            } catch {
                if ($IsAuto) { Write-AutoLog "Warning: could not remove '$prevPath': $($_.Exception.Message)" }
            }
        }
    } catch {
        $sw.Stop()
        $ex = $_.Exception
        if ($ex -is [System.IO.IOException] -or $ex -is [System.UnauthorizedAccessException]) {
            $msg = "Atomic swap locked ($($ex.Message)); verified archive preserved at $tmpPath"
            if ($IsAuto) { Write-AutoLog "Error: $msg" }
            else {
                Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) Final swap failed (file locked): $($ex.Message)")
                Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Verified temp archive preserved at: $tmpPath")
                Write-Host (C $script:Pal.Muted '  Hint: pause sync/lock holder and move the temp archive into place manually.')
            }
            return [pscustomobject]@{ Ok = $false; Code = 1; Reason = $msg; RawBytes = 0L; ArchiveBytes = 0L; DurationSec = $sw.Elapsed.TotalSeconds }
        }
        $msg = "Atomic swap failed: $($ex.Message); temp archive preserved at $tmpPath"
        if ($IsAuto) { Write-AutoLog "Error: $msg" }
        else { Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $msg") }
        return [pscustomobject]@{ Ok = $false; Code = 1; Reason = $msg; RawBytes = 0L; ArchiveBytes = 0L; DurationSec = $sw.Elapsed.TotalSeconds }
    }

    $sw.Stop()
    $duration = $sw.Elapsed.TotalSeconds
    $archiveBytes = ([System.IO.FileInfo]::new($destPath)).Length
    $rawBytes = if ($null -ne $FingerprintInfo) { [long]$FingerprintInfo.TotalBytes } else { 0L }
    $ratioTag = Format-RatioTag -Raw $rawBytes -Arc $archiveBytes

    if ($IsAuto) {
        Write-AutoLog ("Success: {0} -> {1} ({2}) in {3} | Verify: {4}" -f (Format-Bytes $rawBytes), (Format-Bytes $archiveBytes), $ratioTag, (Format-Duration $duration), $verifyLabel)
    } else {
        $S = $script:Sym
        $w = 74
        $horiz = [string]::new($S.H, $w)
        Write-Host ""
        Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
        $title = "  $($S.Check) Backup Complete  $($S.Mid)  $Name"
        if ($title.Length -gt $w) { $title = $title.Substring(0, $w - 3) + '...' }
        Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Green $title.PadRight($w)) + (C $script:Pal.Cyan $S.V))
        Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
        Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Archive :'), (C $script:Pal.Cyan $destPath))
        Write-Host ("    {0}  {1} {2} {3} ({4})" -f (C $script:Pal.Muted 'Size    :'), (Format-Bytes $rawBytes), (C $script:Pal.Muted $S.Arrow), (C $script:Pal.Bold (Format-Bytes $archiveBytes)), $ratioTag)
        Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Duration:'), (Format-Duration $duration))
        $vCol = if ($NoVerify) { $script:Pal.Amber } else { $script:Pal.Green }
        Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Verify  :'), (C $vCol $verifyLabel))
        Write-Host ""
    }

    return [pscustomobject]@{
        Ok           = $true
        Code         = 0
        Reason       = 'Backup completed'
        RawBytes     = $rawBytes
        ArchiveBytes = $archiveBytes
        DurationSec  = $duration
    }
}

function Invoke-AutoMode {
    param(
        [string]$SrcFull,
        [string]$OutFull,
        [string]$Name
    )
    $paths = Get-ArchivePaths -OutDirFull $OutFull -Name $Name
    $destPath = $paths.Dest
    $today = Get-Date -Format 'yyyy-MM-dd'
    $state = Read-State

    if ($state -and ($state.lastBackupDate -eq $today) -and (Test-Path -LiteralPath $destPath -PathType Leaf)) {
        return 0
    }

    Initialize-AutoLog

    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $uptimeMin = ((Get-Date) - $os.LastBootUpTime).TotalMinutes
        if ($uptimeMin -lt $SettleMin) {
            $msg = ("PC settling ({0:N1}m uptime < {1}m)" -f $uptimeMin, $SettleMin)
            Write-AutoLog "Deferred: $msg"
            Update-StateMeta -Existing $state -StatusText 'deferred' -Reason $msg
            return 0
        }
    } catch {
        Write-AutoLog "Warning: uptime check failed ($($_.Exception.Message)); continuing."
    }

    $gd = Get-Process -Name 'GoogleDriveFS' -ErrorAction SilentlyContinue
    if ($gd) {
        $msg = 'Google Drive running'
        Write-AutoLog "Deferred: $msg"
        Update-StateMeta -Existing $state -StatusText 'deferred' -Reason $msg
        return 0
    }

    if (Test-Path -LiteralPath $SrcFull -PathType Container) {
        $gitLock = Find-ActiveGitLock -RootDir $SrcFull
        if ($gitLock) {
            $msg = "Active Git operation ($gitLock)"
            Write-AutoLog "Deferred: $msg"
            Update-StateMeta -Existing $state -StatusText 'deferred' -Reason $msg
            return 0
        }
    }

    try {
        $batteries = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
        foreach ($b in $batteries) {
            if ($null -ne $b -and $b.BatteryStatus -eq 1 -and $null -ne $b.EstimatedChargeRemaining -and $b.EstimatedChargeRemaining -lt 25) {
                $msg = "Low battery ($($b.EstimatedChargeRemaining)% discharging)"
                Write-AutoLog "Deferred: $msg"
                Update-StateMeta -Existing $state -StatusText 'deferred' -Reason $msg
                return 0
            }
        }
    } catch {
        Write-AutoLog "Warning: battery check failed ($($_.Exception.Message)); continuing."
    }

    $pre = Test-PreflightPaths -SrcFull $SrcFull -OutFull $OutFull -DestPath $destPath -IsAuto $true
    if (-not $pre.Ok) {
        Update-StateMeta -Existing $state -StatusText 'error' -Reason $pre.Reason
        return 1
    }

    $excludeDiffs = (-not $IncludeDiffs)
    $fp = Get-TreeFingerprint -RootDir $SrcFull -ExcludeDiffs $excludeDiffs
    Write-AutoLog ("Fingerprint: {0} ({1} files, {2} dirs, {3})" -f $fp.Hash.Substring(0, 12), $fp.FileCount, $fp.DirCount, (Format-Bytes $fp.TotalBytes))
    if ($state -and $state.fingerprint -and ($state.fingerprint -eq $fp.Hash) -and (Test-Path -LiteralPath $destPath -PathType Leaf)) {
        $msg = 'No changes since last backup'
        Write-AutoLog "Skipped: $msg"
        Update-StateMeta -Existing $state -StatusText 'skipped' -Reason $msg -LastBackupDate $today
        return 0
    }

    $sevenZip = Find-SevenZip
    if (-not $sevenZip) {
        $msg = '7z.exe not found (install via: winget install 7zip.7zip)'
        Write-AutoLog "Error: $msg"
        Update-StateMeta -Existing $state -StatusText 'error' -Reason $msg
        return 1
    }

    $res = Invoke-BackupRun -SevenZipPath $sevenZip -SrcFull $SrcFull -OutFull $OutFull -Name $Name -IsAuto $true -FingerprintInfo $fp -ExcludeDiffs $excludeDiffs
    if ($res.Ok) {
        Update-StateMeta -Existing $state -StatusText 'ok' -Reason 'Backup completed' `
            -LastBackupDate $today -Fingerprint $fp.Hash -RawBytes $res.RawBytes `
            -ArchiveBytes $res.ArchiveBytes -DurationSec $res.DurationSec
        return 0
    }

    Update-StateMeta -Existing $state -StatusText 'error' -Reason $res.Reason
    return $(if ($res.Code -ne 0) { $res.Code } else { 1 })
}

function Show-StatusCard {
    param([string]$SrcFull, [string]$OutFull, [string]$Name)
    $S = $script:Sym
    $paths = Get-ArchivePaths -OutDirFull $OutFull -Name $Name
    $destPath = $paths.Dest
    $state = Read-State

    Show-BoxHeader -Title "GHBAK  $($S.Mid)  Backup & Scheduler Status" -Width 74
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'ARCHIVE'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Source  :'), $SrcFull)
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Path    :'), (C $script:Pal.Cyan $destPath))

    if (Test-Path -LiteralPath $destPath -PathType Leaf) {
        $fi = [System.IO.FileInfo]::new($destPath)
        $stamp = $fi.LastWriteTime.ToString('dd-MM-yyyy HH:mm')
        $age = Format-Age -Timestamp $fi.LastWriteTime
        Write-Host ("    {0}  {1}  ({2})" -f (C $script:Pal.Muted 'Size    :'), (C $script:Pal.Green (Format-Bytes $fi.Length)), (C $script:Pal.Muted 'exists'))
        Write-Host ("    {0}  {1}  ({2})" -f (C $script:Pal.Muted 'Updated :'), $stamp, (C $script:Pal.Muted $age))
    } else {
        Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Status  :'), (C $script:Pal.Amber "$($S.Dot) Not created yet"))
    }
    if (Test-Path -LiteralPath $paths.Tmp -PathType Leaf) {
        $ti = [System.IO.FileInfo]::new($paths.Tmp)
        Write-Host ("    {0}  {1} ({2})" -f (C $script:Pal.Amber 'Temp    :'), $paths.Tmp, (Format-Bytes $ti.Length))
    }

    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'LAST STATE'))
    if ($state) {
        $stCol = switch ($state.lastStatus) {
            'ok'       { $script:Pal.Green }
            'skipped'  { $script:Pal.Cyan }
            'deferred' { $script:Pal.Amber }
            'error'    { $script:Pal.Red }
            default    { $script:Pal.Muted }
        }
        $runStamp = 'unknown'
        if ($state.lastRunUtc) {
            try {
                $dt = [DateTime]::Parse([string]$state.lastRunUtc).ToLocalTime()
                $runStamp = "{0} ({1})" -f $dt.ToString('dd-MM-yyyy HH:mm'), (Format-Age -Timestamp $dt)
            } catch {}
        }
        $reasonTxt = if ($state.lastReason) { [string]$state.lastReason } else { '-' }
        Write-Host ("    {0}  {1}  {2}  {3}" -f (C $script:Pal.Muted 'Result  :'), (C $stCol ([string]$state.lastStatus)), (C $script:Pal.Muted $S.Mid), $reasonTxt)
        Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Last Run:'), $runStamp)
        if ($state.lastBackupDate) {
            $parsedDay = [datetime]::MinValue
            $dayDisp = if ([DateTime]::TryParseExact([string]$state.lastBackupDate, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsedDay)) {
                $parsedDay.ToString('dd-MM-yyyy')
            } else {
                [string]$state.lastBackupDate
            }
            Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Last Day:'), $dayDisp)
        }
        if ($state.rawBytes -gt 0 -and $state.archiveBytes -gt 0) {
            $ratioTag = Format-RatioTag -Raw ([long]$state.rawBytes) -Arc ([long]$state.archiveBytes)
            Write-Host ("    {0}  {1} {2} {3} ({4}, {5})" -f (C $script:Pal.Muted 'Last Fit:'), (Format-Bytes ([long]$state.rawBytes)), (C $script:Pal.Muted $S.Arrow), (Format-Bytes ([long]$state.archiveBytes)), $ratioTag, (Format-Duration ([double]$state.durationSec)))
        }
    } else {
        Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Result  :'), (C $script:Pal.Muted 'No state.json recorded yet'))
    }
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Log     :'), (C $script:Pal.Muted $script:LogPath))

    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold "SCHEDULER ($($script:TaskName))"))
    $task = Get-ScheduledTask -TaskName $script:TaskName -ErrorAction SilentlyContinue
    if ($task) {
        $info = Get-ScheduledTaskInfo -TaskName $script:TaskName -ErrorAction SilentlyContinue
        $stateCol = if ($task.State -eq 'Ready' -or $task.State -eq 'Running') { $script:Pal.Green } else { $script:Pal.Amber }
        Write-Host ("    {0}  {1}  ({2})" -f (C $script:Pal.Muted 'Status  :'), (C $script:Pal.Green "$($S.Check) Installed"), (C $stateCol ([string]$task.State)))
        if ($info) {
            $lastRun = if ($info.LastRunTime -and $info.LastRunTime.Year -ge 2000) { $info.LastRunTime.ToString('dd-MM-yyyy HH:mm') } else { 'Never' }
            $nextRun = if ($info.NextRunTime -and $info.NextRunTime.Year -ge 2000) { $info.NextRunTime.ToString('dd-MM-yyyy HH:mm') } else { 'Not scheduled' }
            Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'LastRun :'), $lastRun)
            Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'NextRun :'), $nextRun)
        }
    } else {
        Write-Host ("    {0}  {1}" -f (C $script:Pal.Muted 'Status  :'), (C $script:Pal.Muted 'Not installed  (run: ghbak -Install)'))
    }
    Write-Host ""

    if ($Reveal) { [void](Invoke-RevealArchive -DestPath $destPath) }
}

function Invoke-TestArchive {
    param([string]$OutFull, [string]$Name)
    $paths = Get-ArchivePaths -OutDirFull $OutFull -Name $Name
    $destPath = $paths.Dest

    if (-not (Test-Path -LiteralPath $destPath -PathType Leaf)) {
        Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Archive not found: $destPath")
        Write-Host (C $script:Pal.Muted "  Hint: run 'ghbak' to create it.")
        return 1
    }

    $sevenZip = Find-SevenZip
    if (-not $sevenZip) {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) 7z.exe not found.")
        Write-Host (C $script:Pal.Amber '  Hint: install via: winget install 7zip.7zip')
        return 1
    }

    $fi = [System.IO.FileInfo]::new($destPath)
    Write-Host ""
    Write-Host ("  {0} Testing {1} ({2})..." -f (C $script:Pal.Cyan $script:Sym.Dot), (C $script:Pal.Cyan $destPath), (Format-Bytes $fi.Length))
    Write-Host ""

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $res = Invoke-SevenZip -SevenZipPath $sevenZip -Arguments @('t', '--', $destPath) -IsAuto $false
    $sw.Stop()

    Write-Host ""
    if ($res.Code -eq 0) {
        Write-Host ("  {0} {1}  ({2})" -f (C $script:Pal.Green $script:Sym.Check), (C $script:Pal.Green 'CRC integrity OK'), (C $script:Pal.Muted (Format-Duration $sw.Elapsed.TotalSeconds)))
        if ($Reveal) { [void](Invoke-RevealArchive -DestPath $destPath) }
        return 0
    }
    Write-Host ("  {0} {1} (exit code {2}, {3})" -f (C $script:Pal.Red $script:Sym.Cross), (C $script:Pal.Red 'Archive integrity test failed'), $res.Code, (Format-Duration $sw.Elapsed.TotalSeconds))
    return $res.Code
}

function Install-DailyTask {
    $scriptPath = $PSCommandPath
    if ([string]::IsNullOrWhiteSpace($scriptPath) -or -not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) Could not resolve path to ghbak.ps1.")
        return 1
    }

    $actionArgs = '--headless powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{0}" -Auto -SettleMin {1}' -f $scriptPath, $SettleMin
    try {
        $act  = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument $actionArgs
        $trig = New-ScheduledTaskTrigger -Daily -At '00:05'
        $rep  = New-ScheduledTaskTrigger -Once -At '00:05' `
            -RepetitionInterval (New-TimeSpan -Minutes $IntervalMin) `
            -RepetitionDuration (New-TimeSpan -Hours 23 -Minutes 59)
        $trig.Repetition = $rep.Repetition
        $set  = New-ScheduledTaskSettingsSet -StartWhenAvailable `
            -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
            -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 2) -Priority 7
        $userId = if ($env:USERDOMAIN) { "$env:USERDOMAIN\$env:USERNAME" } else { $env:USERNAME }
        $prin = New-ScheduledTaskPrincipal -UserId $userId `
            -LogonType Interactive -RunLevel Limited

        Register-ScheduledTask -TaskName $script:TaskName -Action $act -Trigger $trig -Settings $set -Principal $prin `
            -Description 'GHBak daily Ultra 7-Zip backup of Documents\GitHub (excl. top-level _diffs)' -Force | Out-Null

        Write-Host ""
        Write-Host ("  {0} Installed task {1} (per-user, RunLevel Limited, headless)." -f (C $script:Pal.Green $script:Sym.Check), (C $script:Pal.Cyan $script:TaskName))
        Write-Host ("    {0}  Daily 00:05, repeating every {1}m (SettleMin: {2}m)" -f (C $script:Pal.Muted 'Schedule:'), $IntervalMin, $SettleMin)
        Write-Host ("    {0}  Start-ScheduledTask -TaskName '{1}'" -f (C $script:Pal.Muted 'Test now:'), $script:TaskName)
        Write-Host ""
        return 0
    } catch {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) Failed to install $($script:TaskName): $($_.Exception.Message)")
        return 1
    }
}

function Uninstall-DailyTask {
    $existing = Get-ScheduledTask -TaskName $script:TaskName -ErrorAction SilentlyContinue
    if (-not $existing) {
        Write-Host (C $script:Pal.Muted "  Task '$($script:TaskName)' is not installed.")
        return 0
    }
    try {
        Unregister-ScheduledTask -TaskName $script:TaskName -Confirm:$false -ErrorAction Stop
        Write-Host ("  {0} Removed task {1}." -f (C $script:Pal.Green $script:Sym.Check), (C $script:Pal.Cyan $script:TaskName))
        return 0
    } catch {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) Failed to remove $($script:TaskName): $($_.Exception.Message)")
        return 1
    }
}

function Main {
    $extra = @($ExtraArgs | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $helpTokens = @('--help', '-help', '/?', '-?', '/h', '-h')
    if ($Help -or @($extra | Where-Object { $helpTokens -contains $_.ToLowerInvariant() }).Count -gt 0) {
        Show-HelpCheatSheet
        return
    }
    if ($extra.Count -gt 0) {
        $bad = $extra -join ' '
        Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Unrecognized argument(s): $bad")
        Write-Host (C $script:Pal.Muted "  Hint: run 'ghbak -h' for usage and options.")
        $script:ExitCode = 1
        return
    }

    if ([string]::IsNullOrWhiteSpace($ArchiveName) -or ($ArchiveName -match '[/\\]') -or ($ArchiveName -eq '.') -or ($ArchiveName -eq '..') -or ($ArchiveName.StartsWith('-'))) {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) Invalid ArchiveName: '$ArchiveName' (must be a plain filename).")
        $script:ExitCode = 1
        return
    }
    if ($Threads -lt 0) {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) -Threads must be 0 or greater.")
        $script:ExitCode = 1
        return
    }
    if ($SettleMin -lt 0) {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) -SettleMin must be 0 or greater.")
        $script:ExitCode = 1
        return
    }
    if ($IntervalMin -lt 1 -or $IntervalMin -gt 1438) {
        Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) -IntervalMin must be between 1 and 1438.")
        $script:ExitCode = 1
        return
    }
    if ($Install -and $Uninstall) {
        Write-Host (C $script:Pal.Amber "  $($script:Sym.Dot) Cannot combine -Install and -Uninstall.")
        $script:ExitCode = 1
        return
    }

    if ($Install)   { $script:ExitCode = Install-DailyTask; return }
    if ($Uninstall) { $script:ExitCode = Uninstall-DailyTask; return }

    $cwdPath = (Get-Location).ProviderPath
    $srcFull = Resolve-NormalizedDir -PathValue $SourceDir -BaseDir $cwdPath
    $outFull = Resolve-NormalizedDir -PathValue $OutDir -BaseDir $cwdPath

    $defaultSrc = if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }
    $defaultOut = if ($env:GHBAK_OUT_DIR) { $env:GHBAK_OUT_DIR } else { Join-Path $env:USERPROFILE 'Documents' }
    $isDefaultTarget = ($srcFull -ieq (Resolve-NormalizedDir -PathValue $defaultSrc -BaseDir $cwdPath)) `
        -and ($outFull -ieq (Resolve-NormalizedDir -PathValue $defaultOut -BaseDir $cwdPath)) `
        -and ($ArchiveName -ieq 'BAK_Github.7z')

    if ($Status) { Show-StatusCard -SrcFull $srcFull -OutFull $outFull -Name $ArchiveName; return }
    if ($Test)   { $script:ExitCode = Invoke-TestArchive -OutFull $outFull -Name $ArchiveName; return }
    if ($Reveal -and -not $Auto) {
        $paths = Get-ArchivePaths -OutDirFull $outFull -Name $ArchiveName
        if (-not (Invoke-RevealArchive -DestPath $paths.Dest)) { $script:ExitCode = 1 }
        return
    }

    if ($Auto) {
        $lock = Enter-SingleInstanceMutex -IsAuto $true
        if (-not $lock.Acquired) {
            $script:ExitCode = 0
            return
        }
        try {
            $script:ExitCode = Invoke-AutoMode -SrcFull $srcFull -OutFull $outFull -Name $ArchiveName
        } finally {
            Exit-SingleInstanceMutex -Mutex $lock.Mutex
        }
        return
    }

    $lock = Enter-SingleInstanceMutex -IsAuto $false
    if (-not $lock.Acquired) {
        $script:ExitCode = 1
        return
    }
    try {
        $sevenZip = Find-SevenZip
        if (-not $sevenZip) {
            Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) 7z.exe not found on PATH, Program Files, or registry.")
            Write-Host (C $script:Pal.Amber '  Hint: install 7-Zip via: winget install 7zip.7zip')
            $script:ExitCode = 1
            return
        }

        $paths = Get-ArchivePaths -OutDirFull $outFull -Name $ArchiveName
        $pre = Test-PreflightPaths -SrcFull $srcFull -OutFull $outFull -DestPath $paths.Dest -IsAuto $false
        if (-not $pre.Ok) {
            $script:ExitCode = 1
            return
        }

        $excludeDiffs = (-not $IncludeDiffs)
        $fp = Get-TreeFingerprint -RootDir $srcFull -ExcludeDiffs $excludeDiffs
        $res = Invoke-BackupRun -SevenZipPath $sevenZip -SrcFull $srcFull -OutFull $outFull -Name $ArchiveName -IsAuto $false -FingerprintInfo $fp -ExcludeDiffs $excludeDiffs
        if ($isDefaultTarget) {
            $state = Read-State
            if ($res.Ok) {
                $today = Get-Date -Format 'yyyy-MM-dd'
                Update-StateMeta -Existing $state -StatusText 'ok' -Reason 'Manual backup completed' `
                    -LastBackupDate $today -Fingerprint $fp.Hash -RawBytes $res.RawBytes `
                    -ArchiveBytes $res.ArchiveBytes -DurationSec $res.DurationSec
            } else {
                Update-StateMeta -Existing $state -StatusText 'error' -Reason $res.Reason
            }
        }
        $script:ExitCode = if ($res.Ok) { 0 } elseif ($res.Code -ne 0) { $res.Code } else { 1 }
    } finally {
        Exit-SingleInstanceMutex -Mutex $lock.Mutex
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
