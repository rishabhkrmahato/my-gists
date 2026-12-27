# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    tre - Universal, 100% read-only Windows PowerShell 5.1+ folder snapshotter & Explorer SendTo tool.
.DESCRIPTION
    Scans any folder strictly read-only (never modifies, moves, renames, or reads scanned file contents)
    and exports AI-optimized Markdown (default), lean single-file AG Dark/Light + Brass Apache-style HTML
    index, classic Unicode trees, or JSON. Supports universal & dev ignore presets, symlink/junction loop
    protection (cloud placeholder safe), extension stats, directory folding, clipboard size guarding, and
    Explorer SendTo integration.
.PARAMETER Path
    Target directory to snapshot (default: current directory '.').
.PARAMETER Md
    Export AI-optimized Markdown tree (default format).
.PARAMETER Html
    Export lean single-file AG Dark/Light + Brass Apache-style HTML index and open in default browser.
.PARAMETER Tree
    Export classic Unicode box-drawing tree.
.PARAMETER Json
    Export compact JSON tree and stats payload.
.PARAMETER Dev
    Extend universal ignores with build/artifact folders (dist, build, out, target, obj, etc.).
.PARAMETER All
    Disable all built-in file and folder ignores (still never recurses into reparse points).
.PARAMETER Depth
    Maximum directory depth to traverse (0 = unlimited; alias: -L).
.PARAMETER OnlyDirs
    Show directories only (alias: -D).
.PARAMETER Exclude
    Wildcard pattern(s) to exclude by name or relative path (alias: -X).
.PARAMETER Include
    Wildcard pattern(s) for files to include; prunes empty branches (alias: -I).
.PARAMETER Fold
    Collapse single-child directory chains (a/b/c).
.PARAMETER NoHidden
    Exclude entries with the Hidden file attribute.
.PARAMETER HideIgnored
    Omit ignored directories completely instead of showing [ignored] placeholders.
.PARAMETER Sizes
    Show file and recursive folder sizes inline (alias: -S).
.PARAMETER Dates
    Show last-modified dates inline.
.PARAMETER FullPath
    Show full unmasked paths instead of replacing USERPROFILE with ~.
.PARAMETER Cap
    Maximum number of tree entries before truncation (default: 25000; 0 = unlimited).
.PARAMETER Save
    Save output file to TRE_OUT_DIR or %USERPROFILE%\Downloads.
.PARAMETER Out
    Explicit output file path or destination directory (implies -Save; alias: -O).
.PARAMETER Open
    Save and open output in editor/browser (implies -Save).
.PARAMETER NoOpen
    Do not auto-open generated HTML in default browser.
.PARAMETER Reveal
    Save and select output file in File Explorer (implies -Save).
.PARAMETER Print
    Output raw payload directly to stdout with zero banners or ANSI codes.
.PARAMETER NoClip
    Skip copying MD/Tree/JSON output to the Windows clipboard.
.PARAMETER Menu
    Open the interactive TUI snapshot configurator (alias: -M).
.PARAMETER SendTo
    Explorer SendTo workflow (presents 4-choice snapshot prompt).
.PARAMETER InstallSendTo
    Install "Snapshot Tree (tre).lnk" into the Windows SendTo menu.
.PARAMETER UninstallSendTo
    Remove "Snapshot Tree (tre).lnk" from the Windows SendTo menu.
.PARAMETER Help
    Display the TrueColor command reference and cheat sheet (alias: -h).
.EXAMPLE
    tre
.EXAMPLE
    tre C:\Projects\app -Dev -Sizes -Fold
.EXAMPLE
    tre . -Html
.EXAMPLE
    tre . -Print -Depth 2
.EXAMPLE
    tre -InstallSendTo
