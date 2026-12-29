# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    ctx - Fast, colorful Git context packer & audit bundler for Windows Terminal (PS 5.1+).
.DESCRIPTION
    Packs repo AI_CONTEXT.md, git status/commits, tracked/untracked file tree, and targeted
    files (with wildcard/directory expansion) or full repo contents (-Full) into Markdown for
    clipboard, stdout (-Print), or _diffs/yyMMdd_HHmmss_<repo>[_<slug>]_ctx.md (-Save). Includes an interactive dashboard (-Menu).
.PARAMETER ArgsList
    Optional target repo (name, substring, or directory) followed by file/folder/glob patterns.
.PARAMETER RootDir
    Directory scanned for Git repositories (default: CTX_ROOT_DIR or $env:USERPROFILE\Documents\GitHub).
.PARAMETER Full
    Include all tracked and untracked non-ignored files (auto-skips lockfiles/minified assets).
.PARAMETER IncludeLockfiles
    Keep lockfiles and minified assets when -Full is active.
.PARAMETER Menu
    Force opening the interactive multi-repo dashboard even inside a repository.
.PARAMETER Save
    Save generated context bundle to OutDir (yyMMdd_HHmmss_<repo>[_<slug>]_ctx.md).
.PARAMETER Here
    Save output file into the current working directory instead of OutDir (implies -Save).
.PARAMETER OutDir
    Custom output directory for saved bundles (default: CTX_ROOT_DIR\_diffs or $env:USERPROFILE\Documents\GitHub\_diffs; implies -Save).
.PARAMETER Open
    Save and open the output file in VS Code, Notepad++, or Notepad (implies -Save).
.PARAMETER Reveal
    Save and reveal the output file in File Explorer (selected; implies -Save).
.PARAMETER Print
    Print generated Markdown bundle to stdout.
.PARAMETER NoClip
    Skip copying the bundle to the Windows clipboard.
.PARAMETER MaxFileKB
    Maximum per-file size limit in KB (default: 100).
.PARAMETER ClipLimitKB
    Maximum clipboard payload size in KB (default: 512).
.PARAMETER Help
    Display the full colorful cheat sheet and options reference.
.EXAMPLE
    ctx
.EXAMPLE
    ctx gists scripts/*.ps1
.EXAMPLE
    ctx my-repo -Full -Save -Reveal
.EXAMPLE
    ctx -Menu
#>
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$ArgsList,

    [string]$RootDir = $(if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }),
    [switch]$Full,
    [switch]$IncludeLockfiles,
    [switch]$Menu,
    [switch]$Save,
    [switch]$Here,
    [string]$OutDir = (Join-Path $(if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }) '_diffs'),
    [switch]$Open,
    [switch]$Reveal,
    [switch]$Print,
    [switch]$NoClip,
    [int]$MaxFileKB = 100,
    [int]$ClipLimitKB = 512,

    [Alias('h')]
    [switch]$Help
)

$origOutEnc = [Console]::OutputEncoding
$origInEnc  = [Console]::InputEncoding
try {
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $utf8NoBom
    [Console]::InputEncoding  = $utf8NoBom
} catch {}

$script:ExitCode = 0
$script:UseColor = $false
try {
    if ($Host.UI.SupportsVirtualTerminal) { $script:UseColor = $true }
    elseif ($env:WT_SESSION -or $env:TERM_PROGRAM) { $script:UseColor = $true }
} catch {}
$script:Esc = [char]27
$script:NoiseRegex = '(^|/)(package-lock\.json|pnpm-lock\.yaml|yarn\.lock|bun\.lockb?|Cargo\.lock|poetry\.lock|Pipfile\.lock|composer\.lock)$|\.(min\.js|min\.css|map)$'
$script:SecretFileRegex = '(?i)^(?!.*\.(example|sample|template)$)(?:.*[/\\])?(\.env(\..+)?$|\.dev\.vars(\..+)?$|[^/\\]+\.env$|\.(npmrc|pypirc)$|id_(rsa|ed25519)[^/\\]*$|secrets?\.(json|ya?ml|toml)$|(credentials|service[-_]account.*)\.json$|[^/\\]*\.(pem|key|p12|pfx|jks|keystore|kdbx|ppk)$|[^/\\]*\.private\.ahk$)'
$script:OutDirBound = $PSBoundParameters.ContainsKey('OutDir')
$script:LangMap = @{
    ps1 = 'powershell'; psm1 = 'powershell'; js = 'javascript'; mjs = 'javascript'
    ts = 'typescript'; py = 'python'; kt = 'kotlin'; kts = 'kotlin'
    md = 'markdown'; yml = 'yaml'; yaml = 'yaml'; sh = 'bash'; cmd = 'bat'; bat = 'bat'
    json = 'json'; html = 'html'; css = 'css'; toml = 'toml'; svg = 'xml'; xml = 'xml'
}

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
    if ($Bytes -lt 1024) { return "$Bytes B" }
    if ($Bytes -lt 1048576) { return ('{0:N1} KB' -f ($Bytes / 1024)) }
    return ('{0:N2} MB' -f ($Bytes / 1048576))
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    $w = 74
    $horiz = [string]::new($S.H, $w)
    Write-Host ""
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  CTX  $($S.Mid)  Command Reference & Cheat Sheet"
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($w)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'USAGE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'ctx                            '), 'Inside repo: instant pack; outside: dashboard')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'ctx <repo|dir> [file|glob ...] '), 'Direct pack with optional files/folders/globs')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'ctx -Menu                      '), 'Force stay-open multi-repo dashboard')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'TARGETS & FILE SELECTION'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '<name> | <substr> | <path> | . '), 'Exact repo, unambiguous substring, path, or CWD')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '<file> | <dir> | <glob>        '), 'Expand *, ? and directories via git ls-files')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-RootDir <dir>                 '), 'Repo scan root (default: CTX_ROOT_DIR or GitHub)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'MODES & FILTERS'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Full              '), 'Include all tracked & untracked non-ignored files')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-IncludeLockfiles  '), 'Keep lockfiles & *.min.*/*.map in -Full mode')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-MaxFileKB <N>     '), 'Max per-file size in KB (default: 100)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'OUTPUT & CLIPBOARD'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Save              '), 'Save yyMMdd_HHmmss_<repo>[_<slug>]_ctx.md to OutDir')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Here              '), 'Save into current dir instead of _diffs (implies -Save)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-OutDir <path>     '), 'Custom dir (def: CTX_ROOT_DIR\_diffs; implies -Save)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Open              '), 'Save + open in VS Code / Notepad++ / Notepad')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Reveal            '), 'Save + reveal output in File Explorer (selected)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-Print             '), 'Print generated Markdown bundle to stdout')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-NoClip            '), 'Skip copying to clipboard')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-ClipLimitKB <N>   '), 'Clipboard size cap in KB (default: 512)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'DASHBOARD HOTKEYS'))
    Write-Host ("    " + (C $script:Pal.Muted '[f] Full  [s] Save  [v] View  [e] Explore  [c] Clear _ctx  [r] Refresh  [h/?] Help  [q] Quit'))
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ctx                             '), (C $script:Pal.Muted '# Instant context pack inside current repo'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ctx gists scripts/*.ps1         '), (C $script:Pal.Muted '# Substring repo match + wildcard files'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ctx my-repo -Full -Save -Reveal '), (C $script:Pal.Muted '# Full audit saved to _diffs & revealed'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'ctx -Menu                       '), (C $script:Pal.Muted '# Open interactive multi-repo dashboard'))
    Write-Host ""
}

