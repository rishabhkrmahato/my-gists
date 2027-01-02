# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    Instant timestamped Flash Thoughts capture & AI verbatim sorter CLI.
.DESCRIPTION
    Standalone single-file (flash.txt) CLI for PS 5.1, PS 7+, and CMD (via flash.cmd).
    Flags are ONLY recognized as a single argument; multi-word input is always
    saved verbatim so flags like -o or -raw inside notes never collide.
#>

$script:CliArgs = @($args)
$script:ExpectingInput = $MyInvocation.ExpectingInput
$script:PipeInput = $null
if ($script:CliArgs.Count -eq 0 -and $script:ExpectingInput) {
    # Capture $input at script scope so PS 5.1 in-process pipes work AND -File does not pre-drain stdin
    $rawPipe = $ExecutionContext.SessionState.PSVariable.GetValue('input')
    if ($null -ne $rawPipe) {
        $pipeItems = @($rawPipe | ForEach-Object { "$_" })
        if ($pipeItems.Count -gt 0) { $script:PipeInput = $pipeItems -join "`n" }
    }
}
$script:Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$script:Utf8Read  = [System.Text.Encoding]::UTF8

$origOutEnc = $null
$origInEnc  = $null
try { $origOutEnc = [Console]::OutputEncoding } catch {}
try { $origInEnc  = [Console]::InputEncoding  } catch {}

try {
    try { [Console]::OutputEncoding = $script:Utf8NoBom } catch {}
    try { [Console]::InputEncoding  = $script:Utf8NoBom } catch {}
} catch {}

$script:ExitCode = 0
$script:UseColor = $false
try {
    if ($Host.UI.SupportsVirtualTerminal) { $script:UseColor = $true }
    elseif ($env:WT_SESSION -or $env:TERM_PROGRAM) { $script:UseColor = $true }
} catch {}
$script:Esc = [char]27

$script:Sym = @{
    Dot   = [char]0x25CF
    Check = [char]0x2713
    Cross = [char]0x2717
    Arrow = [char]0x2192
    Swap  = [char]0x2194
    Up    = [char]0x2191
    Down  = [char]0x2193
    Mid   = [char]0x00B7
    Ellip = [char]0x2026
    Em    = [char]0x2014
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

function Show-BoxHeader {
    param([string]$Title, [int]$Width = 74)
    $S = $script:Sym
    $horiz = [string]::new($S.H, $Width)
    Write-Host ''
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  $Title"
    if ($hdr.Length -gt $Width) { $hdr = $hdr.Substring(0, $Width - 1) + $S.Ellip }
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($Width)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
}

function Invoke-FileRetry {
    param([scriptblock]$Action, [int]$Attempts = 3, [int]$DelayMs = 50)
    for ($i = 1; $i -le $Attempts; $i++) {
        try {
            return (& $Action)
        } catch [System.IO.IOException] {
            if ($i -ge $Attempts) { throw }
            Start-Sleep -Milliseconds $DelayMs
        }
    }
}

function Read-BytesRetry {
    param([string]$Path, [int]$Attempts = 3, [int]$DelayMs = 50)
    for ($i = 1; $i -le $Attempts; $i++) {
        try {
            $b = [System.IO.File]::ReadAllBytes($Path)
            if ($null -eq $b) { return ,([byte[]]@()) }
            return ,$b
        } catch [System.IO.IOException] {
            if ($i -ge $Attempts) { throw }
            Start-Sleep -Milliseconds $DelayMs
        }
    }
}

function Get-Sha256Hex {
    param([byte[]]$Bytes)
    if ($null -eq $Bytes) { $Bytes = [byte[]]@() }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hash = $sha.ComputeHash($Bytes)
    } finally {
        $sha.Dispose()
    }
    return ([System.BitConverter]::ToString($hash)).Replace('-', '').ToLowerInvariant()
}

function ConvertFrom-Utf8Bytes {
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return '' }
    $off = if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { 3 } else { 0 }
    return $script:Utf8Read.GetString($Bytes, $off, $Bytes.Length - $off).TrimStart([char]0xFEFF)
}

function Write-BytesAtomic {
    param([string]$Path, [byte[]]$Bytes)
    if ($null -eq $Bytes) { $Bytes = [byte[]]@() }
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        [void][System.IO.Directory]::CreateDirectory($parent)
    }
    $tmpName = '.' + (Split-Path -Leaf $Path) + '.' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.tmp'
    $tmpPath = Join-Path $parent $tmpName
    try {
        Invoke-FileRetry { [System.IO.File]::WriteAllBytes($tmpPath, $Bytes) }
        Invoke-FileRetry {
            if (Test-Path -LiteralPath $Path -PathType Leaf) {
                [System.IO.File]::Replace($tmpPath, $Path, [NullString]::Value, $true)
            } else {
                [System.IO.File]::Move($tmpPath, $Path)
            }
        }
    } finally {
        if (Test-Path -LiteralPath $tmpPath -PathType Leaf) {
            try { [System.IO.File]::Delete($tmpPath) } catch {}
        }
    }
}