#>
param(
    [Parameter(Position = 0)]
    [string]$Path = '.',

    [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs,

    [switch]$Md,
    [switch]$Html,
    [switch]$Tree,
    [switch]$Json,

    [switch]$Dev,
    [switch]$All,

    [Alias('L')]
    [int]$Depth = 0,

    [Alias('D')]
    [switch]$OnlyDirs,

    [Alias('X')]
    [string[]]$Exclude,

    [Alias('I')]
    [string[]]$Include,

    [switch]$Fold,
    [switch]$NoHidden,
    [switch]$HideIgnored,

    [Alias('S')]
    [switch]$Sizes,

    [switch]$Dates,
    [switch]$FullPath,
    [int]$Cap = 25000,

    [switch]$Save,

    [Alias('O')]
    [string]$Out,

    [switch]$Open,
    [switch]$NoOpen,
    [switch]$Reveal,
    [switch]$Print,
    [switch]$NoClip,

    [Alias('M')]
    [switch]$Menu,

    [switch]$SendTo,
    [switch]$InstallSendTo,
    [switch]$UninstallSendTo,

    [Alias('h')]
    [switch]$Help
)

$origOutEnc = [Console]::OutputEncoding
$origInEnc  = [Console]::InputEncoding
try {
    $script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [Console]::OutputEncoding = $script:Utf8NoBom
    [Console]::InputEncoding  = $script:Utf8NoBom
} catch {
    $script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
}

$script:ExitCode = 0
$script:PathExplicit = $PSBoundParameters.ContainsKey('Path')
$script:UseColor = $false
try {
    if (-not [Console]::IsOutputRedirected) {
        if ($Host.UI.SupportsVirtualTerminal) { $script:UseColor = $true }
        elseif ($env:WT_SESSION -or $env:TERM_PROGRAM) { $script:UseColor = $true }
    }
} catch {}
$script:Esc = [char]27

$script:Sym = @{
    Dot    = [char]0x25CF
    Check  = [char]0x2713
    Cross  = [char]0x2717
    Arrow  = [char]0x2192
    Mid    = [char]0x00B7
    EmDash = [char]0x2014
    TL     = [char]0x256D
    TR     = [char]0x256E
    BL     = [char]0x2570
    BR     = [char]0x256F
    H      = [char]0x2500
    V      = [char]0x2502
    TreeBr = ([string][char]0x251C + [string][char]0x2500 + [string][char]0x2500 + ' ')
    TreeEn = ([string][char]0x2514 + [string][char]0x2500 + [string][char]0x2500 + ' ')
    TreeVt = ([string][char]0x2502 + '   ')
    TreeSp = '    '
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

$script:NoiseFiles = @(
    'Thumbs.db', 'desktop.ini', '.DS_Store'
)

$script:UniversalIgnoreDirs = @(
    '$RECYCLE.BIN', 'System Volume Information', '.git', 'node_modules',
    '.venv', '__pycache__', '.gradle', '.idea', '.vs', '.next', '.nuxt',
    '.turbo', '.cache', '.pytest_cache', '.mypy_cache', '.wrangler',
    '.ruff_cache', '.astro'
)

$script:DevIgnoreDirs = @(
    'dist', 'build', 'out', 'target', 'obj', 'coverage', 'venv', 'vendor',
    '.svelte-kit', '.dart_tool', '.parcel-cache', '.angular', '.tox'
)

function C {
    param([string]$Style, [string]$Text)
    if (-not $script:UseColor -or [string]::IsNullOrEmpty($Text)) { return $Text }
    return "$($script:Esc)[${Style}m$Text$($script:Esc)[0m"
}

function ConvertTo-Win32Arg {
    param([AllowEmptyString()][string]$Arg)
    if ($null -eq $Arg -or $Arg -eq '') { return '""' }
    if ($Arg -notmatch '[\s"]') { return $Arg }
    return '"' + ($Arg -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Initialize-TreWin32 {
    if ('TreWin32' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class TreWin32 {
    public const uint TAG_INVALID     = 0xFFFFFFFFu;
    public const uint TAG_MOUNT_POINT = 0xA0000003u;
    public const uint TAG_SYMLINK     = 0xA000000Cu;
    public const uint TAG_LX_SYMLINK  = 0xA000001Du;

    private static readonly IntPtr INVALID_HANDLE_VALUE = new IntPtr(-1);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct WIN32_FIND_DATAW {
        public uint dwFileAttributes;
        public System.Runtime.InteropServices.ComTypes.FILETIME ftCreationTime;
        public System.Runtime.InteropServices.ComTypes.FILETIME ftLastAccessTime;
        public System.Runtime.InteropServices.ComTypes.FILETIME ftLastWriteTime;
        public uint nFileSizeHigh;
        public uint nFileSizeLow;
        public uint dwReserved0;
        public uint dwReserved1;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
        public string cFileName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 14)]
        public string cAlternateFileName;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr FindFirstFileW(string lpFileName, out WIN32_FIND_DATAW lpFindFileData);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool FindClose(IntPtr hFindFile);

    public static uint GetReparseTag(string path) {
        if (string.IsNullOrEmpty(path)) return TAG_INVALID;
        string p = path;
        if (p.Length >= 248 && !p.StartsWith(@"\\?\", StringComparison.Ordinal)) {
            p = p.StartsWith(@"\\", StringComparison.Ordinal)
                ? @"\\?\UNC\" + p.Substring(2)
                : @"\\?\" + p;
        }
        WIN32_FIND_DATAW data;
        IntPtr h = FindFirstFileW(p, out data);
        if (h == INVALID_HANDLE_VALUE) return TAG_INVALID;
        try {
            return data.dwReserved0;
        } finally {
            FindClose(h);
        }
    }
}
'@
}

function Test-IsLinkReparsePoint {
    param([string]$FullPath)
    $p = $FullPath.TrimEnd('\')
    if ($p -match '^[A-Za-z]:$') { return $false }
    Initialize-TreWin32
    $tag = [TreWin32]::GetReparseTag($p)
    if ($tag -eq [TreWin32]::TAG_INVALID) { return $true }
    return (
        $tag -eq [TreWin32]::TAG_SYMLINK -or
        $tag -eq [TreWin32]::TAG_MOUNT_POINT -or
        $tag -eq [TreWin32]::TAG_LX_SYMLINK
    )
}

function Read-Trimmed {
    param([string]$Prompt)
    $v = Read-Host $Prompt
    if ($null -eq $v) { return '' }
    return $v.Trim()
}

function Format-Bytes {
    param([long]$Bytes)
    if ($Bytes -lt 1024) { return "$Bytes B" }
    if ($Bytes -lt 1048576) { return ('{0:N1} KB' -f ($Bytes / 1024.0)) }
    if ($Bytes -lt 1073741824) { return ('{0:N2} MB' -f ($Bytes / 1048576.0)) }
    return ('{0:N2} GB' -f ($Bytes / 1073741824.0))
}

function Clean-InputPath {
    param([string]$InputPath)
    if ([string]::IsNullOrWhiteSpace($InputPath)) { return '' }
    $p = $InputPath.Trim()
    $prev = ''
    while ($p -ne $prev) {
        $prev = $p
        $p = $p.Trim()
        if ($p.StartsWith('"') -or $p.StartsWith("'")) { $p = $p.Substring(1) }
        if ($p.EndsWith('"') -or $p.EndsWith("'")) { $p = $p.Substring(0, $p.Length - 1) }
    }
    $p = $p.Trim()
    if ([string]::IsNullOrWhiteSpace($p)) { return '' }
    if (-not [string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
        if ($p -eq '~') {
            $p = $env:USERPROFILE
        } elseif ($p.StartsWith('~/') -or $p.StartsWith('~\')) {
            $rest = $p.Substring(2)
            $p = if ([string]::IsNullOrWhiteSpace($rest)) { $env:USERPROFILE } else { Join-Path $env:USERPROFILE $rest }
        }
    }
    $p = $p -replace '/', '\'
    if ($p -match '^[A-Za-z]:\\*$') {
        return ($p.Substring(0, 2) + '\')
    }
    if ($p -match '^(\\\\[^\\]+\\[^\\]+)\\*$') {
        return $Matches[1]
    }
    return $p.TrimEnd('\')
}

function Resolve-TargetDirectory {
    param([string]$InputPath)
    $cleaned = Clean-InputPath -InputPath $InputPath
    if ([string]::IsNullOrWhiteSpace($cleaned)) {
        return [pscustomobject]@{ Ok = $false; FullPath = ''; Error = 'Target path is empty.' }
    }

    $full = $null
    try {
        if ($cleaned -match '^[A-Za-z]:$') {
            $full = $cleaned + '\'
        } elseif ([System.IO.Path]::IsPathRooted($cleaned)) {
            $full = [System.IO.Path]::GetFullPath($cleaned)
        } else {
            $cwd = (Get-Location).ProviderPath
            $combined = [System.IO.Path]::Combine($cwd, $cleaned)
            $full = [System.IO.Path]::GetFullPath($combined)
        }
    } catch {
        return [pscustomobject]@{ Ok = $false; FullPath = $cleaned; Error = "Invalid path '$cleaned': $($_.Exception.Message)" }
    }

    if ($full -match '^[A-Za-z]:\\+$') {
        $full = $full.Substring(0, 2) + '\'
    } elseif ($full -match '^(\\\\[^\\]+\\[^\\]+)\\*$') {
        $full = $Matches[1]
    } else {
        $full = $full.TrimEnd('\')
    }

    if ([System.IO.File]::Exists($full)) {
        return [pscustomobject]@{ Ok = $false; FullPath = $full; Error = "Target is a file, not a directory: $full" }
    }
    if (-not [System.IO.Directory]::Exists($full)) {
        return [pscustomobject]@{ Ok = $false; FullPath = $full; Error = "Directory not found: $full" }
    }
    return [pscustomobject]@{ Ok = $true; FullPath = $full; Error = '' }
}

function Format-DisplayPath {
    param([string]$FullPath, [switch]$KeepFull)
    if ($KeepFull -or [string]::IsNullOrWhiteSpace($FullPath)) { return $FullPath }
    $homeDir = $env:USERPROFILE
    if ([string]::IsNullOrWhiteSpace($homeDir)) { return $FullPath }
    $homeNorm = $homeDir.TrimEnd('\')
    if ($FullPath.Equals($homeNorm, [System.StringComparison]::OrdinalIgnoreCase)) {
        return '~'
    }
    if ($FullPath.StartsWith($homeNorm + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return '~' + $FullPath.Substring($homeNorm.Length)
    }
    return $FullPath
}

function Get-SafeDisplayName {
    param([string]$FullPath)
    if ($FullPath -match '^([A-Za-z]):\\$') {
        return "Drive-$($Matches[1].ToUpperInvariant())"
    }
    $leaf = [System.IO.Path]::GetFileName($FullPath.TrimEnd('\'))
    if ([string]::IsNullOrWhiteSpace($leaf)) { return $FullPath }
    return $leaf
}

function Get-SanitizedFileStem {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return 'root' }
    $invalid = [System.IO.Path]::GetInvalidFileNameChars()
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Name.ToCharArray()) {
        if ($invalid -contains $ch -or [char]::IsWhiteSpace($ch) -or $ch -eq ':') {
            [void]$sb.Append('-')
        } else {
            [void]$sb.Append($ch)
        }
    }
    $clean = ($sb.ToString() -replace '-{2,}', '-').Trim('-')
    if ([string]::IsNullOrWhiteSpace($clean)) { return 'root' }
    return $clean
}

function Get-DefaultSaveDir {
    if (-not [string]::IsNullOrWhiteSpace($env:TRE_OUT_DIR)) {
        $cand = Clean-InputPath -InputPath $env:TRE_OUT_DIR
        if (-not [string]::IsNullOrWhiteSpace($cand)) {
            if ([System.IO.Path]::IsPathRooted($cand)) { return $cand }
            return [System.IO.Path]::GetFullPath([System.IO.Path]::Combine((Get-Location).ProviderPath, $cand))
        }
    }
    return (Join-Path $env:USERPROFILE 'Downloads')
}

function Resolve-SaveFilePath {
    param(
        [string]$RootName,
        [string]$Format,
        [string]$ExplicitOut
    )
    $extMap = @{ Md = 'md'; Html = 'html'; Tree = 'txt'; Json = 'json' }
    $ext = $extMap[$Format]
    $stamp = Get-Date -Format 'dd-MM-yyyy_HHmmss'
    $stem = Get-SanitizedFileStem -Name $RootName
    $autoName = "tre_${stem}_${stamp}.${ext}"

    if (-not [string]::IsNullOrWhiteSpace($ExplicitOut)) {
        $cleaned = Clean-InputPath -InputPath $ExplicitOut
        $cwd = (Get-Location).ProviderPath
        $fullOut = if ([System.IO.Path]::IsPathRooted($cleaned)) {
            [System.IO.Path]::GetFullPath($cleaned)
        } else {
            [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($cwd, $cleaned))
        }
        if ([System.IO.Directory]::Exists($fullOut) -or $ExplicitOut.Trim().EndsWith('\') -or $ExplicitOut.Trim().EndsWith('/')) {
            return (Join-Path $fullOut $autoName)
        }
        if (-not [System.IO.Path]::HasExtension($fullOut)) {
            return ($fullOut + '.' + $ext)
        }
        return $fullOut
    }

    $dir = Get-DefaultSaveDir
    return (Join-Path $dir $autoName)
}

function Write-Utf8NoBomFile {
    param([string]$FilePath, [string]$Content)
    $fullDest = [System.IO.Path]::GetFullPath($FilePath)
    $parent = [System.IO.Path]::GetDirectoryName($fullDest)
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not [System.IO.Directory]::Exists($parent)) {
        [void][System.IO.Directory]::CreateDirectory($parent)
    }
    $normalized = $Content -replace "`r`n", "`n" -replace "`r", "`n"
    $leaf = [System.IO.Path]::GetFileName($fullDest)
    $hex = [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $tmpPath = Join-Path $parent ".$leaf.$hex.tmp"
    try {
        [System.IO.File]::WriteAllText($tmpPath, $normalized, $script:Utf8NoBom)
        if ([System.IO.File]::Exists($fullDest)) {
            try {
                [System.IO.File]::Replace($tmpPath, $fullDest, [NullString]::Value, $true)
            } catch [System.IO.IOException] {
                [System.IO.File]::Delete($fullDest)
                [System.IO.File]::Move($tmpPath, $fullDest)
            }
        } else {
            [System.IO.File]::Move($tmpPath, $fullDest)
        }
    } finally {
        if ([System.IO.File]::Exists($tmpPath)) {
            try { [System.IO.File]::Delete($tmpPath) } catch {}
        }
    }
}

function Show-HeaderCard {
    param([string]$Subtitle = 'Universal Read-Only Folder Snapshotter')
    $S = $script:Sym
    $w = 74
    $horiz = [string]::new($S.H, $w)
    $leftText = "  TRE  $($S.Mid)  $Subtitle"
    $rightText = '100% Read-Only'
    $gap = $w - $leftText.Length - $rightText.Length - 2
    if ($gap -lt 1) { $gap = 1 }
    $padGap = ' ' * $gap

    Write-Host ''
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    Write-Host (
        (C $script:Pal.Cyan "  $($S.V)") +
        (C $script:Pal.Bold $leftText) +
        $padGap +
        (C $script:Pal.Green $rightText) +
        '  ' +
        (C $script:Pal.Cyan $S.V)
    )
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ''
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    $w = 74
    $horiz = [string]::new($S.H, $w)
    Write-Host ''
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  TRE  $($S.Mid)  Universal Read-Only Folder Snapshotter"
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($w)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'USAGE'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'tre [path] [flags]          '), 'Snapshot folder (default: CWD, AI Markdown -> clipboard)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'tre -Menu  (-M)             '), 'Interactive TUI configurator for target, format & options')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'tre <path> -Html            '), 'Generate single-file AG Dark/Light + Brass HTML index and open it')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'FORMATS'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Violet '-Md     (default)  '), 'AI-optimized Markdown with header stats & fenced tree')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Violet '-Html              '), 'Lean AG Dark/Light + Brass Apache-style HTML index')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Violet '-Tree              '), 'Classic Unicode box-drawing directory tree')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Violet '-Json              '), 'Compact JSON tree + metadata + extension histogram')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'FILTERS & PRESETS'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Dev               '), 'Add build dirs (dist, build, out, target, obj, venv...)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-All               '), 'Ignore nothing (still never recurses into symlinks)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Depth (-L) <N>    '), 'Max directory depth (0 = unlimited)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-OnlyDirs (-D)     '), 'Show folders only (still rolls up folder stats)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Exclude (-X) <p>  '), 'Wildcard pattern(s) to exclude (comma-separated)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Include (-I) <p>  '), 'Include matching files only & prune empty branches')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Fold              '), 'Collapse single-child empty folder chains (a/b/c)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-NoHidden          '), 'Skip Hidden files and directories')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-HideIgnored       '), 'Omit ignored folders instead of showing [ignored]')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'OUTPUT & PRIVACY'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Sizes (-S)        '), 'Show file and recursive folder sizes')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Dates             '), 'Show last-modified dates (dd-MM-yyyy)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-FullPath          '), 'Keep full path instead of masking USERPROFILE to ~')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Cap <N>           '), 'Max tree entries before truncation (default: 25000; 0=off)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Save              '), 'Save to TRE_OUT_DIR or %USERPROFILE%\Downloads')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Out (-O) <path>   '), 'Explicit output file or folder (implies -Save)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Open / -NoOpen    '), 'Auto-open output file / suppress HTML auto-open')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Reveal            '), 'Select saved file in File Explorer (implies -Save)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-Print             '), 'Raw payload to stdout only (zero banners/ANSI)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green '-NoClip            '), 'Skip clipboard copy for MD / Tree / JSON')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'SHELL INTEGRATION'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Muted '-InstallSendTo     '), 'Add "Snapshot Tree (tre)" to Explorer SendTo')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Muted '-UninstallSendTo   '), 'Remove "Snapshot Tree (tre)" from Explorer SendTo')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Muted '-SendTo            '), 'SendTo 4-choice prompt (MD / HTML / Tree / Menu)')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre                                    '), (C $script:Pal.Muted '# AI Markdown of CWD -> clipboard'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre D:\Repo -Dev -Fold -S              '), (C $script:Pal.Muted '# Dev snapshot with folded chains & sizes'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre . -Html                            '), (C $script:Pal.Muted '# Save & open HTML directory index'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre . -I "*.ps1,*.cmd" -Tree -Print    '), (C $script:Pal.Muted '# Filtered pure stdout classic tree'))
    Write-Host ''
}