function Get-SafeFence {
    param([AllowEmptyString()][string]$Content)
    $maxRun = 0
    if (-not [string]::IsNullOrEmpty($Content)) {
        foreach ($m in [regex]::Matches($Content, '`+')) {
            if ($m.Length -gt $maxRun) { $maxRun = $m.Length }
        }
    }
    return ('`' * [Math]::Max(4, $maxRun + 1))
}

function ConvertTo-Win32Arg {
    param([AllowEmptyString()][string]$Arg)
    if ($null -eq $Arg -or $Arg -eq '') { return '""' }
    if ($Arg -notmatch '[\s"]') { return $Arg }
    return '"' + ($Arg -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Invoke-Git {
    param([string]$RepoDir, [string[]]$GitArgs)
    $allGitArgs = New-Object System.Collections.Generic.List[string]
    foreach ($a in @('-c', 'color.ui=never', '-c', 'core.quotepath=false')) { $allGitArgs.Add($a) }
    if (-not [string]::IsNullOrWhiteSpace($RepoDir)) { $allGitArgs.Add('-C'); $allGitArgs.Add($RepoDir) }
    foreach ($a in $GitArgs) { $allGitArgs.Add($a) }

    $psi = [System.Diagnostics.ProcessStartInfo]::new('git', (($allGitArgs | ForEach-Object { ConvertTo-Win32Arg $_ }) -join ' '))
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $psi.StandardErrorEncoding  = [System.Text.UTF8Encoding]::new($false)
    if (-not [string]::IsNullOrWhiteSpace($RepoDir) -and (Test-Path -LiteralPath $RepoDir -PathType Container)) {
        $psi.WorkingDirectory = $RepoDir
    }
    $proc = [System.Diagnostics.Process]::Start($psi)
    try {
        $outTask = $proc.StandardOutput.ReadToEndAsync()
        $errTask = $proc.StandardError.ReadToEndAsync()
        $proc.WaitForExit()
        return [pscustomobject]@{ Code = $proc.ExitCode; Out = $outTask.Result; Err = $errTask.Result }
    }
    finally {
        if ($null -ne $proc) { $proc.Dispose() }
    }
}

function Resolve-RepoRoot {
    param([string]$DirPath)
    if ([string]::IsNullOrWhiteSpace($DirPath) -or -not (Test-Path -LiteralPath $DirPath -PathType Container)) { return $null }
    $res = Invoke-Git -RepoDir $DirPath -GitArgs @('rev-parse', '--show-toplevel')
    if ($res.Code -ne 0 -or [string]::IsNullOrWhiteSpace($res.Out)) { return $null }
    return [System.IO.Path]::GetFullPath(($res.Out.Trim() -replace '/', '\')).TrimEnd('\', '/')
}

function Get-RepoSummary {
    param([string]$RepoPath)
    $name = [System.IO.Path]::GetFileName($RepoPath.TrimEnd('\', '/'))
    $stRes = Invoke-Git -RepoDir $RepoPath -GitArgs @('status', '--porcelain=v2', '--branch', '--untracked-files=all', '-z')

    $hasHead = $false; $headShort = ''; $branch = '(unborn)'; $ahead = 0; $behind = 0
    $staged = 0; $unstaged = 0; $untracked = 0

    if ($stRes.Code -eq 0 -and -not [string]::IsNullOrEmpty($stRes.Out)) {
        $tokens = $stRes.Out.Split([char]0)
        for ($i = 0; $i -lt $tokens.Length; $i++) {
            $t = $tokens[$i]
            if ([string]::IsNullOrEmpty($t)) { continue }
            if ($t.StartsWith('# branch.oid ')) {
                $oid = $t.Substring(13).Trim()
                if ($oid -ne '(initial)') { $hasHead = $true; $headShort = $oid.Substring(0, [Math]::Min(7, $oid.Length)) }
            } elseif ($t.StartsWith('# branch.head ')) {
                $bh = $t.Substring(14).Trim()
                $branch = if ($bh -eq '(detached)' -and $headShort) { "@$headShort" } else { $bh }
            } elseif ($t -match '^# branch\.ab \+(\d+) -(\d+)') {
                $ahead = [int]$Matches[1]; $behind = [int]$Matches[2]
            } elseif ($t.StartsWith('1 ') -and $t.Length -ge 4) {
                if ($t[2] -ne '.') { $staged++ }
                if ($t[3] -ne '.') { $unstaged++ }
            } elseif ($t.StartsWith('2 ') -and $t.Length -ge 4) {
                if ($t[2] -ne '.') { $staged++ }
                if ($t[3] -ne '.') { $unstaged++ }
                $i++
            } elseif ($t.StartsWith('u ')) {
                $unstaged++
            } elseif ($t.StartsWith('? ')) {
                $untracked++
            }
        }
    }

    $hasAi = Test-Path -LiteralPath (Join-Path $RepoPath 'AI_CONTEXT.md') -PathType Leaf
    return [pscustomobject]@{
        Name         = $name
        Path         = $RepoPath
        HasHead      = $hasHead
        Branch       = $branch
        HeadShort    = $headShort
        Ahead        = $ahead
        Behind       = $behind
        Staged       = $staged
        Unstaged     = $unstaged
        Untracked    = $untracked
        IsDirty      = (($staged + $unstaged + $untracked) -gt 0)
        HasAiContext = $hasAi
    }
}

function Get-GitHubRepos {
    param([string]$Root)
    if (-not (Test-Path -LiteralPath $Root -PathType Container)) { return @() }
    $dirs = Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue | Sort-Object Name
    $list = New-Object System.Collections.Generic.List[object]
    foreach ($d in $dirs) {
        if (Test-Path -LiteralPath (Join-Path $d.FullName '.git')) {
            $list.Add((Get-RepoSummary -RepoPath $d.FullName))
        }
    }
    return @($list.ToArray())
}

function Test-BinaryFile {
    param([string]$FilePath)
    $fs = [System.IO.File]::OpenRead($FilePath)
    try {
        $buf = New-Object byte[] 4096
        $read = $fs.Read($buf, 0, $buf.Length)
        for ($i = 0; $i -lt $read; $i++) { if ($buf[$i] -eq 0) { return $true } }
        return $false
    } finally { $fs.Dispose() }
}

function Copy-TextToClipboard {
    param([string]$Text, [int]$LimitKB)
    if ([string]::IsNullOrEmpty($Text)) { return 'Skipped (empty)' }
    $bytes = [System.Text.Encoding]::UTF8.GetByteCount($Text)
    if ($bytes -gt ([long]$LimitKB * 1024)) { return "Skipped (> $LimitKB KB)" }
    try {
        Set-Clipboard -Value $Text
        return "Copied UTF-8 ($(Format-Bytes $bytes))"
    } catch {
        return "Clipboard failed: $($_.Exception.Message)"
    }
}

function Open-OutputFile {
    param([string[]]$Paths)
    $codeCmd    = Get-Command 'code' -ErrorAction SilentlyContinue
    $nppCmd     = Get-Command 'notepad++' -ErrorAction SilentlyContinue
    $nppDefault = 'C:\Program Files\Notepad++\notepad++.exe'
    foreach ($p in $Paths) {
        if ([string]::IsNullOrWhiteSpace($p) -or -not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
        $q = '"' + $p + '"'
        if ($codeCmd) {
            Start-Process -FilePath $codeCmd.Source -ArgumentList $q -WindowStyle Hidden
        } elseif ($nppCmd) {
            Start-Process -FilePath $nppCmd.Source -ArgumentList $q
        } elseif (Test-Path -LiteralPath $nppDefault -PathType Leaf) {
            Start-Process -FilePath $nppDefault -ArgumentList $q
        } else {
            Start-Process -FilePath 'notepad.exe' -ArgumentList $q
        }
    }
}

function Reveal-OutputFile {
    param([string[]]$Paths)
    $valid = @($Paths | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_ -PathType Leaf) })
    if ($valid.Count -eq 0) { return }
    $target = $valid[$valid.Count - 1]
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"' + $target + '"')
}

function Resolve-TargetRepo {
    param([string[]]$PosArgs, [string]$RootDir, [string]$CwdPath)

    $cwdRepoRoot = Resolve-RepoRoot -DirPath $CwdPath
    if ($PosArgs.Count -eq 0) {
        if ($cwdRepoRoot) {
            return [pscustomobject]@{ Ok = $true; RepoRoot = $cwdRepoRoot; ReqFiles = @(); FromCwd = $true; NotInRepo = $false; Error = '' }
        }
        return [pscustomobject]@{ Ok = $false; RepoRoot = $null; ReqFiles = @(); FromCwd = $false; NotInRepo = $true; Error = '' }
    }

    $first = $PosArgs[0]
    $rest = if ($PosArgs.Count -gt 1) { @($PosArgs[1..($PosArgs.Count - 1)]) } else { @() }

    $ghCand = $null
    $ghIsNonRepoDir = $false
    if ($first -notmatch '[/\\:*?]' -and $first -ne '.' -and $first -ne '..') {
        $ghCand = Join-Path $RootDir $first
        if (Test-Path -LiteralPath $ghCand -PathType Container) {
            $candRoot = Resolve-RepoRoot -DirPath $ghCand
            if ($candRoot) {
                return [pscustomobject]@{ Ok = $true; RepoRoot = $candRoot; ReqFiles = $rest; FromCwd = $false; NotInRepo = $false; Error = '' }
            }
            $ghIsNonRepoDir = $true
        }
    }

    if ($cwdRepoRoot -and $first -ne '.' -and $first -ne '..' -and $first -notmatch '[*?]') {
        $probeList = if ([System.IO.Path]::IsPathRooted($first)) {
            @($first)
        } else {
            @((Join-Path $CwdPath $first), (Join-Path $cwdRepoRoot $first))
        }
        foreach ($p in $probeList) {
            if (Test-Path -LiteralPath $p) {
                $fullP = [System.IO.Path]::GetFullPath($p).TrimEnd('\', '/')
                if ($fullP.StartsWith($cwdRepoRoot + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                    return [pscustomobject]@{ Ok = $true; RepoRoot = $cwdRepoRoot; ReqFiles = @($PosArgs); FromCwd = $true; NotInRepo = $false; Error = '' }
                }
            }
        }
    }

    if ($ghIsNonRepoDir) {
        return [pscustomobject]@{ Ok = $false; RepoRoot = $null; ReqFiles = @(); FromCwd = $false; NotInRepo = $false; Error = "Not a Git repository: $ghCand" }
    }

    if ($first -notmatch '[/\\:*?]' -and $first -ne '.' -and $first -ne '..') {
        $allRepos = @(Get-GitHubRepos -Root $RootDir)
        $hits = @($allRepos | Where-Object { $_.Name -like "*$first*" })
        if ($hits.Count -eq 1) {
            return [pscustomobject]@{ Ok = $true; RepoRoot = $hits[0].Path; ReqFiles = $rest; FromCwd = $false; NotInRepo = $false; Error = '' }
        }
        if ($hits.Count -gt 1) {
            $names = ($hits | ForEach-Object { $_.Name }) -join ', '
            return [pscustomobject]@{ Ok = $false; RepoRoot = $null; ReqFiles = @(); FromCwd = $false; NotInRepo = $false; Error = "Ambiguous repository '$first'. Matches: $names" }
        }
    }

    if ($first -notmatch '[*?]') {
        $dirCand = if ([System.IO.Path]::IsPathRooted($first)) { $first } else { Join-Path $CwdPath $first }
        if (Test-Path -LiteralPath $dirCand -PathType Container) {
            $matchedDir = [System.IO.Path]::GetFullPath($dirCand).TrimEnd('\', '/')
            $candRoot = Resolve-RepoRoot -DirPath $matchedDir
            if (-not $candRoot) {
                return [pscustomobject]@{ Ok = $false; RepoRoot = $null; ReqFiles = @(); FromCwd = $false; NotInRepo = $false; Error = "Not a Git repository: $matchedDir" }
            }
            if ($first -ne '.' -and $first -ne '..' -and $cwdRepoRoot -and ($candRoot -ieq $cwdRepoRoot) -and ($matchedDir -ine $candRoot)) {
                return [pscustomobject]@{ Ok = $true; RepoRoot = $candRoot; ReqFiles = @($PosArgs); FromCwd = $true; NotInRepo = $false; Error = '' }
            }
            return [pscustomobject]@{ Ok = $true; RepoRoot = $candRoot; ReqFiles = $rest; FromCwd = $false; NotInRepo = $false; Error = '' }
        }
    }

    if ($cwdRepoRoot) {
        return [pscustomobject]@{ Ok = $true; RepoRoot = $cwdRepoRoot; ReqFiles = @($PosArgs); FromCwd = $true; NotInRepo = $false; Error = '' }
    }

    return [pscustomobject]@{ Ok = $false; RepoRoot = $null; ReqFiles = @(); FromCwd = $false; NotInRepo = $false; Error = "Target not found and CWD is not inside a Git repo: $first" }
}

function New-CtxFileName {
    param(
        [datetime]$RunTime,
        [string]$RepoName,
        [bool]$UseFull,
        [bool]$IncludeLockfiles,
        [string[]]$ReqFiles,
        [string]$OutDir
    )
    $safeRepo = ($RepoName -replace '[<>:"/\\|?*\s]+', '-').Trim('-', '_')
    if ([string]::IsNullOrWhiteSpace($safeRepo)) { $safeRepo = 'repo' }
    $stamp = $RunTime.ToString('yyMMdd_HHmmss')
    $slug = ''
    if ($UseFull) {
        $slug = if ($IncludeLockfiles) { 'full_locks' } else { 'full' }
    } elseif ($ReqFiles.Count -gt 0) {
        $labels = New-Object System.Collections.Generic.List[string]
        foreach ($rf in $ReqFiles) {
            $norm = ($rf -replace '\\', '/').TrimEnd('/')
            if ([string]::IsNullOrWhiteSpace($norm)) { continue }
            $leaf = if ($norm -match '/') { $norm.Substring($norm.LastIndexOf('/') + 1) } else { $norm }
            $leaf = $leaf -replace '[*?]', 'x'
            if (-not [string]::IsNullOrWhiteSpace($leaf) -and $leaf -notmatch '^\.+$') { $labels.Add($leaf) }
        }
        if ($labels.Count -gt 0) {
            $take = [Math]::Min(2, $labels.Count)
            $extraTag = if ($labels.Count -gt 2) { "+$($labels.Count - 2)" } else { '' }
            $prefix = ($labels.GetRange(0, $take)) -join '_'
            $prefix = $prefix -replace '[<>:"/\\|?*\s]+', '-'
            $prefix = $prefix -replace '-{2,}', '-'
            $prefix = $prefix.Trim('-', '_', '.')
            $maxPrefix = 36 - $extraTag.Length
            if ($prefix.Length -gt $maxPrefix) {
                $prefix = $prefix.Substring(0, $maxPrefix).Trim('-', '_', '.')
            }
            $slug = if ($prefix) { "$prefix$extraTag" } else { '' }
        }
    }

    $base = if ($slug) { "${stamp}_${safeRepo}_${slug}" } else { "${stamp}_${safeRepo}" }
    $name = "${base}_ctx.md"
    if (-not [string]::IsNullOrWhiteSpace($OutDir)) {
        $n = 2
        while (Test-Path -LiteralPath (Join-Path $OutDir $name)) {
            $name = "${base}_${n}_ctx.md"
            $n++
        }
    }
    return $name
}

function Resolve-TargetFiles {
    param(
        [string]$RepoRoot,
        [string]$CwdPath,
        [bool]$FromCwd,
        [string[]]$LsLines,
        [string[]]$ReqFiles,
        [bool]$UseFull,
        [bool]$ExcludeNoise,
        [bool]$DoSave,
        [string]$OutPath,
        [System.Collections.Generic.HashSet[string]]$UntrackedSet = $null
    )
    $entries = New-Object System.Collections.Generic.List[object]
    $seenRel = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $repoClean = $RepoRoot.TrimEnd('\', '/')
    $repoName  = [System.IO.Path]::GetFileName($repoClean)
    $skipPriorCtxDir = ''
    $skipCtxRegex = ''
    if ($DoSave -and -not [string]::IsNullOrWhiteSpace($OutPath)) {
        $outFullNorm = [System.IO.Path]::GetFullPath($OutPath)
        $outDirNorm  = [System.IO.Path]::GetDirectoryName($outFullNorm).TrimEnd('\', '/')
        if ($outDirNorm -ieq $repoClean -or $outDirNorm.StartsWith($repoClean + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
            $skipPriorCtxDir = $outDirNorm
            $safeRepoName = ($repoName -replace '[<>:"/\\|?*\s]+', '-').Trim('-', '_')
            $repoNamePattern = if ($safeRepoName -and $safeRepoName -ine $repoName) {
                "(?:$([regex]::Escape($repoName))|$([regex]::Escape($safeRepoName)))"
            } else {
                [regex]::Escape($repoName)
            }
            $skipCtxRegex = "(?i)^(\d{6}_\d{6}_)?${repoNamePattern}(_.+)?_ctx\.md$"
        }
    }

    function Test-SkipOutput {
        param([string]$FileFull, [string]$RelLine)
        if (-not $DoSave -or -not $OutPath) { return $false }
        if ($FileFull -ieq $OutPath) { return $true }
        if ($skipPriorCtxDir) {
            $fDir = [System.IO.Path]::GetDirectoryName($FileFull).TrimEnd('\', '/')
            if ($fDir -ieq $skipPriorCtxDir) {
                $fName = [System.IO.Path]::GetFileName($FileFull)
                if ($fName -match $skipCtxRegex -and ($null -ne $UntrackedSet -and $UntrackedSet.Contains($RelLine))) {
                    return $true
                }
            }
        }
        return $false
    }

    if ($ReqFiles.Count -gt 0) {
        $cwdClean = $CwdPath.TrimEnd('\', '/')
        $cwdRelPrefix = ''
        if ($FromCwd -and $cwdClean.StartsWith($repoClean + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
            $cwdRelPrefix = ($cwdClean.Substring($repoClean.Length + 1) -replace '\\', '/').TrimEnd('/')
        }

        foreach ($rf in $ReqFiles) {
            if ($rf -match '[*?]') {
                $patRepo = ($rf -replace '\\', '/') -replace '^\./', ''
                $rxMain = '^' + ([regex]::Escape($patRepo) -replace '\\\*', '.*' -replace '\\\?', '.') + '$'
                $rxCwd  = if ($cwdRelPrefix) { '^' + ([regex]::Escape("$cwdRelPrefix/$patRepo") -replace '\\\*', '.*' -replace '\\\?', '.') + '$' } else { $null }
                $hitAny = $false
                foreach ($line in $LsLines) {
                    if ([regex]::IsMatch($line, $rxMain, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase) -or ($rxCwd -and [regex]::IsMatch($line, $rxCwd, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase))) {
                        $hitAny = $true
                        $fFull = [System.IO.Path]::GetFullPath((Join-Path $RepoRoot ($line -replace '/', '\')))
                        if (Test-SkipOutput -FileFull $fFull -RelLine $line) { continue }
                        if ($seenRel.Add($line)) {
                            $entries.Add([pscustomobject]@{ Rel = $line; Full = $fFull; Status = 'file'; Note = '' })
                        }
                    }
                }
                if (-not $hitAny -and $seenRel.Add("glob:$patRepo")) {
                    $entries.Add([pscustomobject]@{ Rel = $patRepo; Full = ''; Status = 'miss_glob'; Note = $rf })
                }
                continue
            }

            $full = if ([System.IO.Path]::IsPathRooted($rf)) {
                [System.IO.Path]::GetFullPath($rf)
            } else {
                $repoCand = [System.IO.Path]::GetFullPath((Join-Path $RepoRoot $rf))
                if ((Test-Path -LiteralPath $repoCand) -or -not $FromCwd) { $repoCand }
                else {
                    $cwdCand = [System.IO.Path]::GetFullPath((Join-Path $CwdPath $rf))
                    if (Test-Path -LiteralPath $cwdCand) { $cwdCand } else { $repoCand }
                }
            }

            if (Test-Path -LiteralPath $full -PathType Container) {
                $fullClean = $full.TrimEnd('\', '/')
                if ($fullClean -ieq $repoClean) {
                    foreach ($line in $LsLines) {
                        $fFull = [System.IO.Path]::GetFullPath((Join-Path $RepoRoot ($line -replace '/', '\')))
                        if (Test-SkipOutput -FileFull $fFull -RelLine $line) { continue }
                        if ($seenRel.Add($line)) {
                            $entries.Add([pscustomobject]@{ Rel = $line; Full = $fFull; Status = 'file'; Note = '' })
                        }
                    }
                } elseif ($fullClean.StartsWith($repoClean + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                    $dirRel = ($fullClean.Substring($repoClean.Length + 1) -replace '\\', '/').TrimEnd('/')
                    $dirHits = @($LsLines | Where-Object { $_.StartsWith("$dirRel/", [System.StringComparison]::OrdinalIgnoreCase) })
                    if ($dirHits.Count -eq 0) {
                        if ($seenRel.Add("dir:$dirRel")) {
                            $entries.Add([pscustomobject]@{ Rel = $dirRel; Full = $full; Status = 'empty_dir'; Note = $rf })
                        }
                    } else {
                        foreach ($line in $dirHits) {
                            $fFull = [System.IO.Path]::GetFullPath((Join-Path $RepoRoot ($line -replace '/', '\')))
                            if (Test-SkipOutput -FileFull $fFull -RelLine $line) { continue }
                            if ($seenRel.Add($line)) {
                                $entries.Add([pscustomobject]@{ Rel = $line; Full = $fFull; Status = 'file'; Note = '' })
                            }
                        }
                    }
                } else {
                    $relLabel = $rf -replace '\\', '/'
                    if ($seenRel.Add($relLabel)) {
                        $entries.Add([pscustomobject]@{ Rel = $relLabel; Full = $full; Status = 'file'; Note = $rf })
                    }
                }
                continue
            }

            $relLabel = if ($full.StartsWith($repoClean + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                $full.Substring($repoClean.Length + 1) -replace '\\', '/'
            } else { $rf -replace '\\', '/' }
            if ($seenRel.Add($relLabel)) {
                $entries.Add([pscustomobject]@{ Rel = $relLabel; Full = $full; Status = 'file'; Note = $rf })
            }
        }
    }
    elseif ($UseFull) {
        foreach ($line in $LsLines) {
            if ($line -ieq 'AI_CONTEXT.md') { continue }
            $fFull = [System.IO.Path]::GetFullPath((Join-Path $RepoRoot ($line -replace '/', '\')))
            if (Test-SkipOutput -FileFull $fFull -RelLine $line) { continue }
            if (-not $seenRel.Add($line)) { continue }
            if ($ExcludeNoise -and $line -match $script:NoiseRegex) {
                $entries.Add([pscustomobject]@{ Rel = $line; Full = $fFull; Status = 'noise'; Note = '' })
            } else {
                $entries.Add([pscustomobject]@{ Rel = $line; Full = $fFull; Status = 'file'; Note = '' })
            }
        }
    }

    return @($entries.ToArray() | Sort-Object Rel)
}

function Invoke-ContextPack {
    param(
        [string]$RepoRoot,
        [string[]]$ReqFiles,
        [bool]$FromCwd,
        [string]$CwdPath,
        [hashtable]$State
    )
    $repoName = [System.IO.Path]::GetFileName($RepoRoot.TrimEnd('\', '/'))
    $runTime = Get-Date
    $useFull = $State.Full -and ($ReqFiles.Count -eq 0)

    $brRes = Invoke-Git -RepoDir $RepoRoot -GitArgs @('rev-parse', '--abbrev-ref', 'HEAD')
    $branch = if ($brRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($brRes.Out)) {
        $b = $brRes.Out.Trim(); if ($b -eq 'HEAD') { '(detached)' } else { $b }
    } else { '(unborn)' }
    $shaRes = Invoke-Git -RepoDir $RepoRoot -GitArgs @('rev-parse', '--short', 'HEAD')
    $headSha = if ($shaRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($shaRes.Out)) { $shaRes.Out.Trim() } else { '(none)' }

    $cmdParts = New-Object System.Collections.Generic.List[string]
    $cmdParts.Add($(if ($repoName -match '\s') { '"' + $repoName + '"' } else { $repoName }))
    foreach ($rf in $ReqFiles) {
        $cmdParts.Add($(if ($rf -match '\s') { '"' + $rf + '"' } else { $rf }))
    }
    if ($useFull) { $cmdParts.Add('-Full') }
    if ($useFull -and $State.IncludeLockfiles) { $cmdParts.Add('-IncludeLockfiles') }
    if ($State.MaxFileKB -ne 100) { $cmdParts.Add("-MaxFileKB $($State.MaxFileKB)") }
    if ($State.Save) {
        if ($State.UseHere) { $cmdParts.Add('-Here') } else { $cmdParts.Add('-Save') }
    }
    if ($State.AutoReveal) { $cmdParts.Add('-Reveal') }
    if ($State.AutoOpen)   { $cmdParts.Add('-Open') }
    $genStamp = $runTime.ToString('dd-MM-yyyy HH:mm:ss')
    $reconCmd = 'ctx ' + ($cmdParts -join ' ')

    $bt = '`'; $f3 = '```'
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("# Context Pack: $repoName`nBranch: $bt$branch$bt | HEAD: $bt$headSha$bt`nGenerated: $genStamp | Command: $bt$reconCmd$bt`n`n## AI_CONTEXT.md`n")

    $aiPath = Join-Path $RepoRoot 'AI_CONTEXT.md'
    $hasAiContext = Test-Path -LiteralPath $aiPath -PathType Leaf
    if ($hasAiContext) {
        try {
            $aiText = ([System.IO.File]::ReadAllText($aiPath, [System.Text.UTF8Encoding]::new($false)) -replace "`r`n", "`n").TrimEnd("`n")
            [void]$sb.Append($(if ([string]::IsNullOrWhiteSpace($aiText)) { "_AI_CONTEXT.md is empty._`n" } else { "$aiText`n" }))
        } catch {
            [void]$sb.Append("_Error reading AI_CONTEXT.md: $($_.Exception.Message)_`n")
        }
    } else {
        [void]$sb.Append("_No AI_CONTEXT.md found._`n")
    }

    $stRes = Invoke-Git -RepoDir $RepoRoot -GitArgs @('status', '-sb')
    $stText = if ($stRes.Out) { ($stRes.Out -replace "`r`n", "`n").TrimEnd("`n") } else { '(unavailable)' }
    $lgRes = Invoke-Git -RepoDir $RepoRoot -GitArgs @('log', '-n', '5', '--oneline')
    $lgText = if ($lgRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($lgRes.Out)) {
        ($lgRes.Out -replace "`r`n", "`n").TrimEnd("`n")
    } else { '(no commits yet)' }
    [void]$sb.Append("`n## Git Status & Recent Commits`n${f3}text`n$stText`n$f3`n${f3}text`n$lgText`n$f3`n")

    $lsRes = Invoke-Git -RepoDir $RepoRoot -GitArgs @('ls-files', '--cached', '--others', '--exclude-standard', '-z')
    $lsLines = if ($lsRes.Code -eq 0 -and -not [string]::IsNullOrEmpty($lsRes.Out)) {
        @($lsRes.Out.Split([char]0) | Where-Object { -not [string]::IsNullOrEmpty($_) } | Sort-Object)
    } else { @() }
    [void]$sb.Append("`n## Files`n")
    [void]$sb.Append($(if ($lsLines.Count -gt 0) { "${f3}text`n" + ($lsLines -join "`n") + "`n$f3`n" } else { "_No tracked or untracked files._`n" }))

    $outPath = ''
    $untrackedSet = $null
    if ($State.Save) {
        $outName = New-CtxFileName -RunTime $runTime -RepoName $repoName -UseFull $useFull `
            -IncludeLockfiles ([bool]$State.IncludeLockfiles) -ReqFiles $ReqFiles -OutDir $State.OutDir
        $outPath = Join-Path $State.OutDir $outName
        $repoClean = $RepoRoot.TrimEnd('\', '/')
        $outDirNorm = [System.IO.Path]::GetDirectoryName([System.IO.Path]::GetFullPath($outPath)).TrimEnd('\', '/')
        if ($outDirNorm -ieq $repoClean -or $outDirNorm.StartsWith($repoClean + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
            $untrackedSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
            $unRes = Invoke-Git -RepoDir $RepoRoot -GitArgs @('ls-files', '--others', '--exclude-standard', '-z')
            if ($unRes.Code -eq 0 -and -not [string]::IsNullOrEmpty($unRes.Out)) {
                foreach ($u in $unRes.Out.Split([char]0)) {
                    if (-not [string]::IsNullOrEmpty($u)) { [void]$untrackedSet.Add($u) }
                }
            }
        }
    }

    $targets = @(Resolve-TargetFiles -RepoRoot $RepoRoot -CwdPath $CwdPath -FromCwd $FromCwd `
        -LsLines $lsLines -ReqFiles $ReqFiles -UseFull $useFull -ExcludeNoise (-not $State.IncludeLockfiles) `
        -DoSave $State.Save -OutPath $outPath -UntrackedSet $untrackedSet)

    $maxFileBytes = [long]$State.MaxFileKB * 1024
    $includedFull = 0
    $skippedCount = 0

    if ($targets.Count -gt 0) {
        $secTitle = if ($useFull) { 'Repository Files (Full)' } else { 'Requested Files' }
        [void]$sb.Append("`n## $secTitle`n")
        foreach ($item in $targets) {
            $relLabel = $item.Rel
            if ($item.Status -eq 'miss_glob') {
                $skippedCount++
                Write-Host (C $script:Pal.Amber "  Warning: no files matched pattern '$($item.Note)'")
                [void]$sb.Append("`n### $relLabel`n_Skipped: no files matched pattern '$($item.Note)'._`n")
                continue
            }
            if ($item.Status -eq 'empty_dir') {
                $skippedCount++
                Write-Host (C $script:Pal.Amber "  Warning: no tracked/non-ignored files in directory '$($item.Note)'")
                [void]$sb.Append("`n### $relLabel`n_Skipped: directory contains no tracked/non-ignored files._`n")
                continue
            }
            if ($item.Status -eq 'noise') {
                $skippedCount++
                [void]$sb.Append("`n### $relLabel`n_Skipped: lockfile or minified asset._`n")
                continue
            }

            $full = $item.Full
            $fileName = [System.IO.Path]::GetFileName($full)
            if ($fileName -match $script:SecretFileRegex) {
                $skippedCount++
                Write-Host (C $script:Pal.Amber "  Warning: skipped potential secret file '$relLabel'")
                [void]$sb.Append("`n### $relLabel`n_Skipped: potential secret file._`n")
                continue
            }
            if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
                $skippedCount++
                $labelDisp = if ($item.Note) { $item.Note } else { $relLabel }
                Write-Host (C $script:Pal.Amber "  Warning: skipped missing or non-file path '$labelDisp'")
                [void]$sb.Append("`n### $relLabel`n_Skipped: file not found or is a directory._`n")
                continue
            }

            try {
                $fileLen = ([System.IO.FileInfo]::new($full)).Length
                if ($fileLen -gt $maxFileBytes) {
                    $skippedCount++
                    Write-Host (C $script:Pal.Amber ("  Warning: skipped '$relLabel' ({0:N1} KB > $($State.MaxFileKB) KB limit; use -MaxFileKB to raise)" -f ($fileLen / 1024)))
                    [void]$sb.Append("`n### $relLabel`n_Skipped: exceeds $($State.MaxFileKB) KB limit ($fileLen B)._`n")
                    continue
                }
                if ($fileLen -gt 0 -and (Test-BinaryFile -FilePath $full)) {
                    $skippedCount++
                    if (-not $useFull) {
                        Write-Host (C $script:Pal.Amber "  Warning: skipped binary file '$relLabel'")
                    }
                    [void]$sb.Append("`n### $relLabel`n_Skipped: binary file._`n")
                    continue
                }
                $content = ([System.IO.File]::ReadAllText($full, [System.Text.UTF8Encoding]::new($false)) -replace "`r`n", "`n").TrimEnd("`n")
            } catch {
                $skippedCount++
                Write-Host (C $script:Pal.Amber "  Warning: skipped unreadable file '$relLabel': $($_.Exception.Message)")
                [void]$sb.Append("`n### $relLabel`n_Skipped: read error ($($_.Exception.Message))._`n")
                continue
            }

            $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant().TrimStart('.')
            $lang = if ($script:LangMap.ContainsKey($ext)) { $script:LangMap[$ext] } else { $ext }
            $fence = Get-SafeFence -Content $content
            [void]$sb.Append("`n### $relLabel`n$fence$lang`n$content`n$fence`n")
            $includedFull++
        }
    }

    $bundle = $sb.ToString().TrimEnd("`n")

    $savedAt = ''
    $State.LastOutPath = ''
    if ($State.Save -and $outPath) {
        [void][System.IO.Directory]::CreateDirectory($State.OutDir)
        [System.IO.File]::WriteAllText($outPath, $bundle, [System.Text.UTF8Encoding]::new($false))
        $savedAt = Get-Date -Format 'HH:mm:ss'
        $State.LastOutPath = $outPath
    }

    $bytes  = [System.Text.Encoding]::UTF8.GetByteCount($bundle)
    $tokens = [math]::Ceiling($bytes / 4)
    $clipMsg = if ($State.NoClip) { 'Skipped (-NoClip)' } else { Copy-TextToClipboard -Text $bundle -LimitKB $State.ClipLimitKB }

    if ($State.Print) { Write-Output $bundle }

    Show-PackResult -RepoName $repoName -Branch $branch -HeadSha $headSha -HasAiContext $hasAiContext `
        -UseFull $useFull -HasReqFiles ($ReqFiles.Count -gt 0) -Included $includedFull -Skipped $skippedCount `
        -Listed $lsLines.Count -Bytes $bytes -Tokens $tokens -SavedAt $savedAt -OutPath $outPath -ClipMsg $clipMsg

    if ($State.AutoOpen -and $outPath)   { Open-OutputFile -Paths @($outPath) }
    if ($State.AutoReveal -and $outPath) { Reveal-OutputFile -Paths @($outPath) }
}

function Show-PackResult {
    param(
        [string]$RepoName, [string]$Branch, [string]$HeadSha, [bool]$HasAiContext,
        [bool]$UseFull, [bool]$HasReqFiles, [int]$Included, [int]$Skipped, [int]$Listed,
        [long]$Bytes, [long]$Tokens, [string]$SavedAt, [string]$OutPath, [string]$ClipMsg
    )
    $tokStr = if ($Tokens -ge 1000) { "{0:N1}k" -f ($Tokens / 1000) } else { "$Tokens" }
    $aiBadge = if ($HasAiContext) { C $script:Pal.Green "$($script:Sym.Check) found" } else { C $script:Pal.Amber "$($script:Sym.Cross) missing" }
    $modeTag = if ($UseFull) { 'Full Audit' } elseif ($HasReqFiles) { 'Targeted' } else { 'Context' }

    Write-Host ""
    if ($OutPath) {
        Write-Host ("  {0} {1} {2}  {3}  {4}" -f (C $script:Pal.Green $script:Sym.Check), (C $script:Pal.Bold $RepoName), (C $script:Pal.Violet "($Branch @ $HeadSha)"), (C $script:Pal.Muted $script:Sym.Arrow), (C $script:Pal.Cyan $OutPath))
    } else {
        Write-Host ("  {0} {1} {2}" -f (C $script:Pal.Green $script:Sym.Check), (C $script:Pal.Bold $RepoName), (C $script:Pal.Violet "($Branch @ $HeadSha)"))
    }
    Write-Host ("    Mode: {0}   AI_CONTEXT.md: {1}   Files: {2} packed, {3} skipped ({4} listed)" -f $modeTag, $aiBadge, $Included, $Skipped, $Listed)
    $metaLine = "    Size: {0}   Est: ~{1} tokens" -f (Format-Bytes $Bytes), $tokStr
    if ($SavedAt) { $metaLine += "   Saved: $SavedAt" }
    Write-Host $metaLine
    if ($ClipMsg) {
        $clipColor = if ($ClipMsg -like 'Copied*') { $script:Pal.Green } elseif ($ClipMsg -like '*(-NoClip)*') { $script:Pal.Muted } else { $script:Pal.Amber }
        Write-Host ("    Clipboard: " + (C $clipColor $ClipMsg))
    }
}

function Render-Dashboard {
    param([object[]]$Repos, [hashtable]$State, [string]$StatusBanner)
    $S = $script:Sym
    $w = 76
    $horiz = [string]::new($S.H, $w)
    $modeTag = if ($State.Full) { 'Full' } else { 'Context' }
    $saveTag = if ($State.Save) { 'Save ON' } else { 'Clip only' }

    Write-Host ""
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $rightTag = "Mode: $modeTag ($saveTag)  "
    $leftTag  = "  CTX   $($State.RootDir)"
    $maxLeft  = $w - $rightTag.Length - 2
    if ($leftTag.Length -gt $maxLeft) { $leftTag = $leftTag.Substring(0, [Math]::Max(12, $maxLeft - 3)) + '...' }
    $gap = ' ' * [Math]::Max(1, ($w - $leftTag.Length - $rightTag.Length))
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $leftTag) + $gap + (C $script:Pal.Violet $rightTag) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))

    if ($StatusBanner) { Write-Host ("  " + $StatusBanner) }
    if ($Repos.Count -eq 0) {
        Write-Host (C $script:Pal.Amber "  No Git repositories found in $($State.RootDir)")
        return
    }

    Write-Host ""
    Write-Host ("   {0}  {1}  {2}  {3}  {4}" -f (C $script:Pal.Muted '# '), (C $script:Pal.Muted ('Repository'.PadRight(25))), (C $script:Pal.Muted ('Branch'.PadRight(13))), (C $script:Pal.Muted 'AI_CONTEXT'), (C $script:Pal.Muted 'Status'))
    Write-Host ("   " + (C $script:Pal.Dim ([string]::new($S.H, 76))))

    for ($i = 0; $i -lt $Repos.Count; $i++) {
        $r = $Repos[$i]
        $num = ('{0,2}' -f ($i + 1))
        $nameCol = if ($r.Name.Length -gt 25) { $r.Name.Substring(0, 22) + '...' } else { $r.Name.PadRight(25) }
        $div = ''
        if ($r.Ahead -gt 0)  { $div += " $($S.Up)$($r.Ahead)" }
        if ($r.Behind -gt 0) { $div += " $($S.Down)$($r.Behind)" }
        $brPlain = $r.Branch + $div
        if ($brPlain.Length -gt 13) { $brPlain = $brPlain.Substring(0, 10) + '...' }
        $brCol = $brPlain.PadRight(13)

        $aiCol = if ($r.HasAiContext) { C $script:Pal.Green ($S.Check + (' ' * 9)) } else { C $script:Pal.Amber ($S.Cross + (' ' * 9)) }

        if ($r.IsDirty) {
            $parts = @()
            if ($r.Staged -gt 0)    { $parts += "$($r.Staged) staged" }
            if ($r.Unstaged -gt 0)  { $parts += "$($r.Unstaged) modified" }
            if ($r.Untracked -gt 0) { $parts += "$($r.Untracked) untracked" }
            $stText = C $script:Pal.Amber ("$($S.Dot) " + ($parts -join ', '))
        } else {
            $headInfo = if ($r.HasHead) { "($($r.HeadShort))" } else { '(empty)' }
            $stText = (C $script:Pal.Green "$($S.Check) clean ") + (C $script:Pal.Muted $headInfo)
        }
        $nameStyled = if ($r.IsDirty) { C $script:Pal.Bold $nameCol } else { $nameCol }
        Write-Host ("   {0}  {1}  {2}  {3}  {4}" -f (C $script:Pal.Cyan $num), $nameStyled, (C $script:Pal.Violet $brCol), $aiCol, $stText)
    }

    Write-Host ""
    Write-Host (C $script:Pal.Muted '  Pick: <#> | <name> | <substr> [file|glob ...]')
    Write-Host (C $script:Pal.Muted '  Keys: [f] Full  [s] Save  [v] View  [e] Explore  [c] Clear _ctx  [r] Refresh  [h/?] Help  [q] Quit')
}

function Resolve-DashboardRepo {
    param([string]$Token, [object[]]$Repos)
    if ($Token -match '^\d+$') {
        $i = [int]$Token
        if ($i -ge 1 -and $i -le $Repos.Count) {
            return [pscustomobject]@{ Ok = $true; Repo = $Repos[$i - 1]; Error = '' }
        }
        return [pscustomobject]@{ Ok = $false; Repo = $null; Error = "Invalid repo #: $Token" }
    }
    $exact = @($Repos | Where-Object { $_.Name -ieq $Token })
    if ($exact.Count -eq 1) { return [pscustomobject]@{ Ok = $true; Repo = $exact[0]; Error = '' } }
    $hits = @($Repos | Where-Object { $_.Name -like "*$Token*" })
    if ($hits.Count -eq 1) { return [pscustomobject]@{ Ok = $true; Repo = $hits[0]; Error = '' } }
    if ($hits.Count -gt 1) {
        $names = ($hits | ForEach-Object { $_.Name }) -join ', '
        return [pscustomobject]@{ Ok = $false; Repo = $null; Error = "Ambiguous '$Token': $names" }
    }
    return [pscustomobject]@{ Ok = $false; Repo = $null; Error = "No repository matched '$Token'." }
}

function Invoke-Dashboard {
    param([hashtable]$State, [string]$CwdPath)
    $repos = @(Get-GitHubRepos -Root $State.RootDir)
    $banner = ''
    $lastSaved = @()

    while ($true) {
        Render-Dashboard -Repos $repos -State $State -StatusBanner $banner
        $banner = ''
        Write-Host ""
        Write-Host (C $script:Pal.Cyan '  ctx') -NoNewline
        Write-Host ' > ' -NoNewline
        $raw = Read-Host
        if ($null -eq $raw) { return }
        $cmd = $raw.Trim()
        if ([string]::IsNullOrWhiteSpace($cmd) -or $cmd -ieq 'q') { return }

        if ($cmd -eq '?' -or $cmd -ieq 'h' -or $cmd -ieq 'help') {
            Show-HelpCheatSheet
            Write-Host (C $script:Pal.Muted '  Press Enter to return to dashboard...') -NoNewline
            $null = Read-Host
            continue
        }
        if ($cmd -ieq 'r') {
            $repos  = @(Get-GitHubRepos -Root $State.RootDir)
            $banner = C $script:Pal.Green "$($script:Sym.Check) Refreshed $($repos.Count) repositories."
            continue
        }
        if ($cmd -ieq 'f') {
            $State.Full = -not $State.Full
            $banner = C $script:Pal.Violet "Full mode $(if ($State.Full) { 'ON (all tracked/untracked files)' } else { 'OFF (summary + AI_CONTEXT)' })."
            continue
        }
        if ($cmd -ieq 's') {
            $State.Save = -not $State.Save
            $banner = C $script:Pal.Violet "Save to $($State.OutDir) $(if ($State.Save) { 'ON' } else { 'OFF (clipboard only)' })."
            continue
        }
        if ($cmd -ieq 'v') {
            if ($lastSaved.Count -gt 0) {
                Open-OutputFile -Paths $lastSaved
                $banner = C $script:Pal.Green "$($script:Sym.Check) Opened $($lastSaved[-1])."
            } else {
                $banner = C $script:Pal.Amber 'Nothing saved yet in this session.'
            }
            continue
        }
        if ($cmd -ieq 'e') {
            if ($lastSaved.Count -gt 0) {
                Reveal-OutputFile -Paths $lastSaved
                $banner = C $script:Pal.Green "$($script:Sym.Check) Revealed in Explorer."
            } else {
                $banner = C $script:Pal.Amber 'Nothing saved yet in this session.'
            }
            continue
        }
        if ($cmd -ieq 'c') {
            if (Test-Path -LiteralPath $State.OutDir -PathType Container) {
                $files = @(Get-ChildItem -LiteralPath $State.OutDir -File -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -like '*_ctx.md' })
                if ($files.Count -eq 0) {
                    $banner = C $script:Pal.Muted 'No *_ctx.md files to clear.'
                } else {
                    $inCwd = $State.OutDir -ieq $CwdPath.TrimEnd('\', '/')
                    $promptMsg = if ($inCwd) {
                        "  Delete $($files.Count) *_ctx.md file(s) in CURRENT directory ($($State.OutDir))? [y/N] "
                    } else {
                        "  Delete $($files.Count) *_ctx.md file(s) in $($State.OutDir)? [y/N] "
                    }
                    Write-Host (C $script:Pal.Amber $promptMsg) -NoNewline
                    $ans = Read-Host
                    if ($null -ne $ans -and $ans.Trim() -match '^(y|yes)$') {
                        $files | Remove-Item -Force
                        $banner = C $script:Pal.Green "$($script:Sym.Check) Cleaned $($files.Count) file(s)."
                    } else { $banner = C $script:Pal.Muted 'Cleanup cancelled.' }
                }
            } else { $banner = C $script:Pal.Muted "No output folder yet ($($State.OutDir))." }
            continue
        }

        $parts = @($cmd -split '\s+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        $pickRes = Resolve-DashboardRepo -Token $parts[0] -Repos $repos
        if (-not $pickRes.Ok) {
            $banner = C $script:Pal.Amber $pickRes.Error
            continue
        }
        $pickFiles = if ($parts.Count -gt 1) { @($parts[1..($parts.Count - 1)]) } else { @() }
        Invoke-ContextPack -RepoRoot $pickRes.Repo.Path -ReqFiles $pickFiles -FromCwd $false -CwdPath $CwdPath -State $State
        if ($State.LastOutPath) { $lastSaved = @($State.LastOutPath) }
        $repos = @(Get-GitHubRepos -Root $State.RootDir)
        $banner = C $script:Pal.Green "$($script:Sym.Check) Packed $($pickRes.Repo.Name). Ready for next command."
    }
}

function Main {
    $posArgs = @($ArgsList | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $helpTokens = @('--help', '-help', '/?', '-?', '/h', '-h')
    if ($Help -or @($posArgs | Where-Object { $helpTokens -contains $_.ToLowerInvariant() }).Count -gt 0) {
        Show-HelpCheatSheet
        return
    }

    if (-not (Get-Command 'git' -ErrorAction SilentlyContinue)) {
        Write-Host (C $script:Pal.Red 'Error: git was not found on PATH. Install Git and reopen your terminal.')
        $script:ExitCode = 1
        return
    }

    $cwdPath = (Get-Location).ProviderPath
    if (-not [string]::IsNullOrWhiteSpace($RootDir) -and -not [System.IO.Path]::IsPathRooted($RootDir)) {
        $RootDir = [System.IO.Path]::GetFullPath((Join-Path $cwdPath $RootDir))
    }
    $destDir = if ($Here) {
        $cwdPath
    } elseif ([System.IO.Path]::IsPathRooted($OutDir)) {
        $OutDir
    } else {
        Join-Path $cwdPath $OutDir
    }
    $destDir = [System.IO.Path]::GetFullPath($destDir).TrimEnd('\', '/')

    $doSave = $Save.IsPresent -or $Here.IsPresent -or $script:OutDirBound -or $Reveal.IsPresent -or $Open.IsPresent
    $state = @{
        RootDir          = $RootDir
        OutDir           = $destDir
        Full             = $Full.IsPresent
        IncludeLockfiles = $IncludeLockfiles.IsPresent
        Save             = $doSave
        UseHere          = $Here.IsPresent
        AutoOpen         = $Open.IsPresent
        AutoReveal       = $Reveal.IsPresent
        Print            = $Print.IsPresent
        NoClip           = $NoClip.IsPresent
        MaxFileKB        = $MaxFileKB
        ClipLimitKB      = $ClipLimitKB
        LastOutPath      = ''
    }

    if ($Menu) {
        Invoke-Dashboard -State $state -CwdPath $cwdPath
        return
    }

    $res = Resolve-TargetRepo -PosArgs $posArgs -RootDir $RootDir -CwdPath $cwdPath
    if (-not $res.Ok) {
        if ($res.NotInRepo) {
            Invoke-Dashboard -State $state -CwdPath $cwdPath
            return
        }
        Write-Host (C $script:Pal.Amber ("  " + $res.Error))
        Write-Host (C $script:Pal.Muted "  Hint: run 'ctx -Menu' to pick a repo or 'ctx -h' for help.")
        $script:ExitCode = 1
        return
    }

    Invoke-ContextPack -RepoRoot $res.RepoRoot -ReqFiles $res.ReqFiles -FromCwd $res.FromCwd -CwdPath $cwdPath -State $state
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
