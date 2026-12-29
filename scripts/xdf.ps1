# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    xdf - Colorful, fast Git diff & AI context exporter for Windows Terminal (PS 5.1+).
.DESCRIPTION
    Resolves repos via argument, current directory, or a stay-open multi-repo dashboard over RootDir.
    Supports WIP+untracked (temp GIT_INDEX_FILE), staged, unstaged, HEAD, commit spans, branches,
    stashes, pure .diff patches, and AI-ready .md context bundles with lossless UTF-8 clipboard copy.
.PARAMETER Target
    Repo name/substring, path, '.', or multi-select expression ('1,3', '1-4', 'dirty', 'all').
.PARAMETER Mode
    Comparison mode: wip (default), staged, unstaged, head, commits, branch, or stash.
.PARAMETER Range
    Explicit commit/branch rev or range (e.g. 'main...HEAD', 'HEAD~3..HEAD', 'a1b2c3d').
.PARAMETER Last
    Export the last N commits combined (HEAD~N..HEAD).
.PARAMETER StashIndex
    Export a specific stash index (e.g. 0 for stash@{0}).
.PARAMETER Context
    Unified diff context lines (default 5; 12 when -AI is set). Ignored when -FuncContext is set.
.PARAMETER FuncContext
    Include complete enclosing functions (-W / --function-context).
.PARAMETER AI
    Export structured Markdown AI context bundle (yyMMdd_HHmmss_<repo>_<tag>[_<mods>]_ai.md) with -U12 context and lockfiles/minified files excluded.
.PARAMETER NoLockfiles
    Exclude lockfiles and minified assets (*.min.js, *.min.css, *.map, package-lock.json, etc.).
.PARAMETER IncludeLockfiles
    Keep lockfiles/minified assets even when -AI is enabled.
.PARAMETER SubPath
    Limit diff to a specific repo-relative path.
.PARAMETER Dirty
    Batch-export all repositories with uncommitted changes.
.PARAMETER All
    Batch-export all repositories in RootDir.
.PARAMETER Menu
    Force opening the full stay-open multi-repo dashboard even inside a repository.
.PARAMETER Open
    Open exported file(s) automatically in VS Code, Notepad++, registered .diff app, or Notepad.
.PARAMETER Reveal
    Reveal output file in File Explorer (selected).
.PARAMETER Here
    Save exported file(s) into the current working directory instead of OutDir.
.PARAMETER NoClip
    Skip copying output to the Windows clipboard.
.PARAMETER ClipLimitKB
    Maximum clipboard payload size in KB (default 512).
.PARAMETER RootDir
    Directory scanned for Git repositories (default: CTX_ROOT_DIR or $env:USERPROFILE\Documents\GitHub).
.PARAMETER OutDir
    Default directory for exported files (default: CTX_ROOT_DIR\_diffs or $env:USERPROFILE\Documents\GitHub\_diffs).
.PARAMETER Help
    Display the full colorful cheat sheet and options reference.
.EXAMPLE
    xdf
.EXAMPLE
    xdf my-repo -AI -FuncContext
.EXAMPLE
    xdf 1,3 -Open
.EXAMPLE
    xdf -Dirty -NoClip
.EXAMPLE
    xdf -Range main...HEAD
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$Target,

    [ValidateSet('wip', 'staged', 'unstaged', 'head', 'commits', 'branch', 'stash')]
    [string]$Mode = 'wip',

    [string]$Range,
    [int]$Last = 0,
    [int]$StashIndex = -1,
    [int]$Context = 5,
    [switch]$FuncContext,
    [switch]$AI,
    [switch]$NoLockfiles,
    [switch]$IncludeLockfiles,
    [string]$SubPath,
    [switch]$Dirty,
    [switch]$All,
    [switch]$Menu,
    [switch]$Open,
    [switch]$Reveal,
    [switch]$Here,
    [switch]$NoClip,
    [int]$ClipLimitKB = 512,
    [string]$RootDir = $(if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }),
    [string]$OutDir = (Join-Path $(if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }) '_diffs'),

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
$script:EmptyTree = '4b825dc642cb6eb9a060e54bf8d69288fbee4904'
$script:NoiseRegex = '(^|/)(package-lock\.json|pnpm-lock\.yaml|yarn\.lock|bun\.lockb?|Cargo\.lock|poetry\.lock|Pipfile\.lock|composer\.lock)$|\.(min\.js|min\.css|map)$'
$script:SecretFileRegex = '(?i)^(?!.*\.(example|sample|template)$)(?:.*[/\\])?(\.env(\..+)?$|\.dev\.vars(\..+)?$|[^/\\]+\.env$|\.(npmrc|pypirc)$|id_(rsa|ed25519)[^/\\]*$|secrets?\.(json|ya?ml|toml)$|(credentials|service[-_]account.*)\.json$|[^/\\]*\.(pem|key|p12|pfx|jks|keystore|kdbx|ppk)$|[^/\\]*\.private\.ahk$)'
$script:ContextBound = $PSBoundParameters.ContainsKey('Context')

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

