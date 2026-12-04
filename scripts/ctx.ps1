param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$ArgsList,
    [string]$RootDir = $(if ($env:CTX_ROOT_DIR) { $env:CTX_ROOT_DIR } else { Join-Path $env:USERPROFILE 'Documents\GitHub' }),
    [switch]$NoClip,
    [switch]$Print,
    [Alias('h')][switch]$Help
)

$origOutEnc = [Console]::OutputEncoding
$origInEnc  = [Console]::InputEncoding
try {
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $utf8NoBom
    [Console]::InputEncoding  = $utf8NoBom
} catch {}

$script:ExitCode = 0
$script:SecretFileRegex = '(?i)(^\.env(\..+)?$|\.(pem|key|p12|pfx|jks)$|id_rsa|id_ed25519|secrets?\.(json|ya?ml|toml))$'
$script:LangMap = @{
    ps1 = 'powershell'; psm1 = 'powershell'; js = 'javascript'; mjs = 'javascript'
    ts = 'typescript'; py = 'python'; kt = 'kotlin'; kts = 'kotlin'
    md = 'markdown'; yml = 'yaml'; sh = 'bash'; cmd = 'bat'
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
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()
    $proc.WaitForExit()
    return [pscustomobject]@{ Code = $proc.ExitCode; Out = $outTask.Result; Err = $errTask.Result }
}