function Write-FileAtomic {
    param([string]$Path, [string]$Content)
    if ($null -eq $Content) { $Content = '' }
    $lf = $Content -replace "\r\n?", "`n"
    Write-BytesAtomic -Path $Path -Bytes ($script:Utf8NoBom.GetBytes($lf))
}

function Swap-FilesAtomic {
    param([string]$PathA, [string]$PathB)
    $parent = Split-Path -Parent $PathA
    $bytesB = Read-BytesRetry -Path $PathB
    $tmpA = Join-Path $parent ('.' + (Split-Path -Leaf $PathA) + '.' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.tmp')
    try {
        Invoke-FileRetry { [System.IO.File]::WriteAllBytes($tmpA, $bytesB) }
        if (Test-Path -LiteralPath $PathA -PathType Leaf) {
            Invoke-FileRetry { [System.IO.File]::Replace($tmpA, $PathA, $PathB, $true) }
        } else {
            Invoke-FileRetry { [System.IO.File]::Move($tmpA, $PathA) }
            Write-BytesAtomic -Path $PathB -Bytes ([byte[]]@())
        }
    } finally {
        if (Test-Path -LiteralPath $tmpA -PathType Leaf) {
            try { [System.IO.File]::Delete($tmpA) } catch {}
        }
    }
}

function Get-LineCount {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    $norm = $Text -replace "\r\n?", "`n"
    if ($norm.EndsWith("`n")) { $norm = $norm.Substring(0, $norm.Length - 1) }
    if ($norm.Length -eq 0) { return 0 }
    return $norm.Split("`n").Length
}

function Show-FlashHelp {
    $S = $script:Sym
    Show-BoxHeader -Title "FLASH  $($S.Mid)  Instant Thought Capture & AI Verbatim Sorter" -Width 74
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'USAGE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'flash <idea>      '), 'Save a timestamped thought to flash.txt')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'flash             '), 'Show the last 10 entries (with section header)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan '<input> | flash   '), 'Save piped or redirected stdin text')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'CAPTURE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-i                '), 'Interactive multi-line capture (empty line saves)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-p                '), 'Save current clipboard text (multi-line safe)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-n <text>         '), 'Force-save literal text (e.g. flash -n -raw)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green 'Ctrl+Alt+F        '), 'Global dark AHK v2 popup (Ctrl+O opens file)')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'TRIAGE & VIEW'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-ai               '), 'Copy verbatim sorter bundle + [R]/[C] wait loop')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-raw              '), 'Copy raw flash.txt directly to clipboard')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-o                '), 'Open flash.txt (default .txt app, skips Notepad)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-clear            '), 'Backup to flash.bak & empty flash.txt (y/N)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-undo             '), 'Atomically swap flash.txt and flash.bak (y/N)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-h, --help        '), 'Show this help cheat sheet')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'flash fix -raw mode     '), (C $script:Pal.Muted '# Saved verbatim (multi-word)'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'flash -n -undo          '), (C $script:Pal.Muted '# Force-save a literal flag'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'flash -ai               '), (C $script:Pal.Muted '# Weekly sort + safe replace'))
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Muted "Storage: FLASH_DIR (def: Documents\FlashThoughts\flash.txt) $($S.Mid) FLASH_EDITOR"))
    Write-Host ('  ' + (C $script:Pal.Muted "Tip: Use -i, -p, or Ctrl+Alt+F for notes with ( ) % & $."))
    Write-Host ''
}

function Ensure-FlashAssoc {
    if (-not ('FlashAssoc' -as [type])) {
        $src = @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class FlashAssoc {
    private const uint ASSOCF_NONE = 0x00000000;
    private const uint ASSOCSTR_EXECUTABLE = 2;

    [DllImport("shlwapi.dll", CharSet = CharSet.Unicode, SetLastError = false)]
    private static extern int AssocQueryStringW(
        uint flags,
        uint str,
        string pszAssoc,
        string pszExtra,
        StringBuilder pszOut,
        ref uint pcchOut
    );

    private static string QueryVerb(string ext, string verb) {
        uint cch = 0;
        int hr = AssocQueryStringW(ASSOCF_NONE, ASSOCSTR_EXECUTABLE, ext, verb, null, ref cch);
        if (cch == 0 || cch > 32768 || (hr != 0 && hr != 1)) {
            return string.Empty;
        }
        StringBuilder sb = new StringBuilder((int)cch);
        hr = AssocQueryStringW(ASSOCF_NONE, ASSOCSTR_EXECUTABLE, ext, verb, sb, ref cch);
        if (hr != 0) {
            return string.Empty;
        }
        return sb.ToString();
    }

    public static string GetTxtExecutable() {
        string path = QueryVerb(".txt", "open");
        if (string.IsNullOrWhiteSpace(path)) {
            path = QueryVerb(".txt", null);
        }
        return path == null ? string.Empty : path.Trim().Trim('"');
    }
}
'@
        Add-Type -TypeDefinition $src -Language CSharp
    }
}

function Test-IsWindowsNotepad {
    param([string]$ExePath)
    if ([string]::IsNullOrWhiteSpace($ExePath)) { return $true }
    $trimmed = $ExePath.Trim().Trim('"')
    if ([string]::IsNullOrWhiteSpace($trimmed)) { return $true }
    if ((Split-Path -Leaf $trimmed) -ieq 'notepad.exe') { return $true }
    return ($trimmed -match '(?i)\\WindowsApps\\Microsoft\.WindowsNotepad')
}