function Show-HelpCheatSheet {
    $S = $script:Sym
    $w = 74
    $horiz = [string]::new($S.H, $w)
    Write-Host ""
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  XDF  $($S.Mid)  Command Reference & Cheat Sheet"
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($w)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'USAGE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'xdf                   '), 'Inside repo: instant export + bar; outside: dashboard')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'xdf <target> [flags]  '), 'Direct export (non-interactive)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'xdf -Menu             '), 'Force stay-open multi-repo dashboard')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'TARGETS & MULTI-SELECT'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '1,3  |  1-4  |  dirty  |  all'), 'Pick indices, ranges, all dirty repos, or all repos')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '<name>  |  <path>  |  .      '), 'Match repo by name/substring, path, or current dir')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'GIT COMPARISON MODES'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Mode wip      '), 'Staged + unstaged + untracked (default; HEAD if clean, non-AI)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Mode staged   '), 'Only staged changes (--cached)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Mode unstaged '), 'Only unstaged + untracked changes')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Mode head     '), 'Latest commit (HEAD -m --first-parent)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Mode commits  '), 'Interactive last-15 commit / span picker')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Mode branch   '), 'Compare current branch vs main/master (base...HEAD)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Mode stash    '), 'Export a stash entry (including untracked files)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Range <spec>  '), 'Any git rev/range (e.g. main...HEAD, HEAD~3..HEAD)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Last <N>      '), 'Last N commits combined (HEAD~N..HEAD)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-StashIndex <N>'), 'Export stash@{N} directly')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'FORMAT, CONTEXT & NOISE FILTERS'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-AI               '), 'Export yyMMdd_HHmmss_<repo>_..._ai.md (-U12, no locks)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-FuncContext      '), 'Full enclosing functions (-W) instead of -U lines')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-Context <N>      '), 'Context lines around hunks (default: 5; AI: 12)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-NoLockfiles      '), 'Strip lockfiles & *.min.js/*.min.css/*.map')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-IncludeLockfiles '), 'Keep lockfiles when -AI is active')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-SubPath <path>   '), 'Restrict export to a repo subfolder/file')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'OUTPUT & CLIPBOARD'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-Open             '), 'Open file in VS Code / Notepad++ / .diff app / Notepad')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-Reveal           '), 'Reveal output file in File Explorer (selected)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-Here             '), 'Write to current dir instead of CTX_ROOT_DIR\_diffs')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-OutDir <path>    '), 'Custom output dir (def: CTX_ROOT_DIR\_diffs)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-NoClip           '), 'Skip copying to clipboard')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-ClipLimitKB <N>  '), 'Clipboard size cap in KB (default: 512)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'DASHBOARD HOTKEYS'))
    Write-Host ("    " + (C $script:Pal.Muted '[m] Mode  [a] AI .md  [v] View  [e] Explore  [c] Clear _diffs  [r] Refresh  [h/?] Help  [q] Quit'))
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'xdf my-repo -AI -FuncContext'), (C $script:Pal.Muted '# AI context with full functions'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'xdf 1,3 -Open               '), (C $script:Pal.Muted '# Export repos #1 & #3 + open'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'xdf -Dirty -NoClip          '), (C $script:Pal.Muted '# Batch-export all modified repos'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'xdf . -Last 3 -AI           '), (C $script:Pal.Muted '# Last 3 commits of current repo'))
    Write-Host ("    {0}  {1}" -f (C $script:Pal.Cyan 'xdf my-app -Range main..dev '), (C $script:Pal.Muted '# Branch diff for my-app'))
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
    param(
        [string]$RepoDir,
        [string[]]$GitArgs,
        [byte[]]$StdinBytes = $null,
        [hashtable]$ExtraEnv = $null
    )
    $allArgs = New-Object System.Collections.Generic.List[string]
    foreach ($a in @('-c', 'color.ui=never', '-c', 'core.quotepath=false', '-c', 'diff.mnemonicPrefix=false', '-c', 'diff.noprefix=false')) {
        $allArgs.Add($a)
    }
    if (-not [string]::IsNullOrWhiteSpace($RepoDir)) {
        $allArgs.Add('-C')
        $allArgs.Add($RepoDir)
    }
    foreach ($a in $GitArgs) { $allArgs.Add($a) }

    $psi = [System.Diagnostics.ProcessStartInfo]::new('git', (($allArgs | ForEach-Object { ConvertTo-Win32Arg $_ }) -join ' '))
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow  = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.StandardOutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $psi.StandardErrorEncoding  = [System.Text.UTF8Encoding]::new($false)
    if (-not [string]::IsNullOrWhiteSpace($RepoDir) -and (Test-Path -LiteralPath $RepoDir -PathType Container)) {
        $psi.WorkingDirectory = $RepoDir
    }
    if ($null -ne $StdinBytes) { $psi.RedirectStandardInput = $true }
    if ($null -ne $ExtraEnv) {
        foreach ($k in $ExtraEnv.Keys) {
            if ($null -eq $ExtraEnv[$k]) {
                if ($psi.EnvironmentVariables.ContainsKey($k)) { $psi.EnvironmentVariables.Remove($k) }
            } else {
                $psi.EnvironmentVariables[$k] = [string]$ExtraEnv[$k]
            }
        }
    }

    $proc = [System.Diagnostics.Process]::Start($psi)
    try {
        if ($null -ne $StdinBytes) {
            if ($StdinBytes.Length -gt 0) { $proc.StandardInput.BaseStream.Write($StdinBytes, 0, $StdinBytes.Length) }
            $proc.StandardInput.Close()
        }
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
    param([string]$PathArg)
    $cwd = (Get-Location).ProviderPath
    $probe = if ([string]::IsNullOrWhiteSpace($PathArg)) {
        $cwd
    } elseif ([System.IO.Path]::IsPathRooted($PathArg)) {
        $PathArg
    } else {
        Join-Path $cwd $PathArg
    }
    if (Test-Path -LiteralPath $probe -PathType Leaf) { $probe = [System.IO.Path]::GetDirectoryName([System.IO.Path]::GetFullPath($probe)) }
    if (-not (Test-Path -LiteralPath $probe -PathType Container)) { return $null }
    $probe = [System.IO.Path]::GetFullPath($probe)
    $res = Invoke-Git -RepoDir $probe -GitArgs @('rev-parse', '--show-toplevel')
    if ($res.Code -ne 0 -or [string]::IsNullOrWhiteSpace($res.Out)) { return $null }
    return [System.IO.Path]::GetFullPath(($res.Out.Trim() -replace '/', '\'))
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

    return [pscustomobject]@{
        Name      = $name
        Path      = $RepoPath
        HasHead   = $hasHead
        Branch    = $branch
        HeadShort = $headShort
        Ahead     = $ahead
        Behind    = $behind
        Staged    = $staged
        Unstaged  = $unstaged
        Untracked = $untracked
        IsDirty   = (($staged + $unstaged + $untracked) -gt 0)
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

function Sanitize-FileTag {
    param([string]$Text)
    $t = $Text -replace '/', '-' -replace '\\', '-' -replace '\.\.\.', '..'
    return ($t -replace '[<>:"|?*]', '_')
}

function New-XdfFileName {
    param(
        [datetime]$RunTime,
        [string]$RepoName,
        [string]$FileTag,
        [bool]$AsAI,
        [bool]$UseFuncCtx,
        [int]$CtxLines,
        [bool]$ContextExplicit,
        [bool]$ExcludeNoise,
        [string]$FilterSubPath,
        [string]$DestDir
    )
    $safeRepo = ($RepoName -replace '[<>:"/\\|?*\s]+', '-').Trim('-', '_')
    if ([string]::IsNullOrWhiteSpace($safeRepo)) { $safeRepo = 'repo' }
    $stamp = $RunTime.ToString('yyMMdd_HHmmss')
    $mods = New-Object System.Collections.Generic.List[string]
    if ($UseFuncCtx) {
        $mods.Add('W')
    } elseif ($ContextExplicit) {
        $mods.Add("U$CtxLines")
    }
    if ($AsAI -and -not $ExcludeNoise) {
        $mods.Add('locks')
    } elseif (-not $AsAI -and $ExcludeNoise) {
        $mods.Add('nolocks')
    }
    if (-not [string]::IsNullOrWhiteSpace($FilterSubPath)) {
        $spNorm = ($FilterSubPath -replace '\\', '/').TrimEnd('/')
        $spLeaf = if ($spNorm -match '/') { $spNorm.Substring($spNorm.LastIndexOf('/') + 1) } else { $spNorm }
        if (-not [string]::IsNullOrWhiteSpace($spLeaf) -and $spLeaf -notmatch '^\.+$') { $mods.Add($spLeaf) }
    }

    $combined = if ($mods.Count -gt 0) { "${FileTag}_" + ($mods -join '_') } else { $FileTag }
    $combined = $combined -replace '[<>:"/\\|?*\s]+', '-'
    $combined = $combined -replace '-{2,}', '-'
    $combined = $combined.Trim('-', '_', '.')
    if ($combined.Length -gt 36) { $combined = $combined.Substring(0, 36).Trim('-', '_', '.') }
    if ([string]::IsNullOrWhiteSpace($combined)) { $combined = 'diff' }

    $ext = if ($AsAI) { '_ai.md' } else { '.diff' }
    $base = "${stamp}_${safeRepo}_${combined}"
    $name = "${base}${ext}"
    if (-not [string]::IsNullOrWhiteSpace($DestDir)) {
        $n = 2
        while (Test-Path -LiteralPath (Join-Path $DestDir $name)) {
            $name = "${base}_${n}${ext}"
            $n++
        }
    }
    return $name
}

function Get-DefaultBaseBranch {
    param([string]$RepoPath)
    $sym = Invoke-Git -RepoDir $RepoPath -GitArgs @('symbolic-ref', '--short', 'refs/remotes/origin/HEAD')
    if ($sym.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($sym.Out)) { return $sym.Out.Trim() }
    foreach ($cand in @('main', 'master', 'origin/main', 'origin/master')) {
        $chk = Invoke-Git -RepoDir $RepoPath -GitArgs @('rev-parse', '--verify', $cand)
        if ($chk.Code -eq 0) { return $cand }
    }
    return $null
}

function Select-CommitRangeInteractive {
    param([object]$Repo)
    $logRes = Invoke-Git -RepoDir $Repo.Path -GitArgs @('log', '-n', '15', '--pretty=format:%h%x09%ad%x09%s', '--date=short')
    if ($logRes.Code -ne 0 -or [string]::IsNullOrWhiteSpace($logRes.Out)) {
        Write-Host (C $script:Pal.Amber "  No commits found in $($Repo.Name).")
        return $null
    }
    $lines = @($logRes.Out.TrimEnd("`r", "`n") -split "`r?`n")
    $commits = @()
    Write-Host ""
    Write-Host (C $script:Pal.Cyan "  Recent commits in $($Repo.Name):")
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $p = $lines[$i] -split "`t", 3
        $commits += [pscustomobject]@{ Index = ($i + 1); Sha = $p[0]; Subject = $p[2] }
        Write-Host ("  {0}  {1}  {2}  {3}" -f (C $script:Pal.Bold ('{0,2}' -f ($i + 1))), (C $script:Pal.Violet $p[0]), (C $script:Pal.Muted $p[1]), $p[2])
    }
    Write-Host (C $script:Pal.Muted '  Pick [1] commit, [1-4] span, or ref..ref (Enter = HEAD): ') -NoNewline
    $ans = (Read-Host).Trim()
    if ([string]::IsNullOrWhiteSpace($ans)) { return @{ Kind = 'single'; Ref = 'HEAD'; Label = 'HEAD' } }
    if ($ans -match '^(\d+)$') {
        $idx = [int]$Matches[1]
        if ($idx -ge 1 -and $idx -le $commits.Count) {
            return @{ Kind = 'single'; Ref = $commits[$idx - 1].Sha; Label = $commits[$idx - 1].Sha }
        }
        return $null
    }
    if ($ans -match '^(\d+)\s*-\s*(\d+)$') {
        $a = [int]$Matches[1]; $b = [int]$Matches[2]
        if ($a -lt 1 -or $b -lt 1 -or $a -gt $commits.Count -or $b -gt $commits.Count) { return $null }
        $newSha = $commits[[Math]::Min($a, $b) - 1].Sha
        $oldSha = $commits[[Math]::Max($a, $b) - 1].Sha
        $parentChk = Invoke-Git -RepoDir $Repo.Path -GitArgs @('rev-parse', '--verify', "$oldSha^")
        if ($parentChk.Code -eq 0) { return @{ Kind = 'range'; Ref = "$oldSha^..$newSha"; Label = "$oldSha..$newSha" } }
        return @{ Kind = 'range'; Ref = "$($script:EmptyTree)..$newSha"; Label = "root..$newSha" }
    }
    if ($ans -match '\.\.') { return @{ Kind = 'range'; Ref = $ans; Label = $ans } }
    return @{ Kind = 'single'; Ref = $ans; Label = $ans }
}

function Select-BranchRangeInteractive {
    param([object]$Repo)
    $brRes = Invoke-Git -RepoDir $Repo.Path -GitArgs @('branch', '-a', '--format=%(refname:short)')
    if ($brRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($brRes.Out)) {
        $branches = @($brRes.Out.Trim() -split "`r?`n" | Where-Object { $_ -and $_ -notmatch '/HEAD$' })
        Write-Host ""
        Write-Host (C $script:Pal.Cyan "  Branches in $($Repo.Name) (current: $($Repo.Branch)):")
        Write-Host ("  " + (C $script:Pal.Muted ($branches -join '  |  ')))
    }
    $defBase = Get-DefaultBaseBranch -RepoPath $Repo.Path
    $defSpec = if ($defBase) { "$defBase...HEAD" } else { 'HEAD~1..HEAD' }
    Write-Host (C $script:Pal.Muted "  Compare range (Enter = $defSpec, or base..target): ") -NoNewline
    $ans = (Read-Host).Trim()
    if ([string]::IsNullOrWhiteSpace($ans)) { $ans = $defSpec }
    if ($ans -notmatch '\.\.') { $ans = "$ans...HEAD" }
    return @{ Kind = 'range'; Ref = $ans; Label = $ans }
}

function Select-StashInteractive {
    param([object]$Repo)
    $stRes = Invoke-Git -RepoDir $Repo.Path -GitArgs @('stash', 'list')
    if ($stRes.Code -ne 0 -or [string]::IsNullOrWhiteSpace($stRes.Out)) {
        Write-Host (C $script:Pal.Amber "  No stashes found in $($Repo.Name).")
        return $null
    }
    Write-Host ""
    Write-Host (C $script:Pal.Cyan "  Stashes in $($Repo.Name):")
    foreach ($l in ($stRes.Out.TrimEnd("`r", "`n") -split "`r?`n")) { Write-Host ("  " + $l) }
    Write-Host (C $script:Pal.Muted '  Stash index (Enter = 0): ') -NoNewline
    $ans = (Read-Host).Trim()
    if ([string]::IsNullOrWhiteSpace($ans)) { return 0 }
    if ($ans -match '^\d+$') { return [int]$ans }
    return $null
}

function Format-Bytes {
    param([long]$Bytes)
    if ($Bytes -lt 1024) { return "$Bytes B" }
    if ($Bytes -lt 1048576) { return ('{0:N1} KB' -f ($Bytes / 1024)) }
    return ('{0:N2} MB' -f ($Bytes / 1048576))
}

function Copy-TextToClipboard {
    param([string]$Text, [int]$LimitKB)
    if ([string]::IsNullOrEmpty($Text)) { return 'Skipped (empty)' }
    $bytes = [System.Text.Encoding]::UTF8.GetByteCount($Text)
    if ($bytes -gt ($LimitKB * 1024)) { return "Skipped (> $LimitKB KB)" }
    try {
        Set-Clipboard -Value $Text
        return "Copied UTF-8 ($(Format-Bytes $bytes))"
    } catch {
        return "Clipboard failed: $($_.Exception.Message)"
    }
}

function Export-SingleRepo {
    param(
        [object]$Repo,
        [string]$ActiveMode,
        [string]$RevRange,
        [int]$LastCount,
        [int]$StashIdx,
        [int]$CtxLines,
        [bool]$UseFuncCtx,
        [bool]$AsAI,
        [bool]$ExcludeNoise,
        [string]$FilterSubPath,
        [string]$DestDir,
        [bool]$UseHere = $false,
        [switch]$InteractivePickers
    )
    [void][System.IO.Directory]::CreateDirectory($DestDir)
    $runTime = Get-Date

    $diffOpts = New-Object System.Collections.Generic.List[string]
    $diffOpts.Add('--no-ext-diff')
    if ($UseFuncCtx) { $diffOpts.Add('-W') } else { $diffOpts.Add("-U$CtxLines") }

    $effectiveMode = $ActiveMode
    $scopeDesc = ''
    $fileTag   = ''
    $gitDiffVerb = 'diff'
    $gitArgsBase = New-Object System.Collections.Generic.List[string]
    $tempIndex   = $null
    $tempDiffOut = $null
    $extraEnv    = $null

    try {
        if (-not [string]::IsNullOrWhiteSpace($RevRange)) {
            if ($RevRange -match '\.\.') {
                $gitArgsBase.Add($RevRange)
                $scopeDesc = "Range ($RevRange)"
            } else {
                $chk = Invoke-Git -RepoDir $Repo.Path -GitArgs @('rev-parse', '--verify', $RevRange)
                if ($chk.Code -ne 0) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = "Invalid ref/range: $RevRange" } }
                $gitDiffVerb = 'show'
                $gitArgsBase.Add($RevRange); $gitArgsBase.Add('-m'); $gitArgsBase.Add('--first-parent')
                $scopeDesc = "Commit ($RevRange)"
            }
            $fileTag = Sanitize-FileTag $RevRange
        }
        elseif ($LastCount -gt 0) {
            if (-not $Repo.HasHead) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = 'Repo has no commits yet.' } }
            $chk = Invoke-Git -RepoDir $Repo.Path -GitArgs @('rev-parse', '--verify', "HEAD~$LastCount")
            $spec = if ($chk.Code -eq 0) { "HEAD~$LastCount..HEAD" } else { "$($script:EmptyTree)..HEAD" }
            $gitArgsBase.Add($spec)
            $scopeDesc = "Last $LastCount commit(s) ($spec)"
            $fileTag = "last${LastCount}_$($Repo.HeadShort)"
        }
        elseif ($StashIdx -ge 0 -or $effectiveMode -eq 'stash') {
            $idx = $StashIdx
            if ($idx -lt 0) {
                if ($InteractivePickers) {
                    $idx = Select-StashInteractive -Repo $Repo
                    if ($null -eq $idx) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = 'Stash cancelled.' } }
                } else { $idx = 0 }
            }
            $stashRef = "stash@{$idx}"
            $chk = Invoke-Git -RepoDir $Repo.Path -GitArgs @('rev-parse', '--verify', $stashRef)
            if ($chk.Code -ne 0) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = "Stash not found: $stashRef" } }
            $gitDiffVerb = 'stash'
            $gitArgsBase.Add('show'); $gitArgsBase.Add('-p'); $gitArgsBase.Add('-u'); $gitArgsBase.Add($stashRef)
            $scopeDesc = "Stash ($stashRef)"
            $fileTag = "stash$idx"
        }
        elseif ($effectiveMode -eq 'commits') {
            if (-not $Repo.HasHead) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = 'Repo has no commits yet.' } }
            if ($InteractivePickers) {
                $picked = Select-CommitRangeInteractive -Repo $Repo
                if ($null -eq $picked) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = 'Commit selection cancelled.' } }
                if ($picked.Kind -eq 'single') {
                    $gitDiffVerb = 'show'
                    $gitArgsBase.Add($picked.Ref); $gitArgsBase.Add('-m'); $gitArgsBase.Add('--first-parent')
                } else {
                    $gitArgsBase.Add($picked.Ref)
                }
                $scopeDesc = "Commit(s) ($($picked.Label))"
                $fileTag = Sanitize-FileTag $picked.Label
            } else {
                $gitDiffVerb = 'show'
                $gitArgsBase.Add('HEAD'); $gitArgsBase.Add('-m'); $gitArgsBase.Add('--first-parent')
                $scopeDesc = "Latest Commit (HEAD $($Repo.HeadShort))"
                $fileTag = "HEAD_$($Repo.HeadShort)"
            }
        }
        elseif ($effectiveMode -eq 'branch') {
            if (-not $Repo.HasHead) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = 'Repo has no commits yet.' } }
            if ($InteractivePickers) {
                $picked = Select-BranchRangeInteractive -Repo $Repo
                $gitArgsBase.Add($picked.Ref)
                $scopeDesc = "Branch Compare ($($picked.Label))"
                $fileTag = Sanitize-FileTag $picked.Label
            } else {
                $base = Get-DefaultBaseBranch -RepoPath $Repo.Path
                if (-not $base) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = 'Could not detect base branch.' } }
                $spec = "$base...HEAD"
                $gitArgsBase.Add($spec)
                $scopeDesc = "Branch ($spec)"
                $fileTag = Sanitize-FileTag $spec
            }
        }
        elseif ($effectiveMode -eq 'head') {
            if (-not $Repo.HasHead) { return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = 'Repo has no commits yet.' } }
            $gitDiffVerb = 'show'
            $gitArgsBase.Add('HEAD'); $gitArgsBase.Add('-m'); $gitArgsBase.Add('--first-parent')
            $scopeDesc = "Latest Commit (HEAD $($Repo.HeadShort))"
            $fileTag = "HEAD_$($Repo.HeadShort)"
        }
        elseif ($effectiveMode -eq 'staged') {
            $gitArgsBase.Add('--cached')
            if (-not $Repo.HasHead) { $gitArgsBase.Add($script:EmptyTree) }
            $scopeDesc = 'Staged Changes'
            $fileTag = 'staged'
        }
        else {
            $idxPathRes = Invoke-Git -RepoDir $Repo.Path -GitArgs @('rev-parse', '--git-path', 'index')
            $realIdxRel = $idxPathRes.Out.Trim() -replace '/', '\'
            $realIdx = if ([System.IO.Path]::IsPathRooted($realIdxRel)) { $realIdxRel } else { Join-Path $Repo.Path $realIdxRel }
            $tempIndex = Join-Path $env:TEMP ("xdf_idx_" + $PID + "_" + [guid]::NewGuid().ToString('N'))
            if (Test-Path -LiteralPath $realIdx -PathType Leaf) { [System.IO.File]::Copy($realIdx, $tempIndex, $true) }
            $extraEnv = @{ GIT_INDEX_FILE = $tempIndex }

            $untrackedRes = Invoke-Git -RepoDir $Repo.Path -GitArgs @('ls-files', '--others', '--exclude-standard', '-z')
            $validUntracked = New-Object System.Collections.Generic.List[string]
            if ($untrackedRes.Code -eq 0 -and -not [string]::IsNullOrEmpty($untrackedRes.Out)) {
                $scriptFull = [System.IO.Path]::GetFullPath($PSCommandPath)
                $destProbe  = if ([System.IO.Path]::IsPathRooted($DestDir)) { $DestDir } else { Join-Path (Get-Location).ProviderPath $DestDir }
                $destFull   = [System.IO.Path]::GetFullPath($destProbe).TrimEnd('\', '/')
                $safeRepoName = ($Repo.Name -replace '[<>:"/\\|?*\s]+', '-').Trim('-', '_')
                $repoNamePattern = if ($safeRepoName -and $safeRepoName -ine $Repo.Name) {
                    "(?:$([regex]::Escape($Repo.Name))|$([regex]::Escape($safeRepoName)))"
                } else {
                    [regex]::Escape($Repo.Name)
                }
                $selfSkipRegex = "(?i)^(\d{6}_\d{6}_)?${repoNamePattern}((_.+)?(_ai\.md|_ctx\.md)|_.+\.diff)$"
                foreach ($rel in $untrackedRes.Out.Split([char]0)) {
                    if ([string]::IsNullOrEmpty($rel) -or $rel.EndsWith('/')) { continue }
                    $full = [System.IO.Path]::GetFullPath((Join-Path $Repo.Path ($rel -replace '/', '\')))
                    if ($full -ieq $scriptFull) { continue }
                    $fileDir  = [System.IO.Path]::GetDirectoryName($full).TrimEnd('\', '/')
                    $fileName = [System.IO.Path]::GetFileName($full)
                    if ($fileDir -ieq $destFull -and $fileName -match $selfSkipRegex) {
                        continue
                    }
                    if (Test-Path -LiteralPath $full -PathType Container) { continue }
                    $validUntracked.Add($rel)
                }
            }
            if ($validUntracked.Count -gt 0) {
                $nulBytes = [System.Text.Encoding]::UTF8.GetBytes(($validUntracked -join [char]0) + [char]0)
                $null = Invoke-Git -RepoDir $Repo.Path -GitArgs @('add', '-N', '--pathspec-from-file=-', '--pathspec-file-nul') -StdinBytes $nulBytes -ExtraEnv $extraEnv
            }

            if ($effectiveMode -eq 'unstaged') {
                $scopeDesc = 'Unstaged Changes'
                if ($validUntracked.Count -gt 0) { $scopeDesc += " + $($validUntracked.Count) Untracked" }
                $fileTag = 'unstaged'
            } else {
                $gitArgsBase.Add($(if ($Repo.HasHead) { 'HEAD' } else { $script:EmptyTree }))
                $scopeDesc = 'Uncommitted Changes'
                if ($validUntracked.Count -gt 0) { $scopeDesc += " + $($validUntracked.Count) Untracked" }
                $fileTag = 'wip'
            }

            $probeArgs = @($gitDiffVerb) + @($gitArgsBase) + @('--name-only', '-z')
            if (-not [string]::IsNullOrWhiteSpace($FilterSubPath)) { $probeArgs += @('--', $FilterSubPath) }
            $probeRes = Invoke-Git -RepoDir $Repo.Path -GitArgs $probeArgs -ExtraEnv $extraEnv
            if ([string]::IsNullOrEmpty($probeRes.Out)) {
                if ($effectiveMode -eq 'wip' -and -not $AsAI -and $Repo.HasHead -and [string]::IsNullOrWhiteSpace($FilterSubPath)) {
                    $extraEnv = $null
                    $gitDiffVerb = 'show'
                    $gitArgsBase.Clear()
                    $gitArgsBase.Add('HEAD'); $gitArgsBase.Add('-m'); $gitArgsBase.Add('--first-parent')
                    $scopeDesc = "Latest Commit (HEAD $($Repo.HeadShort))"
                    $fileTag = "HEAD_$($Repo.HeadShort)"
                } else {
                    return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = "No changes found ($scopeDesc)." }
                }
            }
        }

        $pathSpecs = New-Object System.Collections.Generic.List[string]
        $excludedFiles = New-Object System.Collections.Generic.List[string]
        if (-not [string]::IsNullOrWhiteSpace($FilterSubPath)) { $pathSpecs.Add($FilterSubPath) }

        if ($ExcludeNoise -and $gitDiffVerb -ne 'stash') {
            $nameArgs = @($gitDiffVerb) + @($gitArgsBase) + @('--name-only', '-z')
            if ($gitDiffVerb -eq 'show') { $nameArgs += '--pretty=format:' }
            if ($pathSpecs.Count -gt 0) { $nameArgs += @('--') + @($pathSpecs) }
            $nameRes = Invoke-Git -RepoDir $Repo.Path -GitArgs $nameArgs -ExtraEnv $extraEnv
            if ($nameRes.Code -eq 0 -and -not [string]::IsNullOrEmpty($nameRes.Out)) {
                $totalChanged = 0
                foreach ($f in $nameRes.Out.Split([char]0)) {
                    $clean = $f.TrimStart("`r", "`n")
                    if ([string]::IsNullOrEmpty($clean)) { continue }
                    $totalChanged++
                    if ($clean -match $script:NoiseRegex) { $excludedFiles.Add($clean) }
                }
                if ($excludedFiles.Count -gt 0) {
                    if ($excludedFiles.Count -eq $totalChanged) {
                        return [pscustomobject]@{
                            Ok = $false; Repo = $Repo
                            Message = "Only lock/minified files changed ($($excludedFiles -join ', ')). Re-run with -IncludeLockfiles to include."
                        }
                    }
                    if ($pathSpecs.Count -eq 0) { $pathSpecs.Add('.') }
                    foreach ($ef in $excludedFiles) { $pathSpecs.Add(":(exclude,literal)$ef") }
                }
            }
        }

        $outName = New-XdfFileName -RunTime $runTime -RepoName $Repo.Name -FileTag $fileTag `
            -AsAI $AsAI -UseFuncCtx $UseFuncCtx -CtxLines $CtxLines -ContextExplicit $script:ContextBound `
            -ExcludeNoise $ExcludeNoise -FilterSubPath $FilterSubPath -DestDir $DestDir
        $outPath = Join-Path $DestDir $outName
        $tempDiffOut = Join-Path $env:TEMP ("xdf_out_" + $PID + "_" + [guid]::NewGuid().ToString('N'))

        $runArgs = New-Object System.Collections.Generic.List[string]
        $runArgs.Add($gitDiffVerb)
        foreach ($a in $gitArgsBase) { $runArgs.Add($a) }
        foreach ($o in $diffOpts)    { $runArgs.Add($o) }
        $runArgs.Add("--output=$tempDiffOut")
        if ($pathSpecs.Count -gt 0 -and $gitDiffVerb -ne 'stash') {
            $runArgs.Add('--')
            foreach ($p in $pathSpecs) { $runArgs.Add($p) }
        }

        $diffRes = Invoke-Git -RepoDir $Repo.Path -GitArgs $runArgs.ToArray() -ExtraEnv $extraEnv
        if ($diffRes.Code -ne 0 -or -not (Test-Path -LiteralPath $tempDiffOut)) {
            $errMsg = if ($diffRes.Err) { $diffRes.Err.Trim() } else { "git $gitDiffVerb exited $($diffRes.Code)" }
            return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = $errMsg }
        }

        $rawDiff = [System.IO.File]::ReadAllText($tempDiffOut, [System.Text.UTF8Encoding]::new($false))
        if ([string]::IsNullOrWhiteSpace($rawDiff)) {
            return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = "Empty diff ($scopeDesc)." }
        }

        $secretHits = @([regex]::Matches($rawDiff, '(?m)^diff --git a/.+? b/(.+?)\r?$') |
            ForEach-Object { $_.Groups[1].Value.Trim('"') } |
            Where-Object { $_ -match $script:SecretFileRegex } |
            Select-Object -Unique)
        if ($secretHits.Count -gt 0) {
            return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = "BLOCKED: potential secret file in diff ($($secretHits -join ', '))" }
        }

        $statArgs = New-Object System.Collections.Generic.List[string]
        $statArgs.Add($gitDiffVerb)
        if ($gitDiffVerb -eq 'stash') {
            foreach ($a in $gitArgsBase) { if ($a -ne '-p') { $statArgs.Add($a) } }
            $statArgs.Add('--stat=90,65')
        } else {
            foreach ($a in $gitArgsBase) { $statArgs.Add($a) }
            $statArgs.Add('--stat=90,65')
            if ($gitDiffVerb -eq 'show') { $statArgs.Add('--pretty=format:') }
            if ($pathSpecs.Count -gt 0) {
                $statArgs.Add('--')
                foreach ($p in $pathSpecs) { $statArgs.Add($p) }
            }
        }
        $statRes = Invoke-Git -RepoDir $Repo.Path -GitArgs $statArgs.ToArray() -ExtraEnv $extraEnv
        $statText = if ($statRes.Out) { $statRes.Out.Trim("`r", "`n") } else { '' }

        $finalContent = $rawDiff
        if ($AsAI) {
            $stShortRes = Invoke-Git -RepoDir $Repo.Path -GitArgs @('status', '-sb')
            $stShort = if ($stShortRes.Out) { $stShortRes.Out.Trim() } else { '' }
            $headLine = ''
            if ($Repo.HasHead) {
                $hl = Invoke-Git -RepoDir $Repo.Path -GitArgs @('log', '-1', '--pretty=format:%h - %s')
                if ($hl.Code -eq 0) { $headLine = $hl.Out.Trim() }
            }
            $cmdParts = New-Object System.Collections.Generic.List[string]
            $cmdParts.Add($(if ($Repo.Name -match '\s') { '"' + $Repo.Name + '"' } else { $Repo.Name }))
            if (-not [string]::IsNullOrWhiteSpace($RevRange)) {
                $cmdParts.Add("-Range $RevRange")
            } elseif ($LastCount -gt 0) {
                $cmdParts.Add("-Last $LastCount")
            } elseif ($StashIdx -ge 0) {
                $cmdParts.Add("-StashIndex $StashIdx")
            } elseif ($effectiveMode -ne 'wip') {
                $cmdParts.Add("-Mode $effectiveMode")
            }
            if ($UseFuncCtx) {
                $cmdParts.Add('-FuncContext')
            } elseif ($script:ContextBound) {
                $cmdParts.Add("-Context $CtxLines")
            }
            if (-not [string]::IsNullOrWhiteSpace($FilterSubPath)) {
                $spDisp = if ($FilterSubPath -match '\s') { '"' + $FilterSubPath + '"' } else { $FilterSubPath }
                $cmdParts.Add("-SubPath $spDisp")
            }
            $cmdParts.Add('-AI')
            if (-not $ExcludeNoise) { $cmdParts.Add('-IncludeLockfiles') }
            if ($UseHere) { $cmdParts.Add('-Here') }
            $reconCmd = 'xdf ' + ($cmdParts -join ' ')
            $genStamp = $runTime.ToString('dd-MM-yyyy HH:mm:ss')

            $sb = New-Object System.Text.StringBuilder
            [void]$sb.AppendLine("# Diff Context: $($Repo.Name)")
            [void]$sb.AppendLine('')
            [void]$sb.AppendLine("- **Branch:** ``$($Repo.Branch)``")
            if ($headLine) { [void]$sb.AppendLine("- **HEAD:** ``$headLine``") }
            [void]$sb.AppendLine("- **Scope:** $scopeDesc")
            [void]$sb.AppendLine("- **Generated:** $genStamp")
            [void]$sb.AppendLine("- **Command:** ``$reconCmd``")
            if ($excludedFiles.Count -gt 0) {
                [void]$sb.AppendLine("- **Excluded noise:** $($excludedFiles -join ', ')")
            }
            if ($stShort) {
                [void]$sb.AppendLine('')
                [void]$sb.AppendLine('## Status')
                [void]$sb.AppendLine('```text')
                [void]$sb.AppendLine($stShort)
                [void]$sb.AppendLine('```')
            }
            if ($statText) {
                [void]$sb.AppendLine('')
                [void]$sb.AppendLine('## Stat')
                [void]$sb.AppendLine('```text')
                [void]$sb.AppendLine($statText)
                [void]$sb.AppendLine('```')
            }
            $patchBody  = $rawDiff.TrimEnd("`r", "`n")
            $patchFence = Get-SafeFence -Content $patchBody
            [void]$sb.AppendLine('')
            [void]$sb.AppendLine('## Patch')
            [void]$sb.AppendLine("${patchFence}diff")
            [void]$sb.AppendLine($patchBody)
            [void]$sb.AppendLine($patchFence)
            $finalContent = $sb.ToString()
        }

        [System.IO.File]::WriteAllText($outPath, $finalContent, [System.Text.UTF8Encoding]::new($false))
        $savedAt = Get-Date -Format 'HH:mm:ss'
        $bytes  = [System.Text.Encoding]::UTF8.GetByteCount($finalContent)
        $tokens = [math]::Ceiling($bytes / 4)

        return [pscustomobject]@{
            Ok = $true; Repo = $Repo; OutPath = $outPath; Scope = $scopeDesc; SavedAt = $savedAt
            Stat = $statText; Excluded = @($excludedFiles.ToArray()); Bytes = $bytes; Tokens = $tokens; Content = $finalContent
        }
    }
    catch {
        return [pscustomobject]@{ Ok = $false; Repo = $Repo; Message = $_.Exception.Message }
    }
    finally {
        if ($tempIndex -and (Test-Path -LiteralPath $tempIndex))     { Remove-Item -LiteralPath $tempIndex -Force -ErrorAction SilentlyContinue }
        if ($tempDiffOut -and (Test-Path -LiteralPath $tempDiffOut)) { Remove-Item -LiteralPath $tempDiffOut -Force -ErrorAction SilentlyContinue }
    }
}

function Show-StatLines {
    param([string]$StatText)
    if ([string]::IsNullOrWhiteSpace($StatText)) { return }
    foreach ($line in ($StatText -split "`r?`n")) {
        if ($line -match '^(.*\|)(\s*\d+\s*)(\+*)(-*)$') {
            Write-Host ("    " + (C $script:Pal.Muted $Matches[1]) + $Matches[2] + (C $script:Pal.Green $Matches[3]) + (C $script:Pal.Red $Matches[4]))
        } elseif ($line -match 'files? changed') {
            Write-Host ("    " + (C $script:Pal.Bold $line.Trim()))
        } else {
            Write-Host ("    " + (C $script:Pal.Muted $line))
        }
    }
}

function Show-ExportResult {
    param([object]$Result, [string]$ClipMsg)
    if (-not $Result.Ok) {
        Write-Host ("  {0} {1}: {2}" -f (C $script:Pal.Red $script:Sym.Cross), (C $script:Pal.Bold $Result.Repo.Name), (C $script:Pal.Amber $Result.Message))
        return
    }
    $tokStr = if ($Result.Tokens -ge 1000) { "{0:N1}k" -f ($Result.Tokens / 1000) } else { "$($Result.Tokens)" }
    Write-Host ""
    Write-Host ("  {0} {1}  {2}  {3}" -f (C $script:Pal.Green $script:Sym.Check), (C $script:Pal.Bold $Result.Repo.Name), (C $script:Pal.Muted $script:Sym.Arrow), (C $script:Pal.Cyan $Result.OutPath))
    Write-Host ("    Scope: {0}   Size: {1}   Est: ~{2} tokens   Saved: {3}" -f $Result.Scope, (Format-Bytes $Result.Bytes), $tokStr, $Result.SavedAt)
    if ($Result.Excluded.Count -gt 0) {
        Write-Host ("    " + (C $script:Pal.Muted ("Excluded noise: " + ($Result.Excluded -join ', '))))
    }
    if ($ClipMsg) {
        $clipColor = if ($ClipMsg -like 'Copied*') { $script:Pal.Green } else { $script:Pal.Amber }
        Write-Host ("    Clipboard: " + (C $clipColor $ClipMsg))
    }
    Show-StatLines -StatText $Result.Stat
}

function Open-DiffFiles {
    param([string[]]$Paths)
    $codeCmd    = Get-Command 'code' -ErrorAction SilentlyContinue
    $nppCmd     = Get-Command 'notepad++' -ErrorAction SilentlyContinue
    $nppDefault = 'C:\Program Files\Notepad++\notepad++.exe'
    foreach ($p in $Paths) {
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { continue }
        $q = '"' + $p + '"'
        if ($codeCmd) {
            Start-Process -FilePath $codeCmd.Source -ArgumentList $q -WindowStyle Hidden
        } elseif ($nppCmd) {
            Start-Process -FilePath $nppCmd.Source -ArgumentList $q
        } elseif (Test-Path -LiteralPath $nppDefault -PathType Leaf) {
            Start-Process -FilePath $nppDefault -ArgumentList $q
        } else {
            $hasAssoc = $false
            foreach ($rk in @(
                'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.diff\UserChoiceLatest',
                'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.diff\UserChoice',
                'HKCU:\Software\Classes\.diff',
                'HKLM:\Software\Classes\.diff'
            )) {
                if (Test-Path $rk) { $hasAssoc = $true; break }
            }
            if ($hasAssoc -and $p.EndsWith('.diff')) { Start-Process -FilePath $p }
            else { Start-Process -FilePath 'notepad.exe' -ArgumentList $q }
        }
    }
}

function Reveal-DiffFiles {
    param([string[]]$Paths)
    $valid = @($Paths | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_ -PathType Leaf) })
    if ($valid.Count -eq 0) { return }
    $target = $valid[$valid.Count - 1]
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"' + $target + '"')
}

function Resolve-Selection {
    param([string]$InputText, [object[]]$Repos)
    $selected = New-Object System.Collections.Generic.List[object]
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $tokens = @($InputText -split '[,\s]+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    foreach ($tok in $tokens) {
        if ($tok -ieq 'all') {
            foreach ($r in $Repos) { if ($seen.Add($r.Path)) { $selected.Add($r) } }
        } elseif ($tok -ieq 'dirty' -or $tok -ieq 'mod' -or $tok -eq 'd') {
            foreach ($r in $Repos) { if ($r.IsDirty -and $seen.Add($r.Path)) { $selected.Add($r) } }
        } elseif ($tok -match '^(\d+)-(\d+)$') {
            $lo = [Math]::Min([int]$Matches[1], [int]$Matches[2])
            $hi = [Math]::Max([int]$Matches[1], [int]$Matches[2])
            for ($i = $lo; $i -le $hi; $i++) {
                if ($i -ge 1 -and $i -le $Repos.Count) {
                    $r = $Repos[$i - 1]
                    if ($seen.Add($r.Path)) { $selected.Add($r) }
                }
            }
        } elseif ($tok -match '^\d+$') {
            $i = [int]$tok
            if ($i -ge 1 -and $i -le $Repos.Count) {
                $r = $Repos[$i - 1]
                if ($seen.Add($r.Path)) { $selected.Add($r) }
            } else {
                Write-Host (C $script:Pal.Red "  Invalid repo #: $tok")
            }
        } else {
            $exact = @($Repos | Where-Object { $_.Name -ieq $tok })
            $hits  = @(if ($exact.Count -gt 0) { $exact } else { $Repos | Where-Object { $_.Name -like "*$tok*" } })
            if ($hits.Count -eq 1) {
                if ($seen.Add($hits[0].Path)) { $selected.Add($hits[0]) }
            } elseif ($hits.Count -gt 1) {
                Write-Host (C $script:Pal.Amber ("  Ambiguous '$tok': " + (($hits | ForEach-Object { $_.Name }) -join ', ')))
            } else {
                Write-Host (C $script:Pal.Red "  Unknown selection: $tok")
            }
        }
    }
    return @($selected.ToArray())
}

function Render-Dashboard {
    param([object[]]$Repos, [hashtable]$State, [string]$StatusBanner)
    $S = $script:Sym
    $w = 76
    $horiz     = [string]::new($S.H, $w)
    $fmtLabel  = if ($State.AI) { 'AI .md' } else { '.diff' }
    $modeText  = if ($State.Range) { $State.Range } elseif ($State.Last -gt 0) { "Last $($State.Last)" } elseif ($State.Mode -eq 'head') { 'HEAD' } else { (Get-Culture).TextInfo.ToTitleCase($State.Mode) }
    if ($State.Mode -eq 'wip' -and -not $State.Range -and $State.Last -eq 0) { $modeText = 'WIP' }

    Write-Host ""
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $rightTag = "Mode: $modeText ($fmtLabel)  "
    $leftTag  = "  XDF   $($State.RootDir)"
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
    Write-Host ("   {0}  {1}  {2}  {3}" -f (C $script:Pal.Muted '# '), (C $script:Pal.Muted ('Repository'.PadRight(26))), (C $script:Pal.Muted ('Branch'.PadRight(15))), (C $script:Pal.Muted 'Changes'))
    Write-Host ("   " + (C $script:Pal.Dim ([string]::new($S.H, 76))))

    for ($i = 0; $i -lt $Repos.Count; $i++) {
        $r = $Repos[$i]
        $num = ('{0,2}' -f ($i + 1))
        $nameCol = if ($r.Name.Length -gt 26) { $r.Name.Substring(0, 23) + '...' } else { $r.Name.PadRight(26) }
        $div = ''
        if ($r.Ahead -gt 0)  { $div += " $($S.Up)$($r.Ahead)" }
        if ($r.Behind -gt 0) { $div += " $($S.Down)$($r.Behind)" }
        $brPlain = $r.Branch + $div
        if ($brPlain.Length -gt 15) { $brPlain = $brPlain.Substring(0, 12) + '...' }
        $brCol = $brPlain.PadRight(15)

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
        Write-Host ("   {0}  {1}  {2}  {3}" -f (C $script:Pal.Cyan $num), $nameStyled, (C $script:Pal.Violet $brCol), $stText)
    }

    Write-Host ""
    Write-Host (C $script:Pal.Muted '  Pick: 1 | 1,3 | 1-4 | dirty | all | <name>')
    Write-Host (C $script:Pal.Muted '  Keys: [m] Mode  [a] AI .md  [v] View  [e] Explore  [c] Clear _diffs  [r] Refresh  [h/?] Help  [q] Quit')
}

function Invoke-BatchExport {
    param([object[]]$Targets, [hashtable]$State, [switch]$InteractivePickers)
    $results = New-Object System.Collections.Generic.List[object]
    foreach ($repo in $Targets) {
        $results.Add((Export-SingleRepo -Repo $repo -ActiveMode $State.Mode -RevRange $State.Range `
            -LastCount $State.Last -StashIdx $State.StashIndex -CtxLines $State.Context `
            -UseFuncCtx $State.FuncCtx -AsAI $State.AI -ExcludeNoise $State.ExcludeNoise `
            -FilterSubPath $State.SubPath -DestDir $State.OutDir -UseHere ([bool]$State.UseHere) -InteractivePickers:$InteractivePickers))
    }

    $okList = @($results | Where-Object { $_.Ok })
    $clipMsg = ''
    if (-not $State.NoClip -and $okList.Count -gt 0) {
        if ($okList.Count -eq 1) {
            $clipMsg = Copy-TextToClipboard -Text $okList[0].Content -LimitKB $State.ClipLimitKB
        } else {
            $combined = ($okList | ForEach-Object {
                "==================== REPO: $($_.Repo.Name) ($($_.Scope)) ====================`r`n$($_.Content)"
            }) -join "`r`n`r`n"
            $clipMsg = Copy-TextToClipboard -Text $combined -LimitKB $State.ClipLimitKB
        }
    }

    for ($i = 0; $i -lt $results.Count; $i++) {
        Show-ExportResult -Result $results[$i] -ClipMsg $(if ($results.Count -eq 1) { $clipMsg } else { '' })
    }
    if ($okList.Count -gt 1 -and $clipMsg) {
        $cc = if ($clipMsg -like 'Copied*') { $script:Pal.Green } else { $script:Pal.Amber }
        Write-Host ("`n  Combined Clipboard ({0} repos): {1}" -f $okList.Count, (C $cc $clipMsg))
    }

    $paths = @($okList | ForEach-Object { $_.OutPath })
    if ($State.AutoOpen -and $paths.Count -gt 0) { Open-DiffFiles -Paths $paths }
    if ($State.AutoReveal -and $paths.Count -gt 0) { Reveal-DiffFiles -Paths $paths }
    return @($paths)
}

function Main {
    $helpTokens = @('--help', '-help', '/?', '-?', '/h', '-h')
    if ($Help -or ($null -ne $Target -and @($Target | Where-Object { $helpTokens -contains $_.ToLowerInvariant() }).Count -gt 0)) {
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
    $excludeNoise = $NoLockfiles.IsPresent -or ($AI.IsPresent -and -not $IncludeLockfiles.IsPresent)
    $useFuncCtx   = $FuncContext.IsPresent
    $effectiveCtx = if ($AI.IsPresent -and -not $script:ContextBound) { 12 } else { $Context }
    $state = @{
        RootDir = $RootDir; OutDir = $destDir
        Mode = if ($Range) { 'wip' } elseif ($StashIndex -ge 0) { 'stash' } else { $Mode }
        Range = $Range; Last = $Last; StashIndex = $StashIndex; Context = $effectiveCtx
        FuncCtx = $useFuncCtx; AI = $AI.IsPresent; ExcludeNoise = $excludeNoise
        SubPath = $SubPath; UseHere = $Here.IsPresent; AutoOpen = $Open.IsPresent; AutoReveal = $Reveal.IsPresent; NoClip = $NoClip.IsPresent; ClipLimitKB = $ClipLimitKB
    }

    $lastExported   = @()
    $cwdRepoRoot    = Resolve-RepoRoot
    $hasTargetArgs  = ($null -ne $Target -and $Target.Count -gt 0)
    $hasActionFlags = ($Dirty -or $All -or $Range -or $Last -gt 0 -or $StashIndex -ge 0 -or $Mode -ne 'wip')

    if (-not $Menu -and ($hasTargetArgs -or $Dirty -or $All)) {
        $batchRepos = New-Object System.Collections.Generic.List[object]
        $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

        if ($Dirty -or $All) {
            $allRepos = @(Get-GitHubRepos -Root $state.RootDir)
            foreach ($r in @(Resolve-Selection -InputText $(if ($All) { 'all' } else { 'dirty' }) -Repos $allRepos)) {
                if ($seen.Add($r.Path)) { $batchRepos.Add($r) }
            }
        }
        if ($hasTargetArgs) {
            $directRoot = if ($Target.Count -eq 1) { Resolve-RepoRoot -PathArg $Target[0] } else { $null }
            if ($directRoot) {
                $r = Get-RepoSummary -RepoPath $directRoot
                if ($seen.Add($r.Path)) { $batchRepos.Add($r) }
            } else {
                $allRepos = @(Get-GitHubRepos -Root $state.RootDir)
                foreach ($r in @(Resolve-Selection -InputText (($Target -join ' ').Trim()) -Repos $allRepos)) {
                    if ($seen.Add($r.Path)) { $batchRepos.Add($r) }
                }
            }
        }
        if ($batchRepos.Count -eq 0) {
            Write-Host (C $script:Pal.Red '  No matching repositories found.')
            $script:ExitCode = 1
            return
        }
        $directInteractive = ($batchRepos.Count -eq 1 -and ($state.Mode -in @('commits', 'branch', 'stash')) -and [string]::IsNullOrWhiteSpace($state.Range) -and $state.Last -eq 0 -and $state.StashIndex -lt 0)
        $exported = @(Invoke-BatchExport -Targets @($batchRepos.ToArray()) -State $state -InteractivePickers:$directInteractive)
        if ($exported.Count -eq 0) { $script:ExitCode = 1 }
        return
    }

    $goDashboard = $Menu.IsPresent -or ($null -eq $cwdRepoRoot)
    if (-not $goDashboard -and $cwdRepoRoot) {
        $curRepo = Get-RepoSummary -RepoPath $cwdRepoRoot
        $lastExported = @(Invoke-BatchExport -Targets @($curRepo) -State $state -InteractivePickers:$hasActionFlags)
        while ($true) {
            $aiTag = if ($state.AI) { 'ON' } else { 'OFF' }
            Write-Host ""
            Write-Host (C $script:Pal.Muted "  [Enter/q] Exit  [r] Re-export  [m] Mode($($state.Mode))  [a] AI .md($aiTag)  [v] View  [e] Explore  [d] Dashboard  [?] Help") -NoNewline
            Write-Host ' > ' -NoNewline
            $raw = Read-Host
            if ($null -eq $raw) { return }
            $cmd = $raw.Trim()
            if ([string]::IsNullOrWhiteSpace($cmd) -or $cmd -ieq 'q') { return }
            switch -Regex ($cmd.ToLowerInvariant()) {
                '^(\?|h|help)$' { Show-HelpCheatSheet }
                '^r$' {
                    $curRepo = Get-RepoSummary -RepoPath $cwdRepoRoot
                    $lastExported = @(Invoke-BatchExport -Targets @($curRepo) -State $state)
                }
                '^v$' { if ($lastExported.Count -gt 0) { Open-DiffFiles -Paths $lastExported } }
                '^e$' {
                    if ($lastExported.Count -gt 0) {
                        Reveal-DiffFiles -Paths $lastExported
                        Write-Host (C $script:Pal.Green "  $($script:Sym.Check) Revealed in Explorer.")
                    } else {
                        Write-Host (C $script:Pal.Amber '  Nothing exported yet in this session.')
                    }
                }
                '^a$' {
                    $curRepo = Get-RepoSummary -RepoPath $cwdRepoRoot
                    $state.AI = -not $state.AI
                    $state.Context = if ($state.AI -and -not $script:ContextBound) { 12 } else { $Context }
                    $state.ExcludeNoise = if ($state.AI) { -not $IncludeLockfiles.IsPresent } else { $NoLockfiles.IsPresent }
                    $lastExported = @(Invoke-BatchExport -Targets @($curRepo) -State $state)
                }
                '^m$' {
                    $modes = @('wip', 'staged', 'unstaged', 'head', 'commits', 'branch', 'stash')
                    Write-Host (C $script:Pal.Cyan '  Modes: 1:WIP  2:Staged  3:Unstaged  4:HEAD  5:Commits  6:Branch  7:Stash')
                    Write-Host '  Pick mode # > ' -NoNewline
                    $mpRaw = Read-Host
                    $mp = if ($null -ne $mpRaw) { $mpRaw.Trim() } else { '' }
                    if ($mp -match '^[1-7]$') {
                        $curRepo = Get-RepoSummary -RepoPath $cwdRepoRoot
                        $state.Mode = $modes[[int]$mp - 1]; $state.Range = $null; $state.Last = 0; $state.StashIndex = -1
                        $lastExported = @(Invoke-BatchExport -Targets @($curRepo) -State $state -InteractivePickers)
                    }
                }
                '^d$' { $goDashboard = $true; break }
                default { Write-Host (C $script:Pal.Amber "  Unknown action: $cmd (type ? for help)") }
            }
            if ($goDashboard) { break }
        }
    }

    $repos  = @(Get-GitHubRepos -Root $state.RootDir)
    $banner = ''
    while ($true) {
        Render-Dashboard -Repos $repos -State $state -StatusBanner $banner
        $banner = ''
        Write-Host ""
        Write-Host (C $script:Pal.Cyan '  xdf') -NoNewline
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
            $repos  = @(Get-GitHubRepos -Root $state.RootDir)
            $banner = C $script:Pal.Green "$($script:Sym.Check) Refreshed $($repos.Count) repositories."
            continue
        }
        if ($cmd -ieq 'a') {
            $state.AI = -not $state.AI
            $state.Context = if ($state.AI -and -not $script:ContextBound) { 12 } else { $Context }
            $state.ExcludeNoise = if ($state.AI) { -not $IncludeLockfiles.IsPresent } else { $NoLockfiles.IsPresent }
            $ctxLabel = if ($state.FuncCtx) { '-W' } else { "-U$($state.Context)" }
            $lockLabel = if ($state.ExcludeNoise) { 'off' } else { 'on' }
            $aiDesc = if ($state.AI) { "AI .md ($ctxLabel, lockfiles $lockLabel)" } else { '.diff (patch)' }
            $banner = C $script:Pal.Violet "Format switched to $aiDesc."
            continue
        }
        if ($cmd -ieq 'v') {
            if ($lastExported.Count -gt 0) {
                Open-DiffFiles -Paths $lastExported
                $banner = C $script:Pal.Green "$($script:Sym.Check) Opened $($lastExported.Count) file(s)."
            } else {
                $banner = C $script:Pal.Amber 'Nothing exported yet in this session.'
            }
            continue
        }
        if ($cmd -ieq 'e') {
            if ($lastExported.Count -gt 0) {
                Reveal-DiffFiles -Paths $lastExported
                $banner = C $script:Pal.Green "$($script:Sym.Check) Revealed in Explorer."
            } else {
                $banner = C $script:Pal.Amber 'Nothing exported yet in this session.'
            }
            continue
        }
        if ($cmd -ieq 'c') {
            if (Test-Path -LiteralPath $state.OutDir -PathType Container) {
                $files = @(Get-ChildItem -LiteralPath $state.OutDir -File -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -like '*.diff' -or $_.Name -like '*_ai.md' })
                if ($files.Count -eq 0) {
                    $banner = C $script:Pal.Muted 'No *.diff / *_ai.md files to clear.'
                } else {
                    $inCwd = $state.OutDir -ieq (Get-Location).ProviderPath.TrimEnd('\', '/')
                    $promptMsg = if ($inCwd) {
                        "  Delete $($files.Count) *.diff / *_ai.md file(s) in CURRENT directory ($($state.OutDir))? [y/N] "
                    } else {
                        "  Delete $($files.Count) *.diff / *_ai.md file(s) in $($state.OutDir)? [y/N] "
                    }
                    Write-Host (C $script:Pal.Amber $promptMsg) -NoNewline
                    $ans = Read-Host
                    if ($null -ne $ans -and $ans.Trim() -match '^(y|yes)$') {
                        $files | Remove-Item -Force
                        $banner = C $script:Pal.Green "$($script:Sym.Check) Cleaned $($files.Count) file(s)."
                    } else { $banner = C $script:Pal.Muted 'Cleanup cancelled.' }
                }
            } else { $banner = C $script:Pal.Muted 'No _diffs folder yet.' }
            continue
        }
        if ($cmd -ieq 'm') {
            $modes = @('wip', 'staged', 'unstaged', 'head', 'commits', 'branch', 'stash')
            Write-Host (C $script:Pal.Cyan '  Modes: 1:WIP  2:Staged  3:Unstaged  4:HEAD  5:Commits  6:Branch  7:Stash')
            Write-Host '  Pick mode # > ' -NoNewline
            $mpRaw = Read-Host
            $mp = if ($null -ne $mpRaw) { $mpRaw.Trim() } else { '' }
            if ($mp -match '^[1-7]$') {
                $state.Mode = $modes[[int]$mp - 1]; $state.Range = $null; $state.Last = 0; $state.StashIndex = -1
                $banner = C $script:Pal.Violet "Mode set to $($state.Mode)."
            } else { $banner = C $script:Pal.Amber 'Mode unchanged.' }
            continue
        }

        $pickedRepos = @(Resolve-Selection -InputText $cmd -Repos $repos)
        if ($pickedRepos.Count -eq 0) {
            $banner = C $script:Pal.Amber "No repositories matched '$cmd'."
            continue
        }
        $lastExported = @(Invoke-BatchExport -Targets $pickedRepos -State $state -InteractivePickers)
        $repos = @(Get-GitHubRepos -Root $state.RootDir)
        $banner = if ($lastExported.Count -gt 0) {
            C $script:Pal.Green "$($script:Sym.Check) Exported $($lastExported.Count) file(s). Ready for next command."
        } else {
            C $script:Pal.Amber 'No files exported.'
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
