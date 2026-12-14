<#
.SYNOPSIS
    tre - Universal, 100% read-only Windows PowerShell 5.1+ folder snapshotter & Explorer SendTo tool.
.DESCRIPTION
    Scans any folder strictly read-only (never modifies, moves, renames, or reads scanned file contents)
    and exports AI-optimized Markdown (default), interactive single-file AMOLED HTML, classic Unicode trees,
    or JSON. Supports universal & dev ignore presets, symlink/junction loop protection, extension stats,
    directory folding, clipboard size guarding, and Explorer SendTo integration.
.PARAMETER Path
    Target directory to snapshot (default: current directory '.').
.PARAMETER Md
    Export AI-optimized Markdown tree (default format).
.PARAMETER Html
    Export interactive single-file AMOLED HTML explorer and open in default browser.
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
    '.turbo', '.cache', '.pytest_cache', '.mypy_cache'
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
    $parent = [System.IO.Path]::GetDirectoryName($FilePath)
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not [System.IO.Directory]::Exists($parent)) {
        [void][System.IO.Directory]::CreateDirectory($parent)
    }
    [System.IO.File]::WriteAllText($FilePath, $Content, $script:Utf8NoBom)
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
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'tre <path> -Html            '), 'Generate single-file AMOLED HTML explorer and open it')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'FORMATS'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Violet '-Md     (default)  '), 'AI-optimized Markdown with header stats & fenced tree')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Violet '-Html              '), 'Interactive AMOLED/Light single-file HTML (lazy DOM)')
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
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre                                '), (C $script:Pal.Muted '# AI Markdown of CWD -> clipboard'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre D:\Repo -Dev -Fold -S          '), (C $script:Pal.Muted '# Dev snapshot with folded chains & sizes'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre . -Html                        '), (C $script:Pal.Muted '# Save & open AMOLED interactive HTML'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'tre . -I *.ps1,*.cmd -Tree -Print  '), (C $script:Pal.Muted '# Filtered pure stdout classic tree'))
    Write-Host ''
}