function Start-EditorDetached {
    param([string]$ExePath, [string]$QuotedTarget)
    if ($ExePath -match '\.(cmd|bat)$') {
        Start-Process -FilePath $ExePath -ArgumentList $QuotedTarget -WindowStyle Hidden
        return
    }
    $leaf = Split-Path -Leaf $ExePath
    if ($leaf -match '(?i)^code(\s*-\s*insiders)?\.exe$') {
        $shimName = if ($Matches[1]) { 'code-insiders.cmd' } else { 'code.cmd' }
        $parent = Split-Path -Parent $ExePath
        if ($parent) {
            $localShim = Join-Path $parent "bin\$shimName"
            if (Test-Path -LiteralPath $localShim -PathType Leaf) {
                Start-Process -FilePath $localShim -ArgumentList $QuotedTarget -WindowStyle Hidden
                return
            }
        }
        $pathShim = Get-Command $shimName -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($pathShim) {
            Start-Process -FilePath $pathShim.Source -ArgumentList $QuotedTarget -WindowStyle Hidden
            return
        }
        $prevElectron = [Environment]::GetEnvironmentVariable('ELECTRON_NO_ATTACH_CONSOLE', 'Process')
        try {
            [Environment]::SetEnvironmentVariable('ELECTRON_NO_ATTACH_CONSOLE', '1', 'Process')
            Start-Process -FilePath $ExePath -ArgumentList $QuotedTarget
        } finally {
            [Environment]::SetEnvironmentVariable('ELECTRON_NO_ATTACH_CONSOLE', $prevElectron, 'Process')
        }
        return
    }
    Start-Process -FilePath $ExePath -ArgumentList $QuotedTarget
}