function Convert-PatternList {
    param([string[]]$RawList)
    $list = New-Object System.Collections.Generic.List[object]
    if ($null -eq $RawList) { return $list.ToArray() }
    foreach ($entry in $RawList) {
        if ([string]::IsNullOrWhiteSpace($entry)) { continue }
        $e = $entry.Trim().Trim('"', "'").Trim()
        if ([string]::IsNullOrWhiteSpace($e)) { continue }
        foreach ($part in ($e -split ',')) {
            $p = $part.Trim().Trim('"', "'").Trim()
            if ([string]::IsNullOrWhiteSpace($p)) { continue }
            $norm = $p -replace '/', '\'
            $hasSlash = ($norm.IndexOf('\') -ge 0)
            $pat = New-Object System.Management.Automation.WildcardPattern($norm, [System.Management.Automation.WildcardOptions]::IgnoreCase)
            $list.Add([pscustomobject]@{ Pattern = $pat; MatchRelPath = $hasSlash })
        }
    }
    return $list.ToArray()
}

function Test-PatternMatch {
    param(
        $CompiledPatterns,
        [string]$Name,
        [string]$RelPath
    )
    if ($null -eq $CompiledPatterns -or $CompiledPatterns.Count -eq 0) { return $false }
    foreach ($item in $CompiledPatterns) {
        $target = if ($item.MatchRelPath) { $RelPath } else { $Name }
        if ($item.Pattern.IsMatch($target)) { return $true }
    }
    return $false
}

function Get-NodeSnapshot {
    param(
        [string]$RootFull,
        [hashtable]$Config
    )

    $ignoredDirSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $noiseFileSet  = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $activeIgnores = New-Object System.Collections.Generic.List[string]

    if (-not $Config.All) {
        foreach ($f in $script:NoiseFiles) { [void]$noiseFileSet.Add($f) }
        foreach ($d in $script:UniversalIgnoreDirs) {
            [void]$ignoredDirSet.Add($d)
            $activeIgnores.Add($d)
        }
        if ($Config.Dev) {
            foreach ($d in $script:DevIgnoreDirs) {
                [void]$ignoredDirSet.Add($d)
                $activeIgnores.Add($d)
            }
        }
    }

    $excludeList = @(Convert-PatternList -RawList $Config.Exclude)
    $includeList = @(Convert-PatternList -RawList $Config.Include)
    $hasInclude  = ($includeList.Count -gt 0)

    $extMap = @{}
    $ctx = [pscustomobject]@{
        NodeCount    = 0
        Cap          = [int]$Config.Cap
        Truncated    = $false
        IgnoredCount = 0
        LinkCount    = 0
        ErrorCount   = 0
        ExtMap       = $extMap
    }

    $nameComparer = [System.StringComparer]::OrdinalIgnoreCase
    $needDates = $Config.Dates -or ($Config.Format -in @('Json', 'Html'))

    $rootInfo = [System.IO.DirectoryInfo]::new($RootFull)
    $rootMod = ''
    if ($needDates) {
        try { $rootMod = $rootInfo.LastWriteTime.ToString('dd-MM-yyyy HH:mm') } catch {}
    }

    $rootReparse = $false
    try { $rootReparse = (($rootInfo.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) } catch {}
    $rootTag = ''
    if ($rootReparse) {
        $isRootLink = $true
        try { $isRootLink = Test-IsLinkReparsePoint -FullPath $RootFull } catch { $isRootLink = $true }
        if ($isRootLink) {
            $rootTag = 'link'
            $ctx.LinkCount++
        }
    }

    function Walk-Directory {
        param(
            [System.IO.DirectoryInfo]$DirInfo,
            [string]$RelPrefix,
            [int]$Level
        )

        $children = New-Object System.Collections.Generic.List[object]
        $dirSize = [long]0
        $dirDc = [int]0
        $dirFc = [int]0

        $enumErr = ''
        try {
            $dirsList = New-Object System.Collections.Generic.List[System.IO.DirectoryInfo]
            $fileList = New-Object System.Collections.Generic.List[System.IO.FileInfo]

            foreach ($item in $DirInfo.EnumerateFileSystemInfos()) {
                $attrs = $item.Attributes
                if ($Config.NoHidden -and (($attrs -band [System.IO.FileAttributes]::Hidden) -ne 0)) {
                    continue
                }
                if ($item -is [System.IO.DirectoryInfo]) {
                    $dirsList.Add($item)
                } elseif ($item -is [System.IO.FileInfo]) {
                    if ($noiseFileSet.Contains($item.Name)) { continue }
                    $fileList.Add($item)
                }
            }
        } catch [System.UnauthorizedAccessException] {
            $enumErr = 'access denied'
        } catch [System.IO.PathTooLongException] {
            $enumErr = 'path too long'
        } catch [System.IO.IOException] {
            $enumErr = 'error'
        } catch {
            $enumErr = 'error'
        }

        if ($enumErr) {
            $ctx.ErrorCount++
            return [pscustomobject]@{
                Children = $children
                Size     = [long]0
                Dc       = 0
                Fc       = 0
                ErrorTag = $enumErr
            }
        }

        if ($dirsList.Count -gt 1) {
            $dirsList.Sort([System.Comparison[System.IO.DirectoryInfo]]{
                param($a, $b)
                return $nameComparer.Compare($a.Name, $b.Name)
            })
        }
        if ($fileList.Count -gt 1) {
            $fileList.Sort([System.Comparison[System.IO.FileInfo]]{
                param($a, $b)
                return $nameComparer.Compare($a.Name, $b.Name)
            })
        }

        # Traverse subdirectories
        foreach ($sub in $dirsList) {
            if ($ctx.Cap -gt 0 -and $ctx.NodeCount -ge $ctx.Cap) {
                $ctx.Truncated = $true
                break
            }

            $rel = if ([string]::IsNullOrEmpty($RelPrefix)) { $sub.Name } else { "$RelPrefix\$($sub.Name)" }
            if ($excludeList.Count -gt 0 -and (Test-PatternMatch -CompiledPatterns $excludeList -Name $sub.Name -RelPath $rel)) {
                continue
            }

            $subMod = ''
            if ($needDates) {
                try { $subMod = $sub.LastWriteTime.ToString('dd-MM-yyyy HH:mm') } catch {}
            }

            $isReparse = $false
            try { $isReparse = (($sub.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) } catch {}
            $isLink = $false
            if ($isReparse) {
                try { $isLink = Test-IsLinkReparsePoint -FullPath $sub.FullName } catch { $isLink = $true }
            }

            if ($isLink) {
                if ($hasInclude) { continue }
                $ctx.LinkCount++
                $ctx.NodeCount++
                $dirDc++
                $children.Add(@{
                    n   = $sub.Name
                    t   = 'd'
                    s   = [long]0
                    m   = $subMod
                    tag = 'link'
                    dc  = 0
                    fc  = 0
                    c   = @()
                })
                continue
            }

            if ($ignoredDirSet.Contains($sub.Name)) {
                $ctx.IgnoredCount++
                if ($Config.HideIgnored -or $hasInclude) { continue }
                $ctx.NodeCount++
                $dirDc++
                $children.Add(@{
                    n   = $sub.Name
                    t   = 'd'
                    s   = [long]0
                    m   = $subMod
                    tag = 'ignored'
                    dc  = 0
                    fc  = 0
                    c   = @()
                })
                continue
            }

            if ($Config.Depth -gt 0 -and $Level -ge $Config.Depth) {
                if ($hasInclude) { continue }
                $subTag = ''
                try {
                    foreach ($probe in $sub.EnumerateFileSystemInfos()) {
                        if ($probe -is [System.IO.FileInfo] -and $noiseFileSet.Contains($probe.Name)) { continue }
                        if ($Config.NoHidden -and (($probe.Attributes -band [System.IO.FileAttributes]::Hidden) -ne 0)) { continue }
                        $subTag = 'depth limit'
                        break
                    }
                } catch [System.UnauthorizedAccessException] {
                    $subTag = 'access denied'
                    $ctx.ErrorCount++
                } catch [System.IO.PathTooLongException] {
                    $subTag = 'path too long'
                    $ctx.ErrorCount++
                } catch {
                    $subTag = 'error'
                    $ctx.ErrorCount++
                }
                $ctx.NodeCount++
                $dirDc++
                $children.Add(@{
                    n   = $sub.Name
                    t   = 'd'
                    s   = [long]0
                    m   = $subMod
                    tag = $subTag
                    dc  = 0
                    fc  = 0
                    c   = @()
                })
                continue
            }

            $savedCount = $ctx.NodeCount
            $savedTruncated = $ctx.Truncated
            $res = Walk-Directory -DirInfo $sub -RelPrefix $rel -Level ($Level + 1)
            if ($hasInclude -and $res.Fc -eq 0) {
                $ctx.NodeCount = $savedCount
                $ctx.Truncated = $savedTruncated
                continue
            }
            if ($ctx.Cap -gt 0 -and $ctx.NodeCount -ge $ctx.Cap) {
                $ctx.Truncated = $true
                if ($res.Children.Count -eq 0 -and [string]::IsNullOrEmpty($res.ErrorTag)) {
                    break
                }
            }

            $ctx.NodeCount++
            $dirDc += (1 + $res.Dc)
            $dirFc += $res.Fc
            $dirSize += $res.Size
            $children.Add(@{
                n   = $sub.Name
                t   = 'd'
                s   = $res.Size
                m   = $subMod
                tag = $res.ErrorTag
                dc  = $res.Dc
                fc  = $res.Fc
                c   = $res.Children.ToArray()
            })
        }

        # Process files
        foreach ($f in $fileList) {
            $rel = if ([string]::IsNullOrEmpty($RelPrefix)) { $f.Name } else { "$RelPrefix\$($f.Name)" }
            if ($excludeList.Count -gt 0 -and (Test-PatternMatch -CompiledPatterns $excludeList -Name $f.Name -RelPath $rel)) {
                continue
            }
            if ($hasInclude -and -not (Test-PatternMatch -CompiledPatterns $includeList -Name $f.Name -RelPath $rel)) {
                continue
            }
            if (-not $Config.OnlyDirs -and $ctx.Cap -gt 0 -and $ctx.NodeCount -ge $ctx.Cap) {
                $ctx.Truncated = $true
                break
            }

            $fLen = [long]0
            try { $fLen = $f.Length } catch {}
            $fMod = ''
            if ($needDates) {
                try { $fMod = $f.LastWriteTime.ToString('dd-MM-yyyy HH:mm') } catch {}
            }

            $fReparse = $false
            try { $fReparse = (($f.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) } catch {}
            $fLink = $false
            if ($fReparse) {
                try { $fLink = Test-IsLinkReparsePoint -FullPath $f.FullName } catch { $fLink = $true }
            }
            if ($fLink) { $ctx.LinkCount++ }

            $dirFc++
            $dirSize += $fLen

            $ext = [System.IO.Path]::GetExtension($f.Name)
            if ([string]::IsNullOrWhiteSpace($ext)) { $ext = '(no ext)' } else { $ext = $ext.ToLowerInvariant() }
            if (-not $ctx.ExtMap.ContainsKey($ext)) {
                $ctx.ExtMap[$ext] = @{ Count = 0; Bytes = [long]0 }
            }
            $ctx.ExtMap[$ext].Count++
            $ctx.ExtMap[$ext].Bytes += $fLen

            if (-not $Config.OnlyDirs) {
                $ctx.NodeCount++
                $children.Add(@{
                    n   = $f.Name
                    t   = 'f'
                    s   = $fLen
                    m   = $fMod
                    tag = $(if ($fLink) { 'link' } else { '' })
                })
            }
        }

        return [pscustomobject]@{
            Children = $children
            Size     = $dirSize
            Dc       = $dirDc
            Fc       = $dirFc
            ErrorTag = ''
        }
    }

    $rootWalk = Walk-Directory -DirInfo $rootInfo -RelPrefix '' -Level 1

    $rootNode = @{
        n   = (Get-SafeDisplayName -FullPath $RootFull)
        t   = 'd'
        s   = $rootWalk.Size
        m   = $rootMod
        tag = $(if ($rootWalk.ErrorTag) { $rootWalk.ErrorTag } else { $rootTag })
        dc  = $rootWalk.Dc
        fc  = $rootWalk.Fc
        c   = $rootWalk.Children.ToArray()
    }

    if ($Config.Fold) {
        function Invoke-FoldPass {
            param([hashtable]$DirNode)
            if (-not $DirNode.ContainsKey('c') -or $null -eq $DirNode.c) { return }
            $newChildren = New-Object System.Collections.Generic.List[object]
            foreach ($ch in $DirNode.c) {
                if ($ch.t -eq 'd') {
                    $cur = $ch
                    while ($cur.t -eq 'd' -and [string]::IsNullOrEmpty($cur.tag) -and $null -ne $cur.c -and $cur.c.Count -eq 1) {
                        $only = $cur.c[0]
                        if ($only.t -eq 'd' -and [string]::IsNullOrEmpty($only.tag)) {
                            $cur = @{
                                n   = "$($cur.n)/$($only.n)"
                                t   = 'd'
                                s   = $only.s
                                m   = $only.m
                                tag = $only.tag
                                dc  = $only.dc
                                fc  = $only.fc
                                c   = $only.c
                            }
                        } else {
                            break
                        }
                    }
                    Invoke-FoldPass -DirNode $cur
                    $newChildren.Add($cur)
                } else {
                    $newChildren.Add($ch)
                }
            }
            $DirNode.c = $newChildren.ToArray()
        }
        Invoke-FoldPass -DirNode $rootNode
    }

    $topExts = @(
        $ctx.ExtMap.GetEnumerator() |
        Sort-Object -Property @{ Expression = { $_.Value.Count }; Descending = $true }, @{ Expression = { $_.Value.Bytes }; Descending = $true }, @{ Expression = { $_.Key }; Descending = $false } |
        ForEach-Object {
            [pscustomobject]@{
                ext   = $_.Key
                count = $_.Value.Count
                bytes = $_.Value.Bytes
            }
        }
    )

    $presetName = if ($Config.All) { 'all' } elseif ($Config.Dev) { 'dev' } else { 'universal' }

    return [pscustomobject]@{
        Meta = [pscustomobject]@{
            name          = $rootNode.n
            path          = (Format-DisplayPath -FullPath $RootFull -KeepFull:$Config.FullPath)
            generated     = (Get-Date -Format 'dd-MM-yyyy HH:mm')
            preset        = $presetName
            activeIgnores = @($activeIgnores.ToArray())
            stats         = [pscustomobject]@{
                folders = $rootNode.dc
                files   = $rootNode.fc
                bytes   = $rootNode.s
                ignored = $ctx.IgnoredCount
                links   = $ctx.LinkCount
                errors  = $ctx.ErrorCount
            }
            topExtensions = $topExts
            truncated     = $ctx.Truncated
            cap           = $ctx.Cap
        }
        Root = $rootNode
    }
}

function Format-NodeSuffix {
    param([hashtable]$Node, [hashtable]$Config)
    $parts = New-Object System.Collections.Generic.List[string]
    if ($Config.Sizes) {
        if ($Node.t -eq 'f' -or [string]::IsNullOrEmpty($Node.tag)) {
            $parts.Add("[$((Format-Bytes -Bytes $Node.s))]")
        }
    }
    if ($Config.Dates -and -not [string]::IsNullOrEmpty($Node.m)) {
        $d = if ($Node.m.Length -ge 10) { $Node.m.Substring(0, 10) } else { $Node.m }
        $parts.Add("[$d]")
    }
    if (-not [string]::IsNullOrEmpty($Node.tag)) {
        $parts.Add("[$($Node.tag)]")
    }
    if ($parts.Count -eq 0) { return '' }
    return (' ' + ($parts -join ' '))
}

function Get-SafeFence {
    param([string]$Content)
    $bt = [string][char]96
    $maxRun = 0
    if (-not [string]::IsNullOrEmpty($Content)) {
        foreach ($m in [regex]::Matches($Content, ($bt + '+'))) {
            if ($m.Length -gt $maxRun) { $maxRun = $m.Length }
        }
    }
    return ($bt * [Math]::Max(3, $maxRun + 1))
}

function Render-Markdown {
    param($Snap, [hashtable]$Config)
    $m = $Snap.Meta
    $st = $m.stats
    $treeSb = New-Object System.Text.StringBuilder

    function Append-MdNode {
        param([hashtable]$Node, [int]$Indent)
        $pad = '  ' * $Indent
        $label = if ($Node.t -eq 'd') { "$($Node.n)/" } else { $Node.n }
        $suf = Format-NodeSuffix -Node $Node -Config $Config
        [void]$treeSb.AppendLine("$pad$label$suf")
        if ($Node.t -eq 'd' -and $null -ne $Node.c) {
            foreach ($ch in $Node.c) {
                Append-MdNode -Node $ch -Indent ($Indent + 1)
            }
        }
    }

    Append-MdNode -Node $Snap.Root -Indent 0
    $treeBody = $treeSb.ToString().TrimEnd("`r", "`n")
    $fence = Get-SafeFence -Content $treeBody

    $statParts = @(
        "Folders: $($st.folders)",
        "Files: $($st.files)",
        "Size: $(Format-Bytes -Bytes $st.bytes)",
        "Ignored: $($st.ignored)"
    )
    if ($st.links -gt 0) { $statParts += "Links: $($st.links)" }
    if ($st.errors -gt 0) { $statParts += "Errors: $($st.errors)" }
    if ($m.truncated) { $statParts += "TRUNCATED at $($m.cap) entries" }

    $ignoreText = if ($m.activeIgnores.Count -gt 0) { $m.activeIgnores -join ', ' } else { 'None (-All)' }
    $bt = [string][char]96

    $out = New-Object System.Text.StringBuilder
    [void]$out.AppendLine("# Folder Tree: $($m.name)")
    [void]$out.AppendLine("Path: $bt$($m.path)$bt | Generated: $($m.generated) | Preset: $($m.preset)")
    [void]$out.AppendLine(($statParts -join ' | '))
    [void]$out.AppendLine("Active Ignores: $ignoreText")
    [void]$out.AppendLine('')
    [void]$out.AppendLine("${fence}text")
    [void]$out.AppendLine($treeBody)
    [void]$out.AppendLine($fence)

    return $out.ToString().TrimEnd("`r", "`n")
}

function Render-ClassicTree {
    param($Snap, [hashtable]$Config)
    $S = $script:Sym
    $m = $Snap.Meta
    $st = $m.stats
    $sb = New-Object System.Text.StringBuilder

    [void]$sb.AppendLine("$($m.path)  [$($m.generated)]")
    $rootSuf = Format-NodeSuffix -Node $Snap.Root -Config $Config
    [void]$sb.AppendLine("$($Snap.Root.n)/$rootSuf")

    function Append-TreeChildren {
        param([object[]]$Children, [string]$Prefix)
        if ($null -eq $Children -or $Children.Count -eq 0) { return }
        for ($i = 0; $i -lt $Children.Count; $i++) {
            $ch = $Children[$i]
            $isLast = ($i -eq ($Children.Count - 1))
            $conn = if ($isLast) { $S.TreeEn } else { $S.TreeBr }
            $label = if ($ch.t -eq 'd') { "$($ch.n)/" } else { $ch.n }
            $suf = Format-NodeSuffix -Node $ch -Config $Config
            [void]$sb.AppendLine("$Prefix$conn$label$suf")
            if ($ch.t -eq 'd' -and $null -ne $ch.c -and $ch.c.Count -gt 0) {
                $nextPrefix = $Prefix + $(if ($isLast) { $S.TreeSp } else { $S.TreeVt })
                Append-TreeChildren -Children $ch.c -Prefix $nextPrefix
            }
        }
    }

    Append-TreeChildren -Children $Snap.Root.c -Prefix ''
    [void]$sb.AppendLine('')
    $foot = "$($st.folders) folders, $($st.files) files, $(Format-Bytes -Bytes $st.bytes)"
    if ($st.ignored -gt 0) { $foot += ", $($st.ignored) ignored" }
    if ($st.links -gt 0) { $foot += ", $($st.links) links" }
    if ($st.errors -gt 0) { $foot += ", $($st.errors) errors" }
    if ($m.truncated) { $foot += " (TRUNCATED at $($m.cap) entries)" }
    [void]$sb.AppendLine($foot)
    return $sb.ToString().TrimEnd("`r", "`n")
}

function Append-JsonEscapedString {
    param(
        [System.Text.StringBuilder]$Sb,
        [AllowEmptyString()][string]$Value,
        [bool]$HtmlSafe = $false
    )
    [void]$Sb.Append('"')
    if (-not [string]::IsNullOrEmpty($Value)) {
        for ($i = 0; $i -lt $Value.Length; $i++) {
            $ch = $Value[$i]
            $code = [int]$ch
            switch ($code) {
                34 { [void]$Sb.Append('\"') }
                92 { [void]$Sb.Append('\\') }
                8  { [void]$Sb.Append('\b') }
                12 { [void]$Sb.Append('\f') }
                10 { [void]$Sb.Append('\n') }
                13 { [void]$Sb.Append('\r') }
                9  { [void]$Sb.Append('\t') }
                60 {
                    if ($HtmlSafe) { [void]$Sb.Append('\u003c') }
                    else { [void]$Sb.Append($ch) }
                }
                62 {
                    if ($HtmlSafe) { [void]$Sb.Append('\u003e') }
                    else { [void]$Sb.Append($ch) }
                }
                default {
                    if ($code -lt 32) {
                        [void]$Sb.AppendFormat('\u{0:x4}', $code)
                    } else {
                        [void]$Sb.Append($ch)
                    }
                }
            }
        }
    }
    [void]$Sb.Append('"')
}

function Render-Json {
    param(
        $Snap,
        [bool]$HtmlSafe = $false,
        [int]$MaxTopExtensions = 0,
        [bool]$IncludeExtensions = $true
    )
    $sb = New-Object System.Text.StringBuilder(4096)
    $m = $Snap.Meta
    $st = $m.stats

    $exts = if ($IncludeExtensions) { $m.topExtensions } else { @() }
    if ($IncludeExtensions -and $MaxTopExtensions -gt 0 -and $exts.Count -gt $MaxTopExtensions) {
        $exts = @($exts[0..($MaxTopExtensions - 1)])
    }

    [void]$sb.Append('{"meta":{"name":')
    Append-JsonEscapedString -Sb $sb -Value $m.name -HtmlSafe:$HtmlSafe
    [void]$sb.Append(',"path":')
    Append-JsonEscapedString -Sb $sb -Value $m.path -HtmlSafe:$HtmlSafe
    [void]$sb.Append(',"generated":')
    Append-JsonEscapedString -Sb $sb -Value $m.generated -HtmlSafe:$HtmlSafe
    [void]$sb.Append(',"preset":')
    Append-JsonEscapedString -Sb $sb -Value $m.preset -HtmlSafe:$HtmlSafe
    [void]$sb.Append(',"activeIgnores":[')
    for ($i = 0; $i -lt $m.activeIgnores.Count; $i++) {
        if ($i -gt 0) { [void]$sb.Append(',') }
        Append-JsonEscapedString -Sb $sb -Value $m.activeIgnores[$i] -HtmlSafe:$HtmlSafe
    }
    [void]$sb.Append('],"stats":{"folders":')
    [void]$sb.Append($st.folders)
    [void]$sb.Append(',"files":')
    [void]$sb.Append($st.files)
    [void]$sb.Append(',"bytes":')
    [void]$sb.Append($st.bytes)
    [void]$sb.Append(',"ignored":')
    [void]$sb.Append($st.ignored)
    [void]$sb.Append(',"links":')
    [void]$sb.Append($st.links)
    [void]$sb.Append(',"errors":')
    [void]$sb.Append($st.errors)
    [void]$sb.Append('},"topExtensions":[')
    for ($i = 0; $i -lt $exts.Count; $i++) {
        if ($i -gt 0) { [void]$sb.Append(',') }
        [void]$sb.Append('{"ext":')
        Append-JsonEscapedString -Sb $sb -Value $exts[$i].ext -HtmlSafe:$HtmlSafe
        [void]$sb.Append(',"count":')
        [void]$sb.Append($exts[$i].count)
        [void]$sb.Append(',"bytes":')
        [void]$sb.Append($exts[$i].bytes)
        [void]$sb.Append('}')
    }
    [void]$sb.Append('],"truncated":')
    [void]$sb.Append($(if ($m.truncated) { 'true' } else { 'false' }))
    [void]$sb.Append(',"cap":')
    [void]$sb.Append($m.cap)
    [void]$sb.Append('},"root":')

    function Append-JsonNode {
        param([hashtable]$Node)
        [void]$sb.Append('{"n":')
        Append-JsonEscapedString -Sb $sb -Value $Node.n -HtmlSafe:$HtmlSafe
        [void]$sb.Append(',"t":')
        Append-JsonEscapedString -Sb $sb -Value $Node.t -HtmlSafe:$HtmlSafe
        [void]$sb.Append(',"s":')
        [void]$sb.Append($Node.s)
        [void]$sb.Append(',"m":')
        Append-JsonEscapedString -Sb $sb -Value $Node.m -HtmlSafe:$HtmlSafe
        [void]$sb.Append(',"tag":')
        Append-JsonEscapedString -Sb $sb -Value $Node.tag -HtmlSafe:$HtmlSafe
        if ($Node.t -eq 'd') {
            [void]$sb.Append(',"dc":')
            [void]$sb.Append($Node.dc)
            [void]$sb.Append(',"fc":')
            [void]$sb.Append($Node.fc)
            [void]$sb.Append(',"c":[')
            if ($null -ne $Node.c) {
                for ($i = 0; $i -lt $Node.c.Count; $i++) {
                    if ($i -gt 0) { [void]$sb.Append(',') }
                    Append-JsonNode -Node $Node.c[$i]
                }
            }
            [void]$sb.Append(']')
        }
        [void]$sb.Append('}')
    }

    Append-JsonNode -Node $Snap.Root
    [void]$sb.Append('}')
    return $sb.ToString()
}

function ConvertTo-HtmlText {
    param([AllowEmptyString()][string]$Value)
    if ([string]::IsNullOrEmpty($Value)) { return '' }
    return $Value.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;').Replace("'", '&#39;')
}

function Render-Html {
    param($Snap)
    $json = (Render-Json -Snap $Snap -HtmlSafe:$true -IncludeExtensions:$false).Replace('</', '<\/').Replace('<!--', '\u003c!--')
    $title = ConvertTo-HtmlText -Value $Snap.Meta.name
    $tpl = @'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Index of /__TITLE__/</title>
<style>
  :root,[data-theme="dark"]{color-scheme:dark;--bg:#090A0C;--hover:#1E2228;--border:#22262E;--text:#DFE3EA;--text-strong:#F2F4F8;--muted:#868E9B;--accent:#D6AA64;--plum:#B89AF4;--ochre:#E5B567;--rust:#F07178;--mark-bg:rgba(214,170,100,.24)}
  [data-theme="light"]{color-scheme:light;--bg:#F0F2F5;--hover:#E7EBF0;--border:#D0D7DE;--text:#1F242C;--text-strong:#111418;--muted:#606875;--accent:#946318;--plum:#6E40C9;--ochre:#9A6700;--rust:#CF222E;--mark-bg:rgba(214,170,100,.28)}
  *{box-sizing:border-box}
  body{margin:0;background:var(--bg);color:var(--text);font:13.5px/1.5 system-ui,-apple-system,'Segoe UI',Roboto,sans-serif;-webkit-font-smoothing:antialiased}
  .mono{font-family:'Cascadia Code',ui-monospace,'SFMono-Regular',Menlo,Consolas,monospace}
  .wrap{max-width:1020px;margin:0 auto;padding:28px 20px 36px}
  h1{margin:0;font-size:20px;font-weight:600;letter-spacing:-.01em;color:var(--text-strong);word-break:break-word;text-wrap:balance}
  .seg{color:var(--accent)}
  .bc{color:var(--accent);cursor:pointer;background:none;border:0;padding:0;font:inherit;text-decoration:none}
  .bc:hover{text-decoration:underline}
  .top{display:flex;flex-wrap:wrap;justify-content:space-between;align-items:center;gap:10px;margin:8px 0 14px}
  .stats{font-size:12px;color:var(--muted);word-break:break-word;text-wrap:pretty}
  .warn{color:var(--rust)}
  .ctls{display:flex;align-items:center;gap:8px;flex:0 1 auto;min-width:0}
  .search{position:relative;width:230px;max-width:100%}
  .search input{width:100%;padding:5px 62px 5px 9px;background:var(--bg);color:var(--text-strong);border:1px solid var(--border);border-radius:4px;font:12px/1.3 'Cascadia Code',ui-monospace,Menlo,Consolas,monospace;outline:0}
  .search input:focus{border-color:var(--accent)}
  .cnt{position:absolute;right:8px;top:50%;transform:translateY(-50%);font-size:11px;color:var(--muted);pointer-events:none;font-variant-numeric:tabular-nums}
  .tbtn{flex:0 0 auto;padding:5px 10px;background:transparent;color:var(--muted);border:1px solid var(--border);border-radius:4px;font:500 12px/1.3 system-ui,-apple-system,'Segoe UI',sans-serif;cursor:pointer}
  .tbtn:hover{color:var(--text-strong);background:var(--hover)}
  .tw{overflow-x:auto}
  table{width:100%;border-collapse:collapse;font-size:13px}
  th,td{padding:6px 10px;text-align:left;border-bottom:1px solid var(--border)}
  th:first-child,td:first-child{padding-left:4px}
  th:last-child,td:last-child{padding-right:4px}
  thead th{border-bottom:2px solid var(--border);color:var(--muted);font-size:11.5px;font-weight:600;letter-spacing:.02em;white-space:nowrap}
  tbody tr:hover{background:var(--hover)}
  .sth{background:none;border:0;padding:0;font:inherit;color:inherit;cursor:pointer;white-space:nowrap}
  .sth:hover,.sth.act{color:var(--accent)}
  td.name{width:100%;word-break:break-word}
  .nc{display:flex;align-items:baseline;min-width:0}
  .pfx{flex:0 0 auto;white-space:pre;color:var(--muted)}
  .c-mod,.c-sz,.c-info{text-align:right;white-space:nowrap;color:var(--muted);font-variant-numeric:tabular-nums}
  .dir{color:var(--accent);font-weight:600;background:none;border:0;padding:0;font:inherit;cursor:pointer;text-align:left;word-break:break-word}
  .dir:hover{text-decoration:underline}
  .inert{color:var(--muted);word-break:break-word}
  .file{color:var(--text);word-break:break-word}
  .plum{color:var(--plum)}.ochre{color:var(--ochre)}.rust{color:var(--rust)}
  mark{background:var(--mark-bg);color:var(--text-strong);border-radius:2px;padding:0 1px}
  .note{padding:14px 4px;color:var(--muted);font-size:12px;text-align:center}
  footer{margin-top:18px;padding-top:10px;border-top:1px solid var(--border);font-size:12px;color:var(--muted);word-break:break-word}
  @media(max-width:640px){.c-mod{display:none}}
  @media(max-width:520px){.c-info{display:none}.wrap{padding:20px 12px 28px}.search{width:170px}}
</style>
<script>(function(){var t;try{t=localStorage.getItem('tre_theme')}catch(e){}if(t!=='dark'&&t!=='light')t=window.matchMedia&&matchMedia('(prefers-color-scheme: light)').matches?'light':'dark';document.documentElement.setAttribute('data-theme',t)})();</script>
</head>
<body>
<div class="wrap">
  <h1 id="bc" class="mono"></h1>
  <div class="top">
    <div id="stats" class="stats mono"></div>
    <div class="ctls">
      <div class="search">
        <input id="q" type="search" placeholder="Filter all files..." autocomplete="off" aria-label="Filter all files">
        <span id="cnt" class="cnt mono"></span>
      </div>
      <button id="theme" class="tbtn" type="button"></button>
    </div>
  </div>
  <div class="tw">
    <table>
      <thead>
        <tr>
          <th><button class="sth mono" data-col="name" type="button">Name</button></th>
          <th class="c-mod"><button class="sth mono" data-col="mod" type="button">Last modified</button></th>
          <th class="c-sz"><button class="sth mono" data-col="size" type="button">Size</button></th>
          <th class="c-info mono">Info</th>
        </tr>
      </thead>
      <tbody id="rows"></tbody>
    </table>
  </div>
  <footer id="ft" class="mono"></footer>
</div>
<script id="tre-data" type="application/json">__JSON__</script>
<script>
(function(){
  var d=JSON.parse(document.getElementById('tre-data').textContent),m=d.meta,st=m.stats,root=d.root,stack=[root],CAP=500,sort={col:'name',dir:1};
  var bc=document.getElementById('bc'),rows=document.getElementById('rows'),qEl=document.getElementById('q'),cnt=document.getElementById('cnt'),tBtn=document.getElementById('theme');
  var ths=document.querySelectorAll('.sth'),thLbl={name:'Name',mod:'Last modified',size:'Size'};
  function fmt(b){return b<1024?b+' B':b<1048576?(b/1024).toFixed(1)+' KB':b<1073741824?(b/1048576).toFixed(2)+' MB':(b/1073741824).toFixed(2)+' GB'}
  function dKey(s){return s&&s.length>=16?s.slice(6,10)+s.slice(3,5)+s.slice(0,2)+s.slice(11,16):''}
  function tagCls(t){return t==='link'?'plum':t==='depth limit'?'ochre':t==='ignored'?'':'rust'}
  function pfxFor(n){if(n.tag==='link')return['[LNK] ','plum'];if(n.t==='d'){if(!n.tag)return['[DIR] ',''];if(n.tag==='ignored')return['[IGN] ',''];if(n.tag==='depth limit')return['[LIM] ','ochre'];return['[ERR] ','rust']}return['[   ] ','']}
  function setTheme(t,p){document.documentElement.setAttribute('data-theme',t);tBtn.textContent=t==='light'?'Dark':'Light';if(p)try{localStorage.setItem('tre_theme',t)}catch(e){}}
  setTheme(document.documentElement.getAttribute('data-theme')==='light'?'light':'dark',false);
  tBtn.onclick=function(){setTheme(document.documentElement.getAttribute('data-theme')==='light'?'dark':'light',true)};
  var sp=[m.path,m.generated,m.preset,st.folders+' folders',st.files+' files',fmt(st.bytes)];
  if(st.ignored)sp.push(st.ignored+' ignored');
  if(st.links)sp.push(st.links+' links');
  var sEl=document.getElementById('stats');
  sEl.textContent=sp.join(' \u00B7 ');
  if(st.errors||m.truncated){var w=document.createElement('span');w.className='warn';w.textContent=(st.errors?' \u00B7 '+st.errors+' errors':'')+(m.truncated?' \u00B7 truncated @ '+m.cap:'');sEl.appendChild(w)}
  document.getElementById('ft').textContent='tre \u00B7 Read-only snapshot \u00B7 '+m.path;
  function mkMark(el,txt,q){var lo=txt.toLowerCase(),ql=q.toLowerCase(),p=0,i=lo.indexOf(ql);if(i<0){el.textContent=txt;return}while(i>=0){if(i>p)el.appendChild(document.createTextNode(txt.slice(p,i)));var k=document.createElement('mark');k.textContent=txt.slice(i,i+ql.length);el.appendChild(k);p=i+ql.length;i=lo.indexOf(ql,p)}if(p<txt.length)el.appendChild(document.createTextNode(txt.slice(p)))}
  function mkNote(txt){var tr=document.createElement('tr'),td=document.createElement('td');td.colSpan=4;td.className='note mono';td.textContent=txt;tr.appendChild(td);return tr}
  function mkRow(pfx,pCls,nameFn,mod,sz,info,iCls){
    var tr=document.createElement('tr'),td1=document.createElement('td'),td2=document.createElement('td'),td3=document.createElement('td'),td4=document.createElement('td');
    td1.className='name mono';td2.className='c-mod mono';td3.className='c-sz mono';td4.className='c-info mono'+(iCls?' '+iCls:'');
    var nc=document.createElement('span'),ps=document.createElement('span');nc.className='nc';ps.className='pfx'+(pCls?' '+pCls:'');ps.textContent=pfx;nc.appendChild(ps);nameFn(nc);td1.appendChild(nc);
    td2.textContent=mod||'\u2014';td3.textContent=sz;td4.textContent=info||'\u2014';
    tr.appendChild(td1);tr.appendChild(td2);tr.appendChild(td3);tr.appendChild(td4);return tr;
  }
  function updSortHdr(){for(var i=0;i<ths.length;i++){var c=ths[i].getAttribute('data-col'),on=c===sort.col;ths[i].className='sth mono'+(on?' act':'');ths[i].textContent=thLbl[c]+(on?(sort.dir>0?' \u25B2':' \u25BC'):'')}}
  for(var hi=0;hi<ths.length;hi++){ths[hi].onclick=function(){var c=this.getAttribute('data-col');if(sort.col===c)sort.dir*=-1;else{sort.col=c;sort.dir=c==='name'?1:-1}render()}}
  function cmpName(a,b){var x=a.rel.toLowerCase(),y=b.rel.toLowerCase();return x<y?-1:x>y?1:0}
  function sortItems(arr){
    arr.sort(function(a,b){
      if(sort.col==='name'){var ad=a.n.t==='d',bd=b.n.t==='d';if(ad!==bd)return ad?-1:1;return cmpName(a,b)*sort.dir}
      if(sort.col==='size'){var sa=(a.n.t==='d'&&a.n.tag)||a.n.s==null?-1:a.n.s,sb=(b.n.t==='d'&&b.n.tag)||b.n.s==null?-1:b.n.s;return sa!==sb?(sa-sb)*sort.dir:cmpName(a,b)}
      var ka=dKey(a.n.m),kb=dKey(b.n.m);return ka!==kb?(ka<kb?-1:1)*sort.dir:cmpName(a,b);
    });
  }
  function renderBc(){
    bc.textContent='';bc.appendChild(document.createTextNode('Index of '));
    var sl=document.createElement('span');sl.className='seg';sl.textContent='/';bc.appendChild(sl);
    for(var i=0;i<stack.length;i++){(function(idx){
      if(idx<stack.length-1){var b=document.createElement('button');b.type='button';b.className='bc';b.textContent=stack[idx].n;b.onclick=function(){stack=stack.slice(0,idx+1);qEl.value='';render()};bc.appendChild(b)}
      else{var cur=document.createElement('span');cur.className='seg';cur.textContent=stack[idx].n;bc.appendChild(cur)}
      var s=document.createElement('span');s.className='seg';s.textContent='/';bc.appendChild(s);
    })(i)}
  }
  function addEntry(frag,it,q){
    var n=it.n,pf=pfxFor(n),isD=n.t==='d',lbl=it.rel+(isD?'/':''),info=n.tag?'['+n.tag+']':(isD?n.dc+' dirs, '+n.fc+' files':'\u2014'),ic=n.tag?tagCls(n.tag):'',sz=isD&&n.tag?'\u2014':fmt(n.s);
    frag.appendChild(mkRow(pf[0],pf[1],function(nc){
      if(isD&&!n.tag){var b=document.createElement('button');b.type='button';b.className='dir';if(q)mkMark(b,lbl,q);else b.textContent=lbl;b.onclick=function(){stack=it.trail;qEl.value='';render()};nc.appendChild(b)}
      else{var el=document.createElement('span');el.className=n.tag?'inert':'file';if(q)mkMark(el,lbl,q);else el.textContent=lbl;nc.appendChild(el)}
    },n.m,sz,info,ic));
  }
  function render(){
    renderBc();updSortHdr();var q=qEl.value.trim(),frag=document.createDocumentFragment();rows.textContent='';
    if(!q){
      cnt.textContent='';var cur=stack[stack.length-1],kids=cur.c||[],items=[];
      if(stack.length>1)frag.appendChild(mkRow('[UP ] ','',function(nc){var b=document.createElement('button');b.type='button';b.className='dir';b.textContent='../';b.onclick=function(){stack.pop();render()};nc.appendChild(b)},'\u2014','\u2014','\u2014',''));
      if(!kids.length){frag.appendChild(mkNote(cur.tag?'Unavailable ('+cur.tag+')':'(empty directory)'));rows.appendChild(frag);return}
      for(var i=0;i<kids.length;i++){var ch=kids[i];items.push({n:ch,rel:ch.n,trail:ch.t==='d'?stack.concat([ch]):stack})}
      sortItems(items);for(var j=0;j<items.length;j++)addEntry(frag,items[j],'');
      rows.appendChild(frag);return;
    }
    var ql=q.toLowerCase(),hits=[];
    (function walk(node,pref,trail){
      var kids=node.c||[];
      for(var i=0;i<kids.length;i++){
        var n=kids[i],rel=pref?pref+'/'+n.n:n.n,nt=n.t==='d'?trail.concat([n]):trail;
        if(rel.toLowerCase().indexOf(ql)>=0)hits.push({n:n,rel:rel,trail:nt});
        if(n.t==='d'&&!n.tag)walk(n,rel,nt);
      }
    })(root,'',[root]);
    var total=hits.length;cnt.textContent=total>CAP?(CAP+'+ of '+total):String(total);
    if(!total){frag.appendChild(mkNote('No matches for "'+q+'"'));rows.appendChild(frag);return}
    sortItems(hits);for(var k=0;k<Math.min(total,CAP);k++)addEntry(frag,hits[k],q);
    if(total>CAP)frag.appendChild(mkNote('Showing first '+CAP+' of '+total+' matches \u2014 refine filter'));
    rows.appendChild(frag);
  }
  qEl.addEventListener('input',render);render();
})();
</script>
</body>
</html>
'@
    $p = $tpl -split '__JSON__', 2
    return ($p[0].Replace('__TITLE__', $title) + $json + $p[1].Replace('__TITLE__', $title))
}

function Copy-ToClipboardSafe {
    param([string]$Text)
    if ([string]::IsNullOrEmpty($Text)) {
        return [pscustomobject]@{ Ok = $false; TooLarge = $false; Bytes = 0; Msg = 'Skipped (empty)' }
    }
    $bytes = $script:Utf8NoBom.GetByteCount($Text)
    if ($bytes -gt 1048576) {
        return [pscustomobject]@{ Ok = $false; TooLarge = $true; Bytes = $bytes; Msg = "Skipped (> 1 MB: $(Format-Bytes -Bytes $bytes))" }
    }
    $lastErr = $null
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            Set-Clipboard -Value $Text
            return [pscustomobject]@{ Ok = $true; TooLarge = $false; Bytes = $bytes; Msg = "Copied UTF-8 ($(Format-Bytes -Bytes $bytes))" }
        } catch {
            $lastErr = $_.Exception.Message
            if ($attempt -lt 3) { Start-Sleep -Milliseconds 40 }
        }
    }
    return [pscustomobject]@{ Ok = $false; TooLarge = $false; Bytes = $bytes; Msg = "Clipboard failed: $lastErr" }
}

function Open-OutputFile {
    param([string]$FilePath, [string]$Format)
    if ([string]::IsNullOrWhiteSpace($FilePath) -or -not [System.IO.File]::Exists($FilePath)) { return }
    if ($Format -eq 'Html') {
        Start-Process -FilePath $FilePath
        return
    }
    $codeCmd    = Get-Command 'code' -ErrorAction SilentlyContinue
    $nppCmd     = Get-Command 'notepad++' -ErrorAction SilentlyContinue
    $nppDefault = 'C:\Program Files\Notepad++\notepad++.exe'
    $arg = ConvertTo-Win32Arg -Arg $FilePath
    if ($codeCmd) {
        Start-Process -FilePath $codeCmd.Source -ArgumentList $arg -WindowStyle Hidden
    } elseif ($nppCmd) {
        Start-Process -FilePath $nppCmd.Source -ArgumentList $arg
    } elseif ([System.IO.File]::Exists($nppDefault)) {
        Start-Process -FilePath $nppDefault -ArgumentList $arg
    } else {
        Start-Process -FilePath 'notepad.exe' -ArgumentList $arg
    }
}

function Reveal-InExplorer {
    param([string]$FilePath)
    if ([string]::IsNullOrWhiteSpace($FilePath) -or -not [System.IO.File]::Exists($FilePath)) { return }
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"' + $FilePath + '"')
}

function Show-SummaryCard {
    param(
        $Snap,
        [string]$Payload,
        [string]$Format,
        [string]$SavedPath,
        [string]$ClipMsg
    )
    $S = $script:Sym
    $m = $Snap.Meta
    $st = $m.stats
    $bytes = $script:Utf8NoBom.GetByteCount($Payload)
    $lines = 0
    if (-not [string]::IsNullOrEmpty($Payload)) {
        $lines = 1
        $idx = $Payload.IndexOf([char]10)
        while ($idx -ge 0) {
            $lines++
            $idx = $Payload.IndexOf([char]10, $idx + 1)
        }
    }

    $top5 = @()
    if ($m.topExtensions.Count -gt 0) {
        $take = [Math]::Min(5, $m.topExtensions.Count)
        for ($i = 0; $i -lt $take; $i++) {
            $e = $m.topExtensions[$i]
            $top5 += "$($e.ext) ($($e.count))"
        }
    }
    $topText = if ($top5.Count -gt 0) { $top5 -join ', ' } else { 'none' }

    Write-Host ''
    Write-Host ("  {0} {1}  {2}  {3}" -f (C $script:Pal.Green $S.Check), (C $script:Pal.Bold $m.name), (C $script:Pal.Violet "[$Format / $($m.preset)]"), (C $script:Pal.Muted $m.path))
    Write-Host ("    {0} {1} folders  {2}  {3} files  {2}  {4}  {2}  {5} ignored" -f (C $script:Pal.Muted 'Stats:  '), (C $script:Pal.Cyan ([string]$st.folders)), $S.Mid, (C $script:Pal.Cyan ([string]$st.files)), (C $script:Pal.Green (Format-Bytes -Bytes $st.bytes)), $st.ignored)
    if ($st.links -gt 0 -or $st.errors -gt 0 -or $m.truncated) {
        $extra = @()
        if ($st.links -gt 0) { $extra += "$($st.links) links" }
        if ($st.errors -gt 0) { $extra += "$($st.errors) errors" }
        if ($m.truncated) { $extra += "TRUNCATED @ $($m.cap)" }
        Write-Host ("    {0} {1}" -f (C $script:Pal.Muted 'Notes:  '), (C $script:Pal.Amber ($extra -join "  $($S.Mid)  ")))
    }
    Write-Host ("    {0} {1}" -f (C $script:Pal.Muted 'Top Ext:'), $topText)
    Write-Host ("    {0} {1} lines  {2}  {3}" -f (C $script:Pal.Muted 'Output: '), $lines, $S.Mid, (Format-Bytes -Bytes $bytes))
    if ($ClipMsg) {
        $cStyle = if ($ClipMsg.StartsWith('Copied')) { $script:Pal.Green } elseif ($ClipMsg.StartsWith('Skipped (>')) { $script:Pal.Amber } else { $script:Pal.Muted }
        Write-Host ("    {0} {1}" -f (C $script:Pal.Muted 'Clip:   '), (C $cStyle $ClipMsg))
    }
    if ($SavedPath) {
        Write-Host ("    {0} {1}" -f (C $script:Pal.Muted 'Saved:  '), (C $script:Pal.Cyan $SavedPath))
    }
    Write-Host ''
}

function Write-CliError {
    param(
        [string]$Message,
        [switch]$AsPrint,
        [string]$Hint
    )
    if ($AsPrint) {
        [Console]::Error.WriteLine("ERROR: $Message")
        return
    }
    Write-Host ("  " + (C $script:Pal.Red "$($script:Sym.Cross) $Message"))
    if (-not [string]::IsNullOrWhiteSpace($Hint)) {
        Write-Host ("    " + (C $script:Pal.Amber $Hint))
    }
}

function Invoke-SnapshotPipeline {
    param(
        [string]$TargetDir,
        [hashtable]$Config
    )
    $res = Resolve-TargetDirectory -InputPath $TargetDir
    if (-not $res.Ok) {
        Write-CliError -Message $res.Error -AsPrint:$Config.Print
        $script:ExitCode = 1
        return [pscustomobject]@{ Ok = $false; SavedPath = '' }
    }

    $snap = Get-NodeSnapshot -RootFull $res.FullPath -Config $Config
    $payload = switch ($Config.Format) {
        'Md'   { Render-Markdown -Snap $snap -Config $Config }
        'Tree' { Render-ClassicTree -Snap $snap -Config $Config }
        'Json' { Render-Json -Snap $snap }
        'Html' { Render-Html -Snap $snap }
    }

    if ($Config.Print) {
        if ($Config.Save -or -not [string]::IsNullOrWhiteSpace($Config.Out)) {
            $savePath = Resolve-SaveFilePath -RootName $snap.Meta.name -Format $Config.Format -ExplicitOut $Config.Out
            Write-Utf8NoBomFile -FilePath $savePath -Content $payload
        }
        [Console]::Out.WriteLine($payload)
        return [pscustomobject]@{ Ok = $true; SavedPath = '' }
    }

    $savedPath = ''
    $clipMsg = ''
    $mustSave = $Config.Save -or $Config.Open -or $Config.Reveal -or (-not [string]::IsNullOrWhiteSpace($Config.Out)) -or ($Config.Format -eq 'Html')

    if ($Config.Format -ne 'Html') {
        if ($Config.NoClip) {
            $clipMsg = 'Skipped (-NoClip)'
        } else {
            $clipRes = Copy-ToClipboardSafe -Text $payload
            $clipMsg = $clipRes.Msg
            if ($clipRes.TooLarge) {
                $mustSave = $true
            }
        }
    }

    if ($mustSave) {
        $savedPath = Resolve-SaveFilePath -RootName $snap.Meta.name -Format $Config.Format -ExplicitOut $Config.Out
        Write-Utf8NoBomFile -FilePath $savedPath -Content $payload
    }

    Show-SummaryCard -Snap $snap -Payload $payload -Format $Config.Format -SavedPath $savedPath -ClipMsg $clipMsg

    if ($savedPath) {
        if ($Config.Format -eq 'Html') {
            if (-not $Config.NoOpen) { Open-OutputFile -FilePath $savedPath -Format 'Html' }
        } elseif ($Config.Open) {
            Open-OutputFile -FilePath $savedPath -Format $Config.Format
        }
        if ($Config.Reveal) {
            Reveal-InExplorer -FilePath $savedPath
        }
    }

    return [pscustomobject]@{ Ok = $true; SavedPath = $savedPath }
}

function Invoke-InteractiveMenu {
    param(
        [string]$InitialTarget,
        [hashtable]$Config
    )
    $S = $script:Sym
    $resolved = Resolve-TargetDirectory -InputPath $InitialTarget
    $curDir = if ($resolved.Ok) { $resolved.FullPath } else { (Get-Location).ProviderPath }

    $formats = @('Md', 'Html', 'Tree', 'Json')
    $presets = @('Universal', 'Dev', 'All')

    while ($true) {
        Show-HeaderCard -Subtitle 'Interactive Snapshot Menu'

        $presetName = if ($Config.All) { 'All' } elseif ($Config.Dev) { 'Dev' } else { 'Universal' }
        $depthText = if ($Config.Depth -gt 0) { "$($Config.Depth)" } else { 'Unlimited' }

        Write-Host ("  " + (C $script:Pal.Bold 'TARGET:  ') + (C $script:Pal.Cyan (Format-DisplayPath -FullPath $curDir -KeepFull:$Config.FullPath)))
        Write-Host ("  " + (C $script:Pal.Bold 'FORMAT:  ') + (C $script:Pal.Violet $Config.Format) + '   ' + (C $script:Pal.Bold 'PRESET: ') + (C $script:Pal.Amber $presetName) + '   ' + (C $script:Pal.Bold 'DEPTH: ') + $depthText)
        Write-Host ("  " + (C $script:Pal.Bold 'OPTIONS: ') +
            "Sizes=$(if ($Config.Sizes) { C $script:Pal.Green 'ON' } else { C $script:Pal.Muted 'OFF' })  " +
            "Dates=$(if ($Config.Dates) { C $script:Pal.Green 'ON' } else { C $script:Pal.Muted 'OFF' })  " +
            "Fold=$(if ($Config.Fold) { C $script:Pal.Green 'ON' } else { C $script:Pal.Muted 'OFF' })  " +
            "OnlyDirs=$(if ($Config.OnlyDirs) { C $script:Pal.Green 'ON' } else { C $script:Pal.Muted 'OFF' })")
        Write-Host ''
        Write-Host ('  ' + (C $script:Pal.Cyan '[t]') + ' Change folder  ' + (C $script:Pal.Violet '[f]') + ' Cycle format  ' + (C $script:Pal.Amber '[p]') + ' Cycle preset  ' + (C $script:Pal.Muted '[l]') + ' Depth')
        Write-Host ('  ' + (C $script:Pal.Green '[s]') + ' Sizes  ' + (C $script:Pal.Green '[d]') + ' Dates  ' + (C $script:Pal.Green '[o]') + ' Fold  ' + (C $script:Pal.Green '[y]') + ' OnlyDirs  ' + (C $script:Pal.Muted '[h]') + ' Help  ' + (C $script:Pal.Muted '[q]') + ' Quit')
        $act1Label = if ($Config.Format -eq 'Html') { 'Save (No Open)' } else { 'Clipboard' }
        Write-Host ('  ' + (C $script:Pal.Bold '[1]') + " $act1Label  " + (C $script:Pal.Bold '[2]') + ' Save & Open  ' + (C $script:Pal.Bold '[3]') + ' Save & Reveal  ' + (C $script:Pal.Muted '[Enter] Default Run'))
        Write-Host ''

        $choice = (Read-Trimmed '  tre >').ToLowerInvariant()
        if ($choice -eq 'q') { return }
        elseif ($choice -eq 'h' -or $choice -eq '?') {
            Show-HelpCheatSheet
            $null = Read-Trimmed '  Press Enter to return'
        } elseif ($choice -eq 't') {
            $entered = Read-Trimmed '  Folder path'
            if (-not [string]::IsNullOrWhiteSpace($entered)) {
                $chk = Resolve-TargetDirectory -InputPath $entered
                if ($chk.Ok) { $curDir = $chk.FullPath }
                else {
                    Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($chk.Error)"))
                    $null = Read-Trimmed '  Press Enter to continue'
                }
            }
        } elseif ($choice -eq 'f') {
            $idx = [Array]::IndexOf($formats, $Config.Format)
            $Config.Format = $formats[($idx + 1) % $formats.Count]
        } elseif ($choice -eq 'p') {
            $idx = [Array]::IndexOf($presets, $presetName)
            $next = $presets[($idx + 1) % $presets.Count]
            $Config.Dev = ($next -eq 'Dev')
            $Config.All = ($next -eq 'All')
        } elseif ($choice -eq 'l') {
            $dRaw = Read-Trimmed '  Max depth (0 = unlimited)'
            $dVal = 0
            if ([int]::TryParse($dRaw, [ref]$dVal) -and $dVal -ge 0) {
                $Config.Depth = $dVal
            }
        } elseif ($choice -eq 's') { $Config.Sizes = -not $Config.Sizes }
        elseif ($choice -eq 'd') { $Config.Dates = -not $Config.Dates }
        elseif ($choice -eq 'o') { $Config.Fold = -not $Config.Fold }
        elseif ($choice -eq 'y') { $Config.OnlyDirs = -not $Config.OnlyDirs }
        elseif ($choice -eq '1' -or $choice -eq '2' -or $choice -eq '3' -or [string]::IsNullOrWhiteSpace($choice)) {
            $runCfg = $Config.Clone()
            $runCfg.Print = $false
            if ($choice -eq '1') {
                $runCfg.Save = $false; $runCfg.Open = $false; $runCfg.Reveal = $false; $runCfg.NoClip = $false
                if ($runCfg.Format -eq 'Html') { $runCfg.NoOpen = $true }
            } elseif ($choice -eq '2') {
                $runCfg.Save = $true; $runCfg.Open = $true; $runCfg.NoOpen = $false; $runCfg.Reveal = $false
            } elseif ($choice -eq '3') {
                $runCfg.Save = $true; $runCfg.Reveal = $true; $runCfg.Open = $false
                if ($runCfg.Format -eq 'Html') { $runCfg.NoOpen = $true }
            }
            $res = Invoke-SnapshotPipeline -TargetDir $curDir -Config $runCfg
            $post = (Read-Trimmed '  [Enter] Back to menu   [q] Quit').ToLowerInvariant()
            if ($post -eq 'q') { return }
        }
    }
}

function Install-SendToShortcut {
    $S = $script:Sym
    $shell = $null
    $sc = $null
    try {
        $shell = New-Object -ComObject WScript.Shell
        $sendToDir = [Environment]::GetFolderPath('SendTo')
        if ([string]::IsNullOrWhiteSpace($sendToDir)) {
            $sendToDir = $shell.SpecialFolders.Item('SendTo')
        }
        $lnkPath = Join-Path $sendToDir 'Snapshot Tree (tre).lnk'

        $sc = $shell.CreateShortcut($lnkPath)
        $sc.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $sc.Arguments = "-NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -SendTo"
        $sc.WorkingDirectory = $env:USERPROFILE
        $sc.IconLocation = 'shell32.dll,4'
        $sc.Description = 'Snapshot folder structure via tre (read-only)'
        $sc.Save()

        Write-Host ("  " + (C $script:Pal.Green "$($S.Check) Installed SendTo shortcut: ") + $lnkPath)
    } finally {
        if ($null -ne $sc) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($sc) } catch {}
        }
        if ($null -ne $shell) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) } catch {}
        }
    }
}