function Convert-PatternList {
    param([string[]]$RawList)
    $list = New-Object System.Collections.Generic.List[object]
    if ($null -eq $RawList) { return $list }
    foreach ($entry in $RawList) {
        if ([string]::IsNullOrWhiteSpace($entry)) { continue }
        foreach ($part in ($entry -split ',')) {
            $p = $part.Trim()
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

    $rootInfo = [System.IO.DirectoryInfo]::new($RootFull)
    $rootMod = ''
    try { $rootMod = $rootInfo.LastWriteTime.ToString('dd-MM-yyyy HH:mm') } catch {}

    $rootTag = ''
    try {
        if (($rootInfo.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            $rootTag = 'link'
            $ctx.LinkCount++
        }
    } catch {}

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
            try { $subMod = $sub.LastWriteTime.ToString('dd-MM-yyyy HH:mm') } catch {}

            $isLink = $false
            try {
                $isLink = (($sub.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
            } catch {}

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

            $fLen = [long]0
            try { $fLen = $f.Length } catch {}
            $fMod = ''
            try { $fMod = $f.LastWriteTime.ToString('dd-MM-yyyy HH:mm') } catch {}

            $fLink = $false
            try { $fLink = (($f.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) } catch {}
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
                if ($ctx.Cap -gt 0 -and $ctx.NodeCount -ge $ctx.Cap) {
                    $ctx.Truncated = $true
                    break
                }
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
        [int]$MaxTopExtensions = 0
    )
    $sb = New-Object System.Text.StringBuilder(4096)
    $m = $Snap.Meta
    $st = $m.stats

    $exts = $m.topExtensions
    if ($MaxTopExtensions -gt 0 -and $exts.Count -gt $MaxTopExtensions) {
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
    $m = $Snap.Meta
    $jsonPayload = Render-Json -Snap $Snap -HtmlSafe:$true -MaxTopExtensions 12
    # Also guard any literal script-close or html-comment edge cases
    $jsonPayload = $jsonPayload.Replace('</', '<\/').Replace('<!--', '\u003c!--')
    $titleEsc = ConvertTo-HtmlText -Value $m.name

    $htmlTemplate = @'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>tre - __TITLE__</title>
<style>
  :root {
    --bg: #000000;
    --surface: #0b0b0c;
    --surface-2: #121215;
    --surface-hover: #19191e;
    --border: #222228;
    --text: #f4f4f5;
    --muted: #8e8e9a;
    --dim: #555562;
    --accent: #38bdf8;
    --accent-bg: rgba(56, 189, 248, 0.14);
    --violet: #a78bfa;
    --green: #4ade80;
    --amber: #fbbf24;
    --red: #f87171;
    --mark-bg: rgba(251, 191, 36, 0.28);
    --mark-text: #fde68a;
    --mono: ui-monospace, 'Cascadia Code', 'JetBrains Mono', Consolas, 'Courier New', monospace;
    --sans: system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif;
  }
  [data-theme="light"] {
    --bg: #f8fafc;
    --surface: #ffffff;
    --surface-2: #f1f5f9;
    --surface-hover: #e2e8f0;
    --border: #cbd5e1;
    --text: #0f172a;
    --muted: #475569;
    --dim: #94a3b8;
    --accent: #0284c7;
    --accent-bg: rgba(2, 132, 199, 0.12);
    --violet: #7c3aed;
    --green: #16a34a;
    --amber: #d97706;
    --red: #dc2626;
    --mark-bg: rgba(245, 158, 11, 0.25);
    --mark-text: #92400e;
  }
  * { box-sizing: border-box; }
  html, body {
    margin: 0; padding: 0;
    background: var(--bg); color: var(--text);
    font-family: var(--sans);
    -webkit-font-smoothing: antialiased;
  }
  .sticky-top {
    position: sticky; top: 0; z-index: 30;
    background: color-mix(in srgb, var(--bg) 92%, transparent);
    backdrop-filter: blur(10px);
    border-bottom: 1px solid var(--border);
  }
  .wrap { max-width: 1240px; margin: 0 auto; padding: 14px 18px; }
  .head-row {
    display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px;
  }
  .title-block { min-width: 0; flex: 1 1 360px; }
  .title-line { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
  .brand {
    font-family: var(--mono); font-size: 12px; font-weight: 700; letter-spacing: 0.08em;
    color: var(--accent); background: var(--accent-bg);
    border: 1px solid color-mix(in srgb, var(--accent) 40%, transparent);
    padding: 2px 8px; border-radius: 999px;
  }
  h1 {
    margin: 0; font-size: 20px; font-weight: 700; letter-spacing: -0.01em;
    text-wrap: balance; word-break: break-word;
  }
  .path-row {
    display: flex; align-items: center; gap: 8px; flex-wrap: wrap; margin-top: 4px;
    font-family: var(--mono); font-size: 12px; color: var(--muted);
  }
  .actions { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
  button {
    font-family: var(--sans); font-size: 12px; font-weight: 600;
    color: var(--text); background: var(--surface-2);
    border: 1px solid var(--border); border-radius: 8px;
    padding: 6px 11px; cursor: pointer; transition: background 0.12s, border-color 0.12s;
  }
  button:hover { background: var(--surface-hover); border-color: var(--muted); }
  button.primary {
    background: var(--accent-bg); color: var(--accent);
    border-color: color-mix(in srgb, var(--accent) 45%, transparent);
  }
  button.primary:hover { background: color-mix(in srgb, var(--accent) 24%, transparent); }
  .stats-row {
    display: flex; flex-wrap: wrap; gap: 8px; margin-top: 10px; align-items: center;
  }
  .stat-pill {
    font-family: var(--mono); font-size: 12px; color: var(--muted);
    background: var(--surface); border: 1px solid var(--border);
    padding: 3px 9px; border-radius: 6px;
  }
  .stat-pill b { color: var(--text); font-weight: 600; }
  .stat-pill.warn { color: var(--amber); border-color: color-mix(in srgb, var(--amber) 45%, transparent); }
  .controls-row {
    display: flex; flex-wrap: wrap; gap: 10px; margin-top: 10px; align-items: center;
  }
  .search-box {
    position: relative; flex: 1 1 260px; max-width: 440px;
  }
  .search-box input {
    width: 100%; background: var(--surface); color: var(--text);
    border: 1px solid var(--border); border-radius: 8px;
    padding: 7px 68px 7px 11px; font-family: var(--mono); font-size: 13px;
    outline: none;
  }
  .search-box input:focus { border-color: var(--accent); }
  .search-count {
    position: absolute; right: 10px; top: 50%; transform: translateY(-50%);
    font-family: var(--mono); font-size: 11px; color: var(--muted); pointer-events: none;
  }
  .depth-ctl {
    display: inline-flex; align-items: center; gap: 7px;
    background: var(--surface); border: 1px solid var(--border);
    border-radius: 8px; padding: 4px 10px; font-size: 12px; color: var(--muted);
  }
  .depth-ctl input[type="range"] { width: 92px; accent-color: var(--accent); cursor: pointer; }
  .depth-val { font-family: var(--mono); color: var(--text); min-width: 24px; text-align: right; }
  .chips-row {
    display: flex; flex-wrap: wrap; gap: 6px; margin-top: 10px; align-items: center;
  }
  .chip {
    font-family: var(--mono); font-size: 11px; padding: 3px 9px; border-radius: 999px;
    background: var(--surface); border: 1px solid var(--border); color: var(--muted);
    cursor: pointer; user-select: none;
  }
  .chip:hover { border-color: var(--muted); color: var(--text); }
  .chip.active {
    background: var(--accent-bg); color: var(--accent);
    border-color: color-mix(in srgb, var(--accent) 55%, transparent);
  }
  .tree-card {
    background: var(--surface); border: 1px solid var(--border); border-radius: 12px;
    margin-top: 14px; padding: 10px 8px; overflow-x: auto;
  }
  .tree-root { font-family: var(--mono); font-size: 13px; line-height: 1.55; }
  .node-row {
    display: flex; align-items: center; gap: 6px;
    padding: 2px 8px; border-radius: 6px; white-space: nowrap;
  }
  .node-row:hover { background: var(--surface-hover); }
  .twisty {
    display: inline-flex; align-items: center; justify-content: center;
    width: 16px; height: 16px; flex: 0 0 16px;
    color: var(--muted); font-size: 10px; cursor: pointer; user-select: none;
    transition: transform 0.12s ease;
  }
  .twisty.open { transform: rotate(90deg); color: var(--accent); }
  .twisty.leaf { cursor: default; color: var(--dim); }
  .n-name { color: var(--text); }
  .n-dir { color: var(--accent); font-weight: 600; cursor: pointer; }
  .n-meta {
    margin-left: auto; padding-left: 16px;
    font-size: 11px; color: var(--muted);
  }
  .badge {
    font-size: 10px; font-weight: 600; padding: 1px 6px; border-radius: 5px;
    border: 1px solid var(--border); color: var(--muted); background: var(--surface-2);
  }
  .badge.ignored { color: var(--muted); }
  .badge.link { color: var(--violet); border-color: color-mix(in srgb, var(--violet) 45%, transparent); }
  .badge.access { color: var(--red); border-color: color-mix(in srgb, var(--red) 45%, transparent); }
  .badge.depth { color: var(--amber); border-color: color-mix(in srgb, var(--amber) 45%, transparent); }
  .children {
    margin-left: 14px; padding-left: 10px;
    border-left: 1px solid var(--border);
  }
  .children.collapsed { display: none; }
  mark {
    background: var(--mark-bg); color: var(--mark-text);
    border-radius: 3px; padding: 0 2px;
  }
  .empty-state {
    padding: 28px 16px; text-align: center; color: var(--muted); font-size: 13px;
  }
  .toast {
    position: fixed; right: 20px; bottom: 20px; z-index: 50;
    background: var(--surface-2); color: var(--text);
    border: 1px solid var(--accent); border-radius: 10px;
    padding: 9px 14px; font-size: 12px; font-weight: 600;
    opacity: 0; transform: translateY(8px); pointer-events: none;
    transition: opacity 0.16s ease, transform 0.16s ease;
  }
  .toast.show { opacity: 1; transform: translateY(0); }
</style>
</head>
<body>
<div class="sticky-top">
  <div class="wrap">
    <div class="head-row">
      <div class="title-block">
        <div class="title-line">
          <span class="brand">TRE</span>
          <h1 id="hdr-name"></h1>
        </div>
        <div class="path-row">
          <span id="hdr-path"></span>
          <span>&middot;</span>
          <span id="hdr-date"></span>
          <span>&middot;</span>
          <span id="hdr-preset"></span>
        </div>
      </div>
      <div class="actions">
        <button id="btn-copy-md" class="primary" type="button">Copy as Markdown</button>
        <button id="btn-copy-path" type="button">Copy Path</button>
        <button id="btn-expand" type="button">Expand All</button>
        <button id="btn-collapse" type="button">Collapse All</button>
        <button id="btn-theme" type="button">Light</button>
      </div>
    </div>
    <div class="stats-row" id="stats-row"></div>
    <div class="controls-row">
      <div class="search-box">
        <input id="search-input" type="search" placeholder="Search files &amp; folders (e.g. .ps1, src/app)..." autocomplete="off">
        <span class="search-count" id="search-count"></span>
      </div>
      <label class="depth-ctl">
        <span>Depth</span>
        <input id="depth-range" type="range" min="1" max="10" value="2">
        <span class="depth-val" id="depth-val">2</span>
      </label>
    </div>
    <div class="chips-row" id="chips-row"></div>
  </div>
</div>

<div class="wrap">
  <div class="tree-card">
    <div id="tree-root" class="tree-root"></div>
  </div>
</div>
<div id="toast" class="toast"></div>

<script id="tre-data" type="application/json">__JSON_DATA__</script>
<script>
(function () {
  var data = JSON.parse(document.getElementById('tre-data').textContent);
  var meta = data.meta;
  var root = data.root;

  function fmtBytes(b) {
    if (b < 1024) return b + ' B';
    if (b < 1048576) return (b / 1024).toFixed(1) + ' KB';
    if (b < 1073741824) return (b / 1048576).toFixed(2) + ' MB';
    return (b / 1073741824).toFixed(2) + ' GB';
  }

  function showToast(msg) {
    var el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(showToast._t);
    showToast._t = setTimeout(function () { el.classList.remove('show'); }, 1800);
  }

  function copyText(text, label) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(function () {
        showToast(label + ' copied');
      }, function () { fallbackCopy(text, label); });
    } else {
      fallbackCopy(text, label);
    }
  }

  function fallbackCopy(text, label) {
    var ta = document.createElement('textarea');
    ta.value = text;
    ta.style.position = 'fixed';
    ta.style.left = '-9999px';
    document.body.appendChild(ta);
    ta.select();
    try { document.execCommand('copy'); showToast(label + ' copied'); }
    catch (e) { showToast('Copy failed'); }
    document.body.removeChild(ta);
  }

  // Theme toggle (AMOLED default)
  var btnTheme = document.getElementById('btn-theme');
  function applyTheme(t) {
    if (t === 'light') {
      document.documentElement.setAttribute('data-theme', 'light');
      btnTheme.textContent = 'AMOLED';
    } else {
      document.documentElement.removeAttribute('data-theme');
      btnTheme.textContent = 'Light';
    }
    try { localStorage.setItem('tre_theme', t); } catch (e) {}
  }
  try {
    if (localStorage.getItem('tre_theme') === 'light') applyTheme('light');
  } catch (e) {}
  btnTheme.addEventListener('click', function () {
    var cur = document.documentElement.getAttribute('data-theme') === 'light' ? 'light' : 'dark';
    applyTheme(cur === 'light' ? 'dark' : 'light');
  });

  // Header & stats
  document.getElementById('hdr-name').textContent = meta.name;
  document.getElementById('hdr-path').textContent = meta.path;
  document.getElementById('hdr-date').textContent = meta.generated;
  document.getElementById('hdr-preset').textContent = 'preset: ' + meta.preset;

  var statsRow = document.getElementById('stats-row');
  function addPill(label, val, warn) {
    var s = document.createElement('span');
    s.className = 'stat-pill' + (warn ? ' warn' : '');
    var b = document.createElement('b');
    b.textContent = String(val);
    s.appendChild(b);
    s.appendChild(document.createTextNode(' ' + label));
    statsRow.appendChild(s);
  }
  addPill('folders', meta.stats.folders);
  addPill('files', meta.stats.files);
  addPill('total', fmtBytes(meta.stats.bytes));
  if (meta.stats.ignored > 0) addPill('ignored', meta.stats.ignored);
  if (meta.stats.links > 0) addPill('links', meta.stats.links);
  if (meta.stats.errors > 0) addPill('errors', meta.stats.errors, true);
  if (meta.truncated) addPill('truncated @ ' + meta.cap, '', true);

  // Max tree depth & precompute file extensions
  var maxDepth = 1;
  function getExt(name) {
    var idx = name.lastIndexOf('.');
    if (idx <= 0 || idx === name.length - 1) return '(no ext)';
    return name.slice(idx).toLowerCase();
  }
  function measureDepth(node, d) {
    if (d > maxDepth) maxDepth = d;
    if (node.c && node.c.length) {
      for (var i = 0; i < node.c.length; i++) measureDepth(node.c[i], d + 1);
    }
  }
  measureDepth(root, 1);

  var depthRange = document.getElementById('depth-range');
  var depthVal = document.getElementById('depth-val');
  depthRange.max = String(Math.max(2, maxDepth));
  var initialDepth = Math.min(2, maxDepth);
  depthRange.value = String(initialDepth);
  depthVal.textContent = String(initialDepth);

  // Extension filter chips
  var activeExts = {};
  var chipsRow = document.getElementById('chips-row');
  function buildChips() {
    chipsRow.innerHTML = '';
    if (!meta.topExtensions || !meta.topExtensions.length) return;
    var allChip = document.createElement('span');
    allChip.className = 'chip active';
    allChip.textContent = 'All files';
    allChip.addEventListener('click', function () {
      activeExts = {};
      updateChipStates();
      renderFiltered();
    });
    chipsRow.appendChild(allChip);

    for (var i = 0; i < meta.topExtensions.length; i++) {
      (function (item) {
        var c = document.createElement('span');
        c.className = 'chip';
        c.dataset.ext = item.ext;
        c.textContent = item.ext + ' (' + item.count + ')';
        c.addEventListener('click', function () {
          if (activeExts[item.ext]) delete activeExts[item.ext];
          else activeExts[item.ext] = true;
          updateChipStates();
          renderFiltered();
        });
        chipsRow.appendChild(c);
      })(meta.topExtensions[i]);
    }
  }
  function updateChipStates() {
    var hasAny = Object.keys(activeExts).length > 0;
    var chips = chipsRow.querySelectorAll('.chip');
    for (var i = 0; i < chips.length; i++) {
      var ext = chips[i].dataset.ext;
      if (!ext) chips[i].classList.toggle('active', !hasAny);
      else chips[i].classList.toggle('active', !!activeExts[ext]);
    }
  }
  buildChips();

  var searchQuery = '';
  var targetExpandDepth = initialDepth;
  var treeRootEl = document.getElementById('tree-root');
  var searchCountEl = document.getElementById('search-count');

  function makeBadge(tag) {
    var b = document.createElement('span');
    var cls = 'badge';
    if (tag === 'ignored') cls += ' ignored';
    else if (tag === 'link') cls += ' link';
    else if (tag === 'depth limit') cls += ' depth';
    else cls += ' access';
    b.className = cls;
    b.textContent = tag;
    return b;
  }

  function appendHighlightedName(parent, text, query) {
    if (!query) {
      parent.textContent = text;
      return;
    }
    var low = text.toLowerCase();
    var q = query.toLowerCase();
    var idx = low.indexOf(q);
    if (idx === -1) {
      parent.textContent = text;
      return;
    }
    var pos = 0;
    while (idx !== -1) {
      if (idx > pos) parent.appendChild(document.createTextNode(text.slice(pos, idx)));
      var mk = document.createElement('mark');
      mk.textContent = text.slice(idx, idx + q.length);
      parent.appendChild(mk);
      pos = idx + q.length;
      idx = low.indexOf(q, pos);
    }
    if (pos < text.length) parent.appendChild(document.createTextNode(text.slice(pos)));
  }

  function filterNode(node, parentPath, q, hasExtFilter, stats) {
    var curPath = parentPath ? (parentPath + '/' + node.n) : node.n;
    var qMatch = !q || curPath.toLowerCase().indexOf(q) !== -1;

    if (node.t === 'f') {
      var extOk = !hasExtFilter || !!activeExts[getExt(node.n)];
      if (qMatch && extOk) {
        stats.matches++;
        return { node: node, children: null, directMatch: !!q && qMatch };
      }
      return null;
    }

    var keptChildren = [];
    var kids = node.c || [];
    for (var i = 0; i < kids.length; i++) {
      var childRes = filterNode(kids[i], curPath, q, hasExtFilter, stats);
      if (childRes) keptChildren.push(childRes);
    }

    if (keptChildren.length > 0 || (q && qMatch && !hasExtFilter)) {
      if (q && qMatch) stats.matches++;
      return { node: node, children: keptChildren, directMatch: !!q && qMatch };
    }
    if (!q && !hasExtFilter) {
      return { node: node, children: keptChildren, directMatch: false };
    }
    return null;
  }

  function renderDomNode(entry, depth, forceExpandAll, autoExpandFiltered) {
    var node = entry.node;
    var isDir = (node.t === 'd');
    var childrenEntries = entry.children;
    if (childrenEntries === null && isDir && node.c) {
      childrenEntries = [];
      for (var k = 0; k < node.c.length; k++) {
        childrenEntries.push({ node: node.c[k], children: null, directMatch: false });
      }
    }
    var hasKids = isDir && childrenEntries && childrenEntries.length > 0;

    var wrap = document.createElement('div');
    var row = document.createElement('div');
    row.className = 'node-row';

    var twisty = document.createElement('span');
    twisty.className = 'twisty' + (hasKids ? '' : ' leaf');
    twisty.textContent = hasKids ? '\u25B6' : (isDir ? '\u25AB' : '\u00B7');
    row.appendChild(twisty);

    var nameSpan = document.createElement('span');
    nameSpan.className = isDir ? 'n-name n-dir' : 'n-name';
    appendHighlightedName(nameSpan, isDir ? (node.n + '/') : node.n, searchQuery.trim());
    row.appendChild(nameSpan);

    if (node.tag) {
      row.appendChild(makeBadge(node.tag));
    }

    var metaSpan = document.createElement('span');
    metaSpan.className = 'n-meta';
    if (isDir) {
      if (!node.tag) {
        metaSpan.textContent = node.dc + ' dirs \u00B7 ' + node.fc + ' files \u00B7 ' + fmtBytes(node.s);
      }
    } else {
      metaSpan.textContent = fmtBytes(node.s) + (node.m ? (' \u00B7 ' + node.m.slice(0, 10)) : '');
    }
    row.appendChild(metaSpan);
    wrap.appendChild(row);

    if (hasKids) {
      var childContainer = document.createElement('div');
      var shouldOpen = forceExpandAll || autoExpandFiltered || (depth < targetExpandDepth);
      childContainer.className = 'children' + (shouldOpen ? '' : ' collapsed');
      if (shouldOpen) twisty.classList.add('open');

      var rendered = false;
      function ensureChildrenRendered() {
        if (rendered) return;
        rendered = true;
        var frag = document.createDocumentFragment();
        for (var i = 0; i < childrenEntries.length; i++) {
          frag.appendChild(renderDomNode(childrenEntries[i], depth + 1, forceExpandAll, autoExpandFiltered));
        }
        childContainer.appendChild(frag);
      }

      if (shouldOpen) {
        ensureChildrenRendered();
      }

      function toggle() {
        var isCollapsed = childContainer.classList.contains('collapsed');
        if (isCollapsed) {
          ensureChildrenRendered();
          childContainer.classList.remove('collapsed');
          twisty.classList.add('open');
        } else {
          childContainer.classList.add('collapsed');
          twisty.classList.remove('open');
        }
      }
      twisty.addEventListener('click', toggle);
      nameSpan.addEventListener('click', toggle);
      wrap.appendChild(childContainer);
    }

    return wrap;
  }

  var currentTreeEntry = null;
  function renderFiltered(forceExpandAll) {
    var q = searchQuery.trim().toLowerCase();
    var hasExt = Object.keys(activeExts).length > 0;
    var stats = { matches: 0 };
    var filtered = (q || hasExt)
      ? filterNode(root, '', q, hasExt, stats)
      : { node: root, children: null, directMatch: false };

    currentTreeEntry = filtered;
    treeRootEl.innerHTML = '';

    if (q || hasExt) {
      searchCountEl.textContent = stats.matches + ' match' + (stats.matches === 1 ? '' : 'es');
    } else {
      searchCountEl.textContent = '';
    }

    if (!filtered) {
      var emp = document.createElement('div');
      emp.className = 'empty-state';
      emp.textContent = 'No files or folders match the active filter.';
      treeRootEl.appendChild(emp);
      return;
    }

    var autoExpand = !!(q || hasExt);
    treeRootEl.appendChild(renderDomNode(filtered, 0, !!forceExpandAll, autoExpand));
  }

  renderFiltered(false);

  var searchTimer = null;
  document.getElementById('search-input').addEventListener('input', function (e) {
    searchQuery = e.target.value;
    clearTimeout(searchTimer);
    searchTimer = setTimeout(function () { renderFiltered(false); }, 140);
  });

  depthRange.addEventListener('input', function (e) {
    targetExpandDepth = parseInt(e.target.value, 10) || 1;
    depthVal.textContent = String(targetExpandDepth);
    renderFiltered(false);
  });

  document.getElementById('btn-expand').addEventListener('click', function () {
    var total = meta.stats.folders + meta.stats.files;
    if (total > 3000 && !confirm('Expand all ' + total + ' items? This may take a moment.')) return;
    targetExpandDepth = maxDepth;
    depthRange.value = String(maxDepth);
    depthVal.textContent = String(maxDepth);
    renderFiltered(true);
  });

  document.getElementById('btn-collapse').addEventListener('click', function () {
    targetExpandDepth = 1;
    depthRange.value = '1';
    depthVal.textContent = '1';
    renderFiltered(false);
  });

  document.getElementById('btn-copy-path').addEventListener('click', function () {
    copyText(meta.path, 'Path');
  });

  document.getElementById('btn-copy-md').addEventListener('click', function () {
    var lines = [];
    function walkMd(entry, indent) {
      var n = entry.node;
      var pad = '';
      for (var i = 0; i < indent; i++) pad += '  ';
      var lbl = (n.t === 'd') ? (n.n + '/') : n.n;
      var suf = n.tag ? (' [' + n.tag + ']') : '';
      lines.push(pad + lbl + suf);
      var kids = entry.children;
      if (kids === null && n.t === 'd' && n.c) {
        kids = [];
        for (var j = 0; j < n.c.length; j++) kids.push({ node: n.c[j], children: null });
      }
      if (kids) {
        for (var k = 0; k < kids.length; k++) walkMd(kids[k], indent + 1);
      }
    }
    var src = currentTreeEntry || { node: root, children: null };
    walkMd(src, 0);
    var body = lines.join('\n');
    var maxRun = 0;
    var runs = body.match(/\u0060+/g);
    if (runs) {
      for (var r = 0; r < runs.length; r++) {
        if (runs[r].length > maxRun) maxRun = runs[r].length;
      }
    }
    var fence = '';
    for (var f = 0; f < Math.max(3, maxRun + 1); f++) fence += '\u0060';
    var isFiltered = !!(searchQuery.trim() || Object.keys(activeExts).length > 0);
    var statLine = 'Folders: ' + meta.stats.folders + ' | Files: ' + meta.stats.files + ' | Size: ' + fmtBytes(meta.stats.bytes) + ' | Ignored: ' + meta.stats.ignored + (isFiltered ? ' (filtered view)' : '');
    var md = '# Folder Tree: ' + meta.name + '\n' +
      'Path: \u0060' + meta.path + '\u0060 | Generated: ' + meta.generated + ' | Preset: ' + meta.preset + '\n' +
      statLine + '\n\n' +
      fence + 'text\n' + body + '\n' + fence;
    copyText(md, 'Markdown');
  });
})();
</script>
</body>
</html>
'@

    $parts = $htmlTemplate -split '__JSON_DATA__', 2
    return ($parts[0].Replace('__TITLE__', $titleEsc) + $jsonPayload + $parts[1].Replace('__TITLE__', $titleEsc))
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
    try {
        Set-Clipboard -Value $Text
        return [pscustomobject]@{ Ok = $true; TooLarge = $false; Bytes = $bytes; Msg = "Copied UTF-8 ($(Format-Bytes -Bytes $bytes))" }
    } catch {
        return [pscustomobject]@{ Ok = $false; TooLarge = $false; Bytes = $bytes; Msg = "Clipboard failed: $($_.Exception.Message)" }
    }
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
    $q = '"' + $FilePath + '"'
    if ($codeCmd) {
        Start-Process -FilePath $codeCmd.Source -ArgumentList $q -WindowStyle Hidden
    } elseif ($nppCmd) {
        Start-Process -FilePath $nppCmd.Source -ArgumentList $q
    } elseif ([System.IO.File]::Exists($nppDefault)) {
        Start-Process -FilePath $nppDefault -ArgumentList $q
    } else {
        Start-Process -FilePath 'notepad.exe' -ArgumentList $q
    }
}

function Reveal-InExplorer {
    param([string]$FilePath)
    if ([string]::IsNullOrWhiteSpace($FilePath) -or -not [System.IO.File]::Exists($FilePath)) { return }
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"' + $FilePath + '"')
}

function Select-FolderDialog {
    param([string]$InitialDirectory)
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Select a folder to snapshot with tre'
        if (-not [string]::IsNullOrWhiteSpace($InitialDirectory) -and [System.IO.Directory]::Exists($InitialDirectory)) {
            $dlg.SelectedPath = $InitialDirectory
        }
        $res = $dlg.ShowDialog()
        if ($res -eq [System.Windows.Forms.DialogResult]::OK) {
            return $dlg.SelectedPath
        }
    } catch {}
    return $null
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
    $lines = if ([string]::IsNullOrEmpty($Payload)) { 0 } else { ($Payload -split "`r?`n").Count }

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
        Write-Host ("    " + (C $script:Pal.Muted $Hint))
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
        Write-Host ('  ' + (C $script:Pal.Cyan '[t]') + ' Change folder  ' + (C $script:Pal.Cyan '[b]') + ' Browse  ' + (C $script:Pal.Violet '[f]') + ' Cycle format  ' + (C $script:Pal.Amber '[p]') + ' Cycle preset  ' + (C $script:Pal.Muted '[l]') + ' Depth')
        Write-Host ('  ' + (C $script:Pal.Green '[s]') + ' Sizes  ' + (C $script:Pal.Green '[d]') + ' Dates  ' + (C $script:Pal.Green '[o]') + ' Fold  ' + (C $script:Pal.Green '[y]') + ' OnlyDirs  ' + (C $script:Pal.Muted '[h]') + ' Help  ' + (C $script:Pal.Muted '[q]') + ' Quit')
        $act1Label = if ($Config.Format -eq 'Html') { 'Save (No Open)' } else { 'Clipboard' }
        Write-Host ('  ' + (C $script:Pal.Bold '[1]') + " $act1Label  " + (C $script:Pal.Bold '[2]') + ' Save & Open  ' + (C $script:Pal.Bold '[3]') + ' Save & Reveal  ' + (C $script:Pal.Muted '[Enter] Default Run'))
        Write-Host ''

        $choice = (Read-Trimmed '  tre >').ToLowerInvariant()
        if ($choice -eq 'q') { return }
        elseif ($choice -eq 'h' -or $choice -eq '?') {
            Show-HelpCheatSheet
            $null = Read-Trimmed '  Press Enter to return'
        } elseif ($choice -eq 'b') {
            $picked = Select-FolderDialog -InitialDirectory $curDir
            if ($picked) { $curDir = $picked }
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
}

function Uninstall-SendToShortcut {
    $S = $script:Sym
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
}

function Invoke-SendToFlow {
    param(
        [string]$FirstPath,
        [string[]]$RestArgs,
        [hashtable]$Config
    )
    $S = $script:Sym
    Show-HeaderCard -Subtitle 'Explorer SendTo Snapshot'

    $targetRaw = if ($script:PathExplicit -or -not [string]::IsNullOrWhiteSpace($FirstPath)) { $FirstPath } else { '' }
    if ([string]::IsNullOrWhiteSpace($targetRaw) -and $null -ne $RestArgs -and $RestArgs.Count -gt 0) {
        $targetRaw = $RestArgs[0]
    }
    if ([string]::IsNullOrWhiteSpace($targetRaw)) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) No folder was passed from SendTo."))
        $script:ExitCode = 1
        $null = Read-Trimmed '  Press Enter to close'
        return
    }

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
} finally {
    try {
        [Console]::OutputEncoding = $origOutEnc
        [Console]::InputEncoding  = $origInEnc
    } catch {}
}

exit $script:ExitCode