function Open-NoteFile {
    param([string]$Path)
    $q = '"' + $Path + '"'

    # Tier 1: FLASH_EDITOR override
    $ed = if ($null -ne $env:FLASH_EDITOR) { $env:FLASH_EDITOR.Trim() } else { '' }
    if ($ed.Length -ge 2 -and (($ed[0] -eq '"' -and $ed[-1] -eq '"') -or ($ed[0] -eq "'" -and $ed[-1] -eq "'"))) {
        $ed = $ed.Substring(1, $ed.Length - 2).Trim()
    }
    if (-not [string]::IsNullOrWhiteSpace($ed)) {
        $resolved = $null
        if (Test-Path -LiteralPath $ed -PathType Leaf) {
            $resolved = (Resolve-Path -LiteralPath $ed).ProviderPath
        } else {
            $cmd = Get-Command $ed -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($cmd) { $resolved = $cmd.Source }
        }
        if ($resolved) {
            Start-EditorDetached -ExePath $resolved -QuotedTarget $q
            return
        }
        Write-Host (C $script:Pal.Amber "  ! FLASH_EDITOR not found: $ed $($script:Sym.Em) falling back to default .txt app.")
    }

    # Tier 2: Windows default .txt app (skipping Windows Notepad)
    $defExe = ''
    try {
        Ensure-FlashAssoc
        $defExe = [FlashAssoc]::GetTxtExecutable()
    } catch {
        $defExe = ''
    }
    if (-not [string]::IsNullOrWhiteSpace($defExe) -and -not (Test-IsWindowsNotepad $defExe)) {
        if ((Test-Path -LiteralPath $defExe -PathType Leaf) -or ($defExe -match '(?i)\\WindowsApps\\')) {
            if ((Split-Path -Leaf $defExe) -match '(?i)^code(\s*-\s*insiders)?\.exe$') {
                Start-EditorDetached -ExePath $defExe -QuotedTarget $q
            } else {
                Start-Process -FilePath $Path
            }
            return
        }
    }

    # Tier 3: Smart fallback (VS Code -> Notepad++)
    $codeShim = Get-Command 'code.cmd' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $codeShim) {
        $codeAny = Get-Command 'code' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($codeAny -and $codeAny.Source -match '\.(cmd|bat)$') {
            $codeShim = $codeAny
        }
    }
    if ($codeShim) {
        Start-EditorDetached -ExePath $codeShim.Source -QuotedTarget $q
        return
    }
    $codeCandidates = @()
    if ($env:LOCALAPPDATA)       { $codeCandidates += (Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\Code.exe') }
    if ($env:ProgramFiles)       { $codeCandidates += (Join-Path $env:ProgramFiles 'Microsoft VS Code\Code.exe') }
    if (${env:ProgramFiles(x86)}) { $codeCandidates += (Join-Path ${env:ProgramFiles(x86)} 'Microsoft VS Code\Code.exe') }
    foreach ($exe in $codeCandidates) {
        if (Test-Path -LiteralPath $exe -PathType Leaf) {
            Start-EditorDetached -ExePath $exe -QuotedTarget $q
            return
        }
    }
    $nppCmd = Get-Command 'notepad++' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($nppCmd) {
        Start-EditorDetached -ExePath $nppCmd.Source -QuotedTarget $q
        return
    }
    $nppCandidates = @()
    if ($env:ProgramFiles)       { $nppCandidates += (Join-Path $env:ProgramFiles 'Notepad++\notepad++.exe') }
    if (${env:ProgramFiles(x86)}) { $nppCandidates += (Join-Path ${env:ProgramFiles(x86)} 'Notepad++\notepad++.exe') }
    foreach ($exe in $nppCandidates) {
        if (Test-Path -LiteralPath $exe -PathType Leaf) {
            Start-EditorDetached -ExePath $exe -QuotedTarget $q
            return
        }
    }

    # Tier 4: Last resort
    Start-Process -FilePath 'notepad.exe' -ArgumentList $q
}

function Read-RedirectedStdin {
    $inStream = [Console]::OpenStandardInput()
    $ms = New-Object System.IO.MemoryStream
    try {
        $inStream.CopyTo($ms)
        $bytes = $ms.ToArray()
    } finally {
        $ms.Dispose()
    }
    if ($bytes.Length -eq 0) { return '' }
    $off = if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { 3 } else { 0 }
    try {
        $text = ([System.Text.UTF8Encoding]::new($false, $true)).GetString($bytes, $off, $bytes.Length - $off)
    } catch {
        $enc = if ($null -ne $origInEnc) { $origInEnc } else { [System.Text.Encoding]::Default }
        $text = $enc.GetString($bytes)
    }
    return $text.TrimStart([char]0xFEFF)
}

function Get-FlashRecords {
    param([string]$Text)
    $records = New-Object System.Collections.Generic.List[object]
    if ([string]::IsNullOrEmpty($Text)) { return $records }

    $norm = $Text -replace "\r\n?", "`n"
    $lines = $norm.Split("`n")
    $current = $null

    foreach ($line in $lines) {
        if ($line -match '^=== .+ ===$') {
            if ($null -ne $current) {
                $records.Add([pscustomobject]@{ Type = 'Entry'; Lines = $current.ToArray() })
                $current = $null
            }
            $records.Add([pscustomobject]@{ Type = 'Header'; Lines = @($line) })
        } elseif ([string]::IsNullOrWhiteSpace($line)) {
            if ($null -ne $current) {
                $records.Add([pscustomobject]@{ Type = 'Entry'; Lines = $current.ToArray() })
                $current = $null
            }
        } elseif ($line -match '^\[\d{2}-\d{2}-\d{4} \d{2}:\d{2}\]') {
            if ($null -ne $current) {
                $records.Add([pscustomobject]@{ Type = 'Entry'; Lines = $current.ToArray() })
            }
            $current = New-Object System.Collections.Generic.List[string]
            $current.Add($line)
        } elseif ($line -match '^(  \S|\t|  +[^\s])') {
            if ($null -eq $current) {
                $current = New-Object System.Collections.Generic.List[string]
            }
            $current.Add($line)
        } else {
            if ($null -ne $current) {
                $records.Add([pscustomobject]@{ Type = 'Entry'; Lines = $current.ToArray() })
            }
            $current = New-Object System.Collections.Generic.List[string]
            $current.Add($line)
        }
    }
    if ($null -ne $current) {
        $records.Add([pscustomobject]@{ Type = 'Entry'; Lines = $current.ToArray() })
    }
    return $records
}

function Add-FlashEntry {
    param([string]$FlashPath, [string]$RawText)
    if ($null -eq $RawText) { $RawText = '' }
    $RawText = $RawText.TrimStart([char]0xFEFF)
    if ([string]::IsNullOrWhiteSpace($RawText)) {
        Write-Host (C $script:Pal.Amber "  ! Nothing to save.")
        return
    }

    $normalized = $RawText -replace "\r\n?", "`n"
    $allLines   = $normalized.Split("`n")
    $start = 0
    while ($start -lt $allLines.Length -and [string]::IsNullOrWhiteSpace($allLines[$start])) { $start++ }
    $end = $allLines.Length - 1
    while ($end -ge $start -and [string]::IsNullOrWhiteSpace($allLines[$end])) { $end-- }
    if ($start -gt $end) {
        Write-Host (C $script:Pal.Amber "  ! Nothing to save.")
        return
    }

    $ts = Get-Date -Format 'dd-MM-yyyy HH:mm'
    $out = New-Object System.Collections.Generic.List[string]
    $out.Add("[$ts] $($allLines[$start].Trim())")
    for ($i = $start + 1; $i -le $end; $i++) {
        $out.Add("  $($allLines[$i].TrimEnd())")
    }

    $body = ($out -join "`n") + "`n"
    Invoke-FileRetry {
        $prefix = ''
        if (Test-Path -LiteralPath $FlashPath -PathType Leaf) {
            $fs = [System.IO.File]::OpenRead($FlashPath)
            try {
                if ($fs.Length -gt 0) {
                    $fs.Seek(-1, [System.IO.SeekOrigin]::End) | Out-Null
                    if ($fs.ReadByte() -ne 10) { $prefix = "`n" }
                }
            } finally {
                $fs.Dispose()
            }
        }
        [System.IO.File]::AppendAllText($FlashPath, ($prefix + $body), $script:Utf8NoBom)
    }

    Write-Host (C $script:Pal.Green "  $($script:Sym.Check) Saved [$ts]")
}

function Invoke-FlashClear {
    param([string]$FlashPath, [string]$BackupPath)
    $bytes = Read-BytesRetry -Path $FlashPath
    $existing = ConvertFrom-Utf8Bytes -Bytes $bytes
    if ([string]::IsNullOrWhiteSpace($existing)) {
        Write-Host (C $script:Pal.Muted "  $($script:Sym.Mid) flash.txt is already empty.")
        return $false
    }
    $count = Get-LineCount $existing
    $resp = $null
    try {
        $resp = Read-Host "  Wipe flash.txt ($count lines, backs up to flash.bak)? [y/N]"
    } catch {
        $resp = $null
    }
    if ($null -eq $resp) {
        Write-Host (C $script:Pal.Amber '  Aborted.')
        return $false
    }
    $confirm = $resp.Trim([char]0xFEFF, ' ', "`t")
    if ($confirm -match '^y(es)?$') {
        Write-BytesAtomic -Path $BackupPath -Bytes $bytes
        Write-FileAtomic -Path $FlashPath -Content ''
        Write-Host (C $script:Pal.Green "  $($script:Sym.Check) flash.txt cleared (backup saved to flash.bak).")
        return $true
    }
    Write-Host (C $script:Pal.Muted '  Aborted.')
    return $false
}

function Show-LatestThoughts {
    param([string]$FlashPath)
    $S = $script:Sym
    $bytes = Read-BytesRetry -Path $FlashPath
    $text = ConvertFrom-Utf8Bytes -Bytes $bytes
    $records = Get-FlashRecords -Text $text

    $entryIndices = New-Object System.Collections.Generic.List[int]
    for ($i = 0; $i -lt $records.Count; $i++) {
        if ($records[$i].Type -eq 'Entry') { $entryIndices.Add($i) }
    }

    $totalEntries = $entryIndices.Count
    $showCount = [Math]::Min(10, $totalEntries)
    Show-BoxHeader -Title "Latest Flash Thoughts (showing $showCount of $totalEntries)" -Width 74
    Write-Host ''

    if ($totalEntries -eq 0) {
        Write-Host (C $script:Pal.Muted "  (empty $($S.Em) run 'flash <idea>' or Ctrl+Alt+F to jot one down)")
        Write-Host ''
        return
    }

    $firstEntryRecIdx = $entryIndices[$totalEntries - $showCount]
    $startIdx = $firstEntryRecIdx
    if ($startIdx -gt 0 -and $records[$startIdx - 1].Type -eq 'Header') {
        $startIdx--
    }

    for ($i = $startIdx; $i -lt $records.Count; $i++) {
        $rec = $records[$i]
        if ($rec.Type -eq 'Header') {
            Write-Host ('  ' + (C ('1;' + $script:Pal.Violet) $rec.Lines[0]))
        } else {
            foreach ($line in $rec.Lines) {
                if ($line -match '^(\[\d{2}-\d{2}-\d{4} \d{2}:\d{2}\])(.*)$') {
                    Write-Host ('  ' + (C $script:Pal.Cyan $Matches[1]) + $Matches[2])
                } else {
                    Write-Host ('  ' + $line)
                }
            }
        }
    }
    Write-Host ''
}

function Strip-OuterCodeFence {
    param([string]$NormalizedText)
    $trimmed = $NormalizedText.Trim()
    if ([string]::IsNullOrEmpty($trimmed)) { return '' }
    $lines = $trimmed.Split("`n")
    if ($lines.Length -ge 2 -and $lines[0] -match '^(`{3,})[^\n]*$') {
        $openLen = $Matches[1].Length
        if ($lines[$lines.Length - 1] -match '^(`{3,})\s*$') {
            $closeLen = $Matches[1].Length
            if ($closeLen -ge $openLen) {
                if ($lines.Length -eq 2) { return '' }
                return ($lines[1..($lines.Length - 2)] -join "`n")
            }
        }
    }
    return $trimmed
}

function Test-BytesPrefix {
    param([byte[]]$Data, [byte[]]$Prefix)
    if ($Data.Length -lt $Prefix.Length) { return $false }
    for ($i = 0; $i -lt $Prefix.Length; $i++) {
        if ($Data[$i] -ne $Prefix[$i]) { return $false }
    }
    return $true
}

function Format-PreviewLine {
    param([string]$Line, [int]$MaxLen = 92)
    if ($Line.Length -le $MaxLen) { return $Line }
    return $Line.Substring(0, $MaxLen - 1) + $script:Sym.Ellip
}

function Invoke-FlashAi {
    param([string]$FlashPath, [string]$BackupPath)
    $S = $script:Sym
    $snapBytes = Read-BytesRetry -Path $FlashPath
    $snapHash  = Get-Sha256Hex -Bytes $snapBytes
    $snapText  = ConvertFrom-Utf8Bytes -Bytes $snapBytes

    if ([string]::IsNullOrWhiteSpace($snapText)) {
        Write-Host (C $script:Pal.Amber "  ! Nothing in flash.txt to sort.")
        return
    }

    $snapBody = ($snapText -replace "\r\n?", "`n").TrimEnd("`n")
    $snapLines = Get-LineCount $snapBody

    $bundle = @(
        'Group all lines below under clean === PROJECT / TOPIC === headings.'
        'CRITICAL: Do NOT change, rewrite, fix, or drop a single word, letter, typo, timestamp, or indented continuation line.'
        'Merge the Mobile/Keep notes into the right sections verbatim.'
        'Output ONLY the sorted list inside one clean 4-backtick code fence.'
        ''
        '=== CURRENT FLASH.TXT ==='
        $snapBody
        ''
        '=== MOBILE / KEEP NOTES (paste below if any) ==='
    ) -join "`n"

    $outHash = Get-Sha256Hex -Bytes ($script:Utf8NoBom.GetBytes($bundle.Trim()))

    try {
        Set-Clipboard -Value $bundle
    } catch {
        Write-Host (C $script:Pal.Red "  $($S.Cross) Clipboard copy failed: $($_.Exception.Message)")
        $script:ExitCode = 1
        return
    }

    Show-BoxHeader -Title "FLASH -ai  $($S.Mid)  Verbatim Sorter Bundle Copied ($snapLines lines)" -Width 74
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Cyan "$($S.Check) Copied prompt + flash.txt to clipboard."))
    Write-Host ('  ' + (C $script:Pal.Muted '  Paste into your AI (+ any Mobile/Keep notes), then copy its sorted block.'))

    if ([Console]::IsInputRedirected) {
        Write-Host ''
        return
    }

    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold '[R]') + ' Replace flash.txt from clipboard  ' + (C $script:Pal.Muted $S.Mid) + '  ' + (C $script:Pal.Bold '[C]') + ' Backup & clear  ' + (C $script:Pal.Muted $S.Mid) + '  ' + (C $script:Pal.Bold '[Enter/Esc]') + ' Exit')

    while ($true) {
        $key = $null
        try {
            $key = [Console]::ReadKey($true)
        } catch {
            Write-Host (C $script:Pal.Muted '  Exited.')
            return
        }

        if ($key.Key -eq [ConsoleKey]::Enter -or $key.Key -eq [ConsoleKey]::Escape -or $key.Key -eq [ConsoleKey]::Q) {
            Write-Host (C $script:Pal.Muted '  Exited without modifying flash.txt.')
            return
        }

        if ($key.Key -eq [ConsoleKey]::C) {
            Write-Host ''
            $cleared = Invoke-FlashClear -FlashPath $FlashPath -BackupPath $BackupPath
            if ($cleared) { return }
            Write-Host ('  ' + (C $script:Pal.Bold '[R]') + ' Replace  ' + (C $script:Pal.Muted $S.Mid) + '  ' + (C $script:Pal.Bold '[C]') + ' Clear  ' + (C $script:Pal.Muted $S.Mid) + '  ' + (C $script:Pal.Bold '[Enter/Esc]') + ' Exit')
            continue
        }

        if ($key.Key -eq [ConsoleKey]::R) {
            Write-Host ''
            $clipRaw = $null
            try {
                $clipRaw = Get-Clipboard -Raw
            } catch {
                Write-Host (C $script:Pal.Amber "  ! Clipboard read failed: $($_.Exception.Message)")
                continue
            }
            if ([string]::IsNullOrWhiteSpace($clipRaw)) {
                Write-Host (C $script:Pal.Amber "  ! Clipboard is empty $($S.Em) copy the AI output first.")
                continue
            }

            $clipNorm = $clipRaw.TrimStart([char]0xFEFF) -replace "\r\n?", "`n"
            $clipTrimHash = Get-Sha256Hex -Bytes ($script:Utf8NoBom.GetBytes($clipNorm.Trim()))
            if ($clipTrimHash -eq $outHash -or $clipNorm.Contains('=== CURRENT FLASH.TXT ===')) {
                Write-Host (C $script:Pal.Amber "  ! Clipboard still holds the outgoing -ai bundle $($S.Em) copy AI output first")
                continue
            }

            $stripped = Strip-OuterCodeFence -NormalizedText $clipNorm
            if ([string]::IsNullOrWhiteSpace($stripped)) {
                Write-Host (C $script:Pal.Amber '  ! Clipboard content is empty after removing outer code fence.')
                continue
            }

            $finalText = $stripped.TrimEnd("`n") + "`n"

            $liveBytes = Read-BytesRetry -Path $FlashPath
            $liveHash  = Get-Sha256Hex -Bytes $liveBytes
            $liveText  = ConvertFrom-Utf8Bytes -Bytes $liveBytes
            $liveLines = Get-LineCount $liveText
            $preservedTailLines = 0

            if ($liveHash -ne $snapHash) {
                if ($liveBytes.Length -gt $snapBytes.Length -and (Test-BytesPrefix -Data $liveBytes -Prefix $snapBytes)) {
                    $tailLen = $liveBytes.Length - $snapBytes.Length
                    $tailBytes = New-Object byte[] $tailLen
                    [System.Buffer]::BlockCopy($liveBytes, $snapBytes.Length, $tailBytes, 0, $tailLen)
                    $liveTail = ($script:Utf8Read.GetString($tailBytes) -replace "\r\n?", "`n").TrimStart("`n")
                    if (-not [string]::IsNullOrWhiteSpace($liveTail)) {
                        $preservedTailLines = Get-LineCount $liveTail
                        $finalText = $finalText.TrimEnd("`n") + "`n`n" + $liveTail.TrimEnd("`n") + "`n"
                        Write-Host (C $script:Pal.Cyan "  $($S.Dot) Preserving $preservedTailLines new line(s) captured while waiting.")
                    }
                } else {
                    Write-Host (C $script:Pal.Amber "  ! flash.txt was modified mid-file while waiting $($S.Em) review preview carefully.")
                }
            }

            $newLines = Get-LineCount $finalText
            $tailNote = if ($preservedTailLines -gt 0) { " (includes $preservedTailLines preserved tail line(s))" } else { '' }
            Write-Host ("  " + (C $script:Pal.Bold "Current: $liveLines lines $($S.Arrow) New: $newLines lines") + (C $script:Pal.Cyan $tailNote))

            $nonEmpty = New-Object System.Collections.Generic.List[string]
            foreach ($ln in ($finalText.TrimEnd("`n").Split("`n"))) {
                if (-not [string]::IsNullOrWhiteSpace($ln)) { $nonEmpty.Add($ln) }
            }
            Write-Host (C $script:Pal.Muted ('  ' + ([string]::new($S.H, 52))))
            if ($nonEmpty.Count -le 4) {
                foreach ($ln in $nonEmpty) {
                    Write-Host ('    ' + (C $script:Pal.Muted (Format-PreviewLine $ln)))
                }
            } else {
                Write-Host ('    ' + (C $script:Pal.Muted (Format-PreviewLine $nonEmpty[0])))
                Write-Host ('    ' + (C $script:Pal.Muted (Format-PreviewLine $nonEmpty[1])))
                Write-Host ('    ' + (C $script:Pal.Dim "  $($S.Ellip) ($($nonEmpty.Count - 4) more non-empty lines)"))
                Write-Host ('    ' + (C $script:Pal.Muted (Format-PreviewLine $nonEmpty[$nonEmpty.Count - 2])))
                Write-Host ('    ' + (C $script:Pal.Muted (Format-PreviewLine $nonEmpty[$nonEmpty.Count - 1])))
            }
            Write-Host (C $script:Pal.Muted ('  ' + ([string]::new($S.H, 52))))

            if ($liveLines -gt 0 -and $newLines -lt [Math]::Floor($liveLines * 0.5)) {
                Write-Host (C ('1;' + $script:Pal.Amber) "  ! Shrink alert: new content ($newLines lines) is under 50% of current ($liveLines lines)!")
            }

            $resp = $null
            try {
                $resp = Read-Host '  Replace flash.txt? (backs up to flash.bak) [y/N]'
            } catch {
                $resp = $null
            }
            if ($null -ne $resp -and $resp.Trim([char]0xFEFF, ' ', "`t") -match '^y(es)?$') {
                Write-BytesAtomic -Path $BackupPath -Bytes $liveBytes
                Write-FileAtomic -Path $FlashPath -Content $finalText
                Write-Host (C $script:Pal.Green "  $($S.Check) Replaced flash.txt ($newLines lines; backup saved to flash.bak).")
                return
            }

            Write-Host (C $script:Pal.Muted "  Cancelled $($S.Em) staying in menu.")
            Write-Host ('  ' + (C $script:Pal.Bold '[R]') + ' Replace  ' + (C $script:Pal.Muted $S.Mid) + '  ' + (C $script:Pal.Bold '[C]') + ' Clear  ' + (C $script:Pal.Muted $S.Mid) + '  ' + (C $script:Pal.Bold '[Enter/Esc]') + ' Exit')
        }
    }
}