function Resolve-RepoRoot {
    param([string]$DirPath)
    if ([string]::IsNullOrWhiteSpace($DirPath) -or -not (Test-Path -LiteralPath $DirPath -PathType Container)) { return $null }
    $res = Invoke-Git -RepoDir $DirPath -GitArgs @('rev-parse', '--show-toplevel')
    if ($res.Code -ne 0 -or [string]::IsNullOrWhiteSpace($res.Out)) { return $null }
    return [System.IO.Path]::GetFullPath(($res.Out.Trim() -replace '/', '\'))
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

function Show-Usage {
    param([switch]$WithRepos)
    @(
        'ctx - Pack repo AI_CONTEXT.md, git status/commits, files & requested files for Web Architect.',
        'Usage:',
        '  ctx <repo|dir> [file ...] [-RootDir <dir>] [-Print] [-NoClip] [-Help|-h]',
        '  ctx [file ...]            (inside a Git repository)',
        'Options:',
        '  -RootDir   Base folder scanned for repo names (default: CTX_ROOT_DIR or ~/Documents/GitHub)',
        '  -Print     Print generated Markdown to stdout',
        '  -NoClip    Skip copying to clipboard',
        '  -Help, -h  Show this usage block',
        'Examples:',
        '  ctx my-repo README.md     |   ctx -Print -NoClip'
    ) | ForEach-Object { Write-Host $_ }
    if ($WithRepos -and (Test-Path -LiteralPath $RootDir -PathType Container)) {
        $dirs = @(Get-ChildItem -LiteralPath $RootDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name)
        $repos = @($dirs | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName '.git') } | ForEach-Object { $_.Name })
        if ($repos.Count -gt 0) { Write-Host ('Available repos: ' + ($repos -join ', ')) }
    }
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

function Main {
    $posArgs = @($ArgsList | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $helpTokens = @('--help', '-help', '/?', '-?', '/h', '-h')
    if ($Help -or @($posArgs | Where-Object { $helpTokens -contains $_.ToLowerInvariant() }).Count -gt 0) {
        Show-Usage
        return
    }

    if (-not (Get-Command 'git' -ErrorAction SilentlyContinue)) {
        Write-Host 'Error: git was not found on PATH. Install Git and reopen your terminal.' -ForegroundColor Red
        $script:ExitCode = 1
        return
    }

    $cwdPath = (Get-Location).ProviderPath
    if (-not [string]::IsNullOrWhiteSpace($RootDir) -and -not [System.IO.Path]::IsPathRooted($RootDir)) {
        $RootDir = [System.IO.Path]::GetFullPath((Join-Path $cwdPath $RootDir))
    }
    $repoRoot = $null; $reqFiles = @(); $fromCwd = $false

    if ($posArgs.Count -gt 0) {
        $first = $posArgs[0]; $matchedDir = $null
        if ($first -notmatch '[/\\:]' -and $first -ne '.' -and $first -ne '..') {
            $ghCandidate = Join-Path $RootDir $first
            if (Test-Path -LiteralPath $ghCandidate -PathType Container) { $matchedDir = $ghCandidate }
        }
        if (-not $matchedDir -and (Test-Path -LiteralPath $first -PathType Container)) {
            $matchedDir = (Resolve-Path -LiteralPath $first).ProviderPath
        }
        if ($matchedDir) {
            $repoRoot = Resolve-RepoRoot -DirPath $matchedDir
            if (-not $repoRoot) {
                Write-Host ("Not a Git repository: $matchedDir") -ForegroundColor Yellow
                Show-Usage -WithRepos
                $script:ExitCode = 1; return
            }
            if ($posArgs.Count -gt 1) { $reqFiles = @($posArgs[1..($posArgs.Count - 1)]) }
        }
    }

    if (-not $repoRoot) {
        $repoRoot = Resolve-RepoRoot -DirPath $cwdPath
        if ($repoRoot) {
            $fromCwd = $true; $reqFiles = @($posArgs)
        } else {
            if ($posArgs.Count -gt 0) {
                Write-Host ("Target not found and CWD is not inside a Git repo: $($posArgs[0])") -ForegroundColor Yellow
                Show-Usage -WithRepos
                $script:ExitCode = 1; return
            }
            Show-Usage -WithRepos
            return
        }
    }

    $repoName = [System.IO.Path]::GetFileName($repoRoot.TrimEnd('\', '/'))
    $brRes = Invoke-Git -RepoDir $repoRoot -GitArgs @('rev-parse', '--abbrev-ref', 'HEAD')
    $branch = if ($brRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($brRes.Out)) {
        $b = $brRes.Out.Trim(); if ($b -eq 'HEAD') { '(detached)' } else { $b }
    } else { '(unborn)' }
    $shaRes = Invoke-Git -RepoDir $repoRoot -GitArgs @('rev-parse', '--short', 'HEAD')
    $headSha = if ($shaRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($shaRes.Out)) { $shaRes.Out.Trim() } else { '(none)' }

    $bt = '`'; $f3 = '```'
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("# Context Pack: $repoName`nBranch: $bt$branch$bt | HEAD: $bt$headSha$bt`n`n## AI_CONTEXT.md`n")

    $aiPath = Join-Path $repoRoot 'AI_CONTEXT.md'
    if (Test-Path -LiteralPath $aiPath -PathType Leaf) {
        $aiText = ([System.IO.File]::ReadAllText($aiPath, [System.Text.UTF8Encoding]::new($false)) -replace "`r`n", "`n").TrimEnd("`n")
        [void]$sb.Append($(if ([string]::IsNullOrWhiteSpace($aiText)) { "_AI_CONTEXT.md is empty._`n" } else { "$aiText`n" }))
    } else {
        [void]$sb.Append("_No AI_CONTEXT.md found._`n")
    }

    $stRes = Invoke-Git -RepoDir $repoRoot -GitArgs @('status', '-sb')
    $stText = if ($stRes.Out) { ($stRes.Out -replace "`r`n", "`n").TrimEnd("`n") } else { '(unavailable)' }
    $lgRes = Invoke-Git -RepoDir $repoRoot -GitArgs @('log', '-n', '5', '--oneline')
    $lgText = if ($lgRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($lgRes.Out)) {
        ($lgRes.Out -replace "`r`n", "`n").TrimEnd("`n")
    } else { '(no commits yet)' }
    [void]$sb.Append("`n## Git Status & Recent Commits`n${f3}text`n$stText`n$f3`n${f3}text`n$lgText`n$f3`n")

    $lsRes = Invoke-Git -RepoDir $repoRoot -GitArgs @('ls-files', '--cached', '--others', '--exclude-standard')
    $lsLines = if ($lsRes.Code -eq 0 -and -not [string]::IsNullOrWhiteSpace($lsRes.Out)) {
        @(($lsRes.Out -replace "`r`n", "`n").TrimEnd("`n") -split "`n")
    } else { @() }
    [void]$sb.Append("`n## Files`n")
    [void]$sb.Append($(if ($lsLines.Count -gt 0) { "${f3}text`n" + ($lsLines -join "`n") + "`n$f3`n" } else { "_No tracked or untracked files._`n" }))

    $includedFull = 0
    if ($reqFiles.Count -gt 0) {
        [void]$sb.Append("`n## Requested Files`n")
        foreach ($rf in $reqFiles) {
            $full = [System.IO.Path]::GetFullPath((Join-Path $repoRoot $rf))
            if (-not (Test-Path -LiteralPath $full) -and $fromCwd) {
                $cwdCandidate = [System.IO.Path]::GetFullPath((Join-Path $cwdPath $rf))
                if (Test-Path -LiteralPath $cwdCandidate) { $full = $cwdCandidate }
            }
            $relLabel = if ($full.StartsWith($repoRoot + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                $full.Substring($repoRoot.Length + 1) -replace '\\', '/'
            } else { $rf -replace '\\', '/' }

            $fileName = [System.IO.Path]::GetFileName($full)
            if ($fileName -match $script:SecretFileRegex) {
                Write-Host ("Warning: skipped potential secret file '$relLabel'") -ForegroundColor Yellow
                [void]$sb.Append("`n### $relLabel`n_Skipped: potential secret file._`n")
                continue
            }

            if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
                Write-Host ("Warning: skipped missing or non-file path '$rf'") -ForegroundColor Yellow
                [void]$sb.Append("`n### $relLabel`n_Skipped: file not found or is a directory._`n")
                continue
            }
            $fileLen = ([System.IO.FileInfo]::new($full)).Length
            if ($fileLen -gt 102400) {
                Write-Host ("Warning: skipped '$relLabel' ($([math]::Round($fileLen / 1024, 1)) KB > 100 KB limit)") -ForegroundColor Yellow
                [void]$sb.Append("`n### $relLabel`n_Skipped: exceeds 100 KB limit ($fileLen B)._`n")
                continue
            }
            if ($fileLen -gt 0 -and (Test-BinaryFile -FilePath $full)) {
                Write-Host ("Warning: skipped binary file '$relLabel'") -ForegroundColor Yellow
                [void]$sb.Append("`n### $relLabel`n_Skipped: binary file._`n")
                continue
            }
            $content = ([System.IO.File]::ReadAllText($full, [System.Text.UTF8Encoding]::new($false)) -replace "`r`n", "`n").TrimEnd("`n")
            $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant().TrimStart('.')
            $lang = if ($script:LangMap.ContainsKey($ext)) { $script:LangMap[$ext] } else { $ext }
            $fence = Get-SafeFence -Content $content
            [void]$sb.Append("`n### $relLabel`n$fence$lang`n$content`n$fence`n")
            $includedFull++
        }
    }

    $bundle = $sb.ToString().TrimEnd("`n")
    if ($Print) { Write-Output $bundle; Write-Host '' }

    $bytes = [System.Text.Encoding]::UTF8.GetByteCount($bundle)
    $tokens = [math]::Ceiling($bytes / 4)
    $sizeStr = if ($bytes -lt 1024) { "$bytes B" } else { ('{0:N1} KB ({1} B)' -f ($bytes / 1024), $bytes) }
    $fileSummary = if ($reqFiles.Count -gt 0) { "$includedFull full / $($lsLines.Count) listed" } else { "$($lsLines.Count) listed" }
    Write-Host ("Context Pack: $repoName ($branch @ $headSha) | $fileSummary | $sizeStr | ~$tokens tokens") -ForegroundColor Cyan

    if ($NoClip) {
        Write-Host 'Clipboard skipped (-NoClip).' -ForegroundColor DarkGray
    } elseif ([string]::IsNullOrEmpty($bundle)) {
        Write-Host 'Clipboard skipped (empty bundle).' -ForegroundColor Yellow
    } elseif ($bytes -gt 524288) {
        Write-Host "Clipboard skipped: exceeds 512 KB cap ($bytes B)." -ForegroundColor Yellow
    } else {
        try {
            Set-Clipboard -Value $bundle
            Write-Host 'Copied to clipboard! Paste into Web Architect (Ctrl+V).' -ForegroundColor Green
        } catch {
            Write-Host ("Clipboard failed: $($_.Exception.Message)") -ForegroundColor Yellow
        }
    }
}

Main
try {
    [Console]::OutputEncoding = $origOutEnc
    [Console]::InputEncoding  = $origInEnc
} catch {}
exit $script:ExitCode