function Uninstall-SendToShortcut {
    $S = $script:Sym
    $shell = $null
    try {
        $sendToDir = [Environment]::GetFolderPath('SendTo')
        if ([string]::IsNullOrWhiteSpace($sendToDir)) {
            $shell = New-Object -ComObject WScript.Shell
            $sendToDir = $shell.SpecialFolders.Item('SendTo')
        }
        $lnkPath = Join-Path $sendToDir 'Snapshot Tree (tre).lnk'
        if ([System.IO.File]::Exists($lnkPath)) {
            [System.IO.File]::Delete($lnkPath)
            Write-Host ("  " + (C $script:Pal.Green "$($S.Check) Removed SendTo shortcut: ") + $lnkPath)
        } else {
            Write-Host ("  " + (C $script:Pal.Muted "SendTo shortcut not found: $lnkPath"))
        }
    } finally {
        if ($null -ne $shell) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) } catch {}
        }
    }
}

function Invoke-SendToFlow {
    param(
        [string]$FirstPath,
        [string[]]$RestArgs,
        [hashtable]$Config
    )
    $S = $script:Sym
    Show-HeaderCard -Subtitle 'Explorer SendTo Snapshot'

    $allPaths = New-Object System.Collections.Generic.List[string]
    if (($script:PathExplicit -or -not [string]::IsNullOrWhiteSpace($FirstPath)) -and -not [string]::IsNullOrWhiteSpace($FirstPath)) {
        $allPaths.Add($FirstPath)
    }
    if ($null -ne $RestArgs) {
        foreach ($ra in $RestArgs) {
            if (-not [string]::IsNullOrWhiteSpace($ra)) { $allPaths.Add($ra) }
        }
    }
    if ($allPaths.Count -eq 0) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) No folder was passed from SendTo."))
        $script:ExitCode = 1
        $null = Read-Trimmed '  Press Enter to close'
        return
    }
    if ($allPaths.Count -gt 1) {
        Write-Host ("  " + (C $script:Pal.Amber "Using first folder only ($($allPaths.Count) selected)."))
    }
    $targetRaw = $allPaths[0]

    $chk = Resolve-TargetDirectory -InputPath $targetRaw
    if (-not $chk.Ok) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($chk.Error)"))
        $script:ExitCode = 1
        $null = Read-Trimmed '  Press Enter to close'
        return
    }

    Write-Host ("  " + (C $script:Pal.Bold 'FOLDER: ') + (C $script:Pal.Cyan $chk.FullPath))
    Write-Host ''
    Write-Host ("    " + (C $script:Pal.Cyan '[1]') + ' AI Markdown -> Clipboard')
    Write-Host ("    " + (C $script:Pal.Violet '[2]') + ' Interactive HTML -> Save & Open')
    Write-Host ("    " + (C $script:Pal.Green '[3]') + ' Classic Tree -> Clipboard')
    Write-Host ("    " + (C $script:Pal.Amber '[4]') + ' Full Interactive Menu')
    Write-Host ''

    $pick = (Read-Trimmed '  Choose [1-4, q to cancel]').ToLowerInvariant()
    if ($pick -eq 'q') { return }

    if ($pick -eq '4') {
        Invoke-InteractiveMenu -InitialTarget $chk.FullPath -Config $Config
        return
    }

    $runCfg = $Config.Clone()
    $runCfg.Print = $false
    switch ($pick) {
        '2' {
            $runCfg.Format = 'Html'
            $runCfg.Save = $true
            $runCfg.Open = $true
            $runCfg.NoOpen = $false
        }
        '3' {
            $runCfg.Format = 'Tree'
            $runCfg.NoClip = $false
        }
        default {
            $runCfg.Format = 'Md'
            $runCfg.NoClip = $false
        }
    }

    $res = Invoke-SnapshotPipeline -TargetDir $chk.FullPath -Config $runCfg
    if ($res.SavedPath) {
        $post = (Read-Trimmed '  [e] Reveal in Explorer   [Enter] Close').ToLowerInvariant()
        if ($post -eq 'e') { Reveal-InExplorer -FilePath $res.SavedPath }
    } else {
        $null = Read-Trimmed '  Press Enter to close'
    }
}