function Invoke-FlashUndo {
    param([string]$FlashPath, [string]$BackupPath)
    $S = $script:Sym
    if (-not (Test-Path -LiteralPath $BackupPath -PathType Leaf)) {
        Write-Host (C $script:Pal.Amber "  ! No flash.bak found $($S.Em) nothing to undo.")
        return
    }
    $flashBytes = if (Test-Path -LiteralPath $FlashPath -PathType Leaf) { Read-BytesRetry -Path $FlashPath } else { [byte[]]@() }
    $bakBytes   = Read-BytesRetry -Path $BackupPath
    $flashLines = Get-LineCount (ConvertFrom-Utf8Bytes -Bytes $flashBytes)
    $bakLines   = Get-LineCount (ConvertFrom-Utf8Bytes -Bytes $bakBytes)

    Write-Host ("  " + (C $script:Pal.Cyan "flash.txt ($flashLines lines)") + " $($S.Swap) " + (C $script:Pal.Violet "flash.bak ($bakLines lines)"))
    $resp = $null
    try {
        $resp = Read-Host '  Swap flash.txt and flash.bak? [y/N]'
    } catch {
        $resp = $null
    }
    if ($null -eq $resp -or $resp.Trim([char]0xFEFF, ' ', "`t") -notmatch '^y(es)?$') {
        Write-Host (C $script:Pal.Muted '  Aborted.')
        return
    }

    Swap-FilesAtomic -PathA $FlashPath -PathB $BackupPath
    Write-Host (C $script:Pal.Green "  $($S.Check) Swapped flash.txt ($bakLines lines) $($S.Swap) flash.bak ($flashLines lines).")
}