function Main {
    $S = $script:Sym
    $helpTokens = @('--help', '-help', '/?', '-?', '/h', '-h')

    if ($Help) {
        Show-HelpCheatSheet
        return
    }
    if ($script:PathExplicit -and ($helpTokens -contains $Path.Trim().ToLowerInvariant())) {
        Show-HelpCheatSheet
        return
    }
    if ($null -ne $ExtraArgs) {
        foreach ($arg in $ExtraArgs) {
            if (-not [string]::IsNullOrWhiteSpace($arg) -and ($helpTokens -contains $arg.Trim().ToLowerInvariant())) {
                Show-HelpCheatSheet
                return
            }
        }
    }

    if ($InstallSendTo) {
        Install-SendToShortcut
        return
    }
    if ($UninstallSendTo) {
        Uninstall-SendToShortcut
        return
    }

    # Validate format switches
    $fmtList = New-Object System.Collections.Generic.List[string]
    if ($Md)   { $fmtList.Add('Md') }
    if ($Html) { $fmtList.Add('Html') }
    if ($Tree) { $fmtList.Add('Tree') }
    if ($Json) { $fmtList.Add('Json') }
    if ($fmtList.Count -gt 1) {
        Write-CliError -Message 'Specify only one format switch: -Md, -Html, -Tree, or -Json.' -AsPrint:$Print
        $script:ExitCode = 1
        return
    }
    $format = if ($fmtList.Count -eq 1) { $fmtList[0] } else { 'Md' }

    if ($Dev -and $All) {
        Write-CliError -Message 'Cannot combine -Dev and -All presets.' -AsPrint:$Print
        $script:ExitCode = 1
        return
    }
    if ($Depth -lt 0) {
        Write-CliError -Message '-Depth must be >= 0.' -AsPrint:$Print
        $script:ExitCode = 1
        return
    }
    if ($Cap -lt 0) {
        Write-CliError -Message '-Cap must be >= 0.' -AsPrint:$Print
        $script:ExitCode = 1
        return
    }

    $config = @{
        Format      = $format
        Dev         = $Dev.IsPresent
        All         = $All.IsPresent
        Depth       = $Depth
        OnlyDirs    = $OnlyDirs.IsPresent
        Exclude     = $Exclude
        Include     = $Include
        Fold        = $Fold.IsPresent
        NoHidden    = $NoHidden.IsPresent
        HideIgnored = $HideIgnored.IsPresent
        Sizes       = $Sizes.IsPresent
        Dates       = $Dates.IsPresent
        FullPath    = $FullPath.IsPresent
        Cap         = $Cap
        Save        = $Save.IsPresent
        Out         = $Out
        Open        = $Open.IsPresent
        NoOpen      = $NoOpen.IsPresent
        Reveal      = $Reveal.IsPresent
        Print       = $Print.IsPresent
        NoClip      = $NoClip.IsPresent
    }

    if ($SendTo) {
        $first = if ($script:PathExplicit) { $Path } else { '' }
        Invoke-SendToFlow -FirstPath $first -RestArgs $ExtraArgs -Config $config
        return
    }

    if (-not $SendTo -and $null -ne $ExtraArgs -and $ExtraArgs.Count -gt 0) {
        $nonEmpty = @($ExtraArgs | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        if ($nonEmpty.Count -gt 0) {
            Write-CliError -Message "Unexpected extra arguments: $($nonEmpty -join ' ')" -AsPrint:$Print -Hint "Run 'tre -h' for usage and flags."
            $script:ExitCode = 1
            return
        }
    }

    if ($Menu) {
        Invoke-InteractiveMenu -InitialTarget $Path -Config $config
        return
    }

    $null = Invoke-SnapshotPipeline -TargetDir $Path -Config $config
}

try {
    Main
} catch {
    Write-CliError -Message $_.Exception.Message -AsPrint:$Print
    $script:ExitCode = 1
} finally {
    try {
        [Console]::OutputEncoding = $origOutEnc
        [Console]::InputEncoding  = $origInEnc
    } catch {}
}

exit $script:ExitCode