function Main {
    $a = $script:CliArgs
    $S = $script:Sym

    # Help check before creating storage directory or flash.txt
    if ($a.Count -eq 1 -and $a[0] -match '^(-h|--help|-help|/\?|-\?)$') {
        Show-FlashHelp
        return
    }

    $dir = if (-not [string]::IsNullOrWhiteSpace($env:FLASH_DIR)) {
        $env:FLASH_DIR.Trim()
    } else {
        Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'FlashThoughts'
    }
    $flash  = Join-Path $dir 'flash.txt'
    $backup = Join-Path $dir 'flash.bak'

    if (-not (Test-Path -LiteralPath $dir))   { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $flash)) { [System.IO.File]::WriteAllText($flash, '', $script:Utf8NoBom) }

    if ($a.Count -eq 0) {
        if ($null -ne $script:PipeInput) {
            Add-FlashEntry -FlashPath $flash -RawText $script:PipeInput
            return
        }
        if ([Console]::IsInputRedirected) {
            Add-FlashEntry -FlashPath $flash -RawText (Read-RedirectedStdin)
            return
        }
        if ($script:ExpectingInput) {
            Add-FlashEntry -FlashPath $flash -RawText ''
            return
        }

        Show-LatestThoughts -FlashPath $flash
        return
    }

    if ($a.Count -eq 1) {
        if ($a[0] -eq '-n') {
            Write-Host (C $script:Pal.Amber '  ! Nothing to save.')
            return
        }
        switch -Regex ($a[0]) {
            '^-o$' { Open-NoteFile -Path $flash; return }
            '^-i$' {
                Write-Host (C $script:Pal.Cyan '  Enter multi-line thought (empty line to save, Ctrl+C to cancel):')
                $buf = New-Object System.Collections.Generic.List[string]
                $cancelled = $false
                while ($true) {
                    $line = $null
                    try {
                        $line = Read-Host
                    } catch {
                        $cancelled = $true
                        break
                    }
                    if ($null -eq $line) {
                        $cancelled = $true
                        break
                    }
                    if ($line -eq '') { break }
                    $buf.Add($line)
                }
                if ($cancelled) {
                    Write-Host (C $script:Pal.Amber '  Cancelled.')
                    return
                }
                Add-FlashEntry -FlashPath $flash -RawText ($buf -join "`n")
                return
            }
            '^-p$' {
                $clip = ''
                try {
                    $clip = Get-Clipboard -Raw
                } catch {
                    Write-Host (C $script:Pal.Red "  $($S.Cross) Clipboard read failed: $($_.Exception.Message)")
                    $script:ExitCode = 1
                    return
                }
                if ([string]::IsNullOrWhiteSpace($clip)) {
                    Write-Host (C $script:Pal.Amber '  ! Clipboard is empty.')
                    return
                }
                Add-FlashEntry -FlashPath $flash -RawText $clip
                return
            }
            '^-raw$' {
                $bytes = Read-BytesRetry -Path $flash
                $rawText = ConvertFrom-Utf8Bytes -Bytes $bytes
                if ([string]::IsNullOrWhiteSpace($rawText)) {
                    Write-Host (C $script:Pal.Amber "  ! flash.txt is empty $($S.Em) nothing copied.")
                    return
                }
                try {
                    Set-Clipboard -Value $rawText
                    $lines = Get-LineCount $rawText
                    Write-Host (C $script:Pal.Green "  $($S.Check) Copied raw flash.txt to clipboard ($lines lines).")
                } catch {
                    Write-Host (C $script:Pal.Red "  $($S.Cross) Clipboard copy failed: $($_.Exception.Message)")
                    $script:ExitCode = 1
                }
                return
            }
            '^-clear$' {
                [void](Invoke-FlashClear -FlashPath $flash -BackupPath $backup)
                return
            }
            '^-undo$' {
                Invoke-FlashUndo -FlashPath $flash -BackupPath $backup
                return
            }
            '^-ai$' {
                Invoke-FlashAi -FlashPath $flash -BackupPath $backup
                return
            }
        }
    }

    # Literal note capture (strip optional '-n' escape prefix)
    $noteParts = if ($a[0] -eq '-n' -and $a.Count -gt 1) { $a[1..($a.Count - 1)] } else { $a }
    $noteText  = ($noteParts | ForEach-Object { "$_" }) -join ' '
    Add-FlashEntry -FlashPath $flash -RawText $noteText
}

try {
    Main
} catch {
    Write-Host (C $script:Pal.Red "  $($script:Sym.Cross) $($_.Exception.Message)")
    $script:ExitCode = 1
} finally {
    if ($null -ne $origOutEnc) { try { [Console]::OutputEncoding = $origOutEnc } catch {} }
    if ($null -ne $origInEnc)  { try { [Console]::InputEncoding  = $origInEnc  } catch {} }
}
exit $script:ExitCode
