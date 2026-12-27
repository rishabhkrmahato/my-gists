# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    Read-only Windows setup audit that writes a redacted UTF-8 (no BOM) snapshot to a text file.
.DESCRIPTION
    Collects OS/shell info, WinGet & Store apps, installed programs by date, user PATH & redacted
    user environment variables, Startup/SendTo/Run/root scheduled tasks, selected OS tweaks,
    user fonts, ungrouped enabled inbound firewall rules, PowerToys Keyboard Manager mappings,
    portable directories, common dotfiles, and global CLI / Git / VS Code inventories.
.PARAMETER OutPath
    Output text file path (default: %TEMP%\pc-audit.txt).
.PARAMETER ExtraDirs
    Additional portable-app or tool directories to list (top-level entries only).
.PARAMETER NoReveal
    Skip opening File Explorer to select the generated report file.
.PARAMETER Help
    Display the TrueColor rounded-box command reference and cheat sheet.
#>
[CmdletBinding()]
param(
    [string]$OutPath = (Join-Path $env:TEMP 'pc-audit.txt'),
    [string[]]$ExtraDirs = @('C:\Tools', 'C:\PortableApps'),
    [switch]$NoReveal,
    [Alias('h')]
    [switch]$Help
)

$origOutputEncoding = $null
try {
    $origOutputEncoding = [Console]::OutputEncoding
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
} catch {
    # Ignore hosts without an attached console handle
}

$script:ExitCode = 0
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$script:RedactedCount = 0
$script:UseColor = $false
try {
    if (-not $env:NO_COLOR -and -not [Console]::IsOutputRedirected) {
        if ($Host.UI.SupportsVirtualTerminal) { $script:UseColor = $true }
        elseif ($env:WT_SESSION -or $env:TERM_PROGRAM) { $script:UseColor = $true }
    }
} catch {}
$script:Esc = [char]27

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
    $m = [Math]::Floor($totalSec / 60)
    $s = $totalSec % 60
    return ('{0}m {1}s' -f $m, $s)
}

function Show-BoxHeader {
    param([string]$Title, [int]$Width = 72)
    $S = $script:Sym
    $horiz = [string]::new($S.H, $Width)
    Write-Host ''
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  $Title"
    if ($hdr.Length -gt $Width) { $hdr = $hdr.Substring(0, $Width - 3) + '...' }
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($Width)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
}

function Show-SummaryBox {
    param(
        [string]$SavedPath,
        [long]$SizeBytes,
        [int]$LineCount,
        [int]$RedactedCount,
        [double]$ElapsedSec
    )
    $S = $script:Sym
    $maxW = 92
    $minW = 72
    $displayPath = $SavedPath
    if ($displayPath.Length -gt ($maxW - 14)) {
        $displayPath = '...' + $displayPath.Substring($displayPath.Length - ($maxW - 17))
    }
    $rows = @(
        @{ Label = 'Output   '; Value = $displayPath; Style = $script:Pal.Cyan },
        @{ Label = 'Size     '; Value = ('{0}  {1}  {2} lines' -f (Format-Bytes -Bytes $SizeBytes), $S.Mid, $LineCount); Style = $script:Pal.Bold },
        @{ Label = 'Redacted '; Value = ('{0} value(s) masked' -f $RedactedCount); Style = $(if ($RedactedCount -gt 0) { $script:Pal.Amber } else { $script:Pal.Muted }) },
        @{ Label = 'Elapsed  '; Value = (Format-Duration -Seconds $ElapsedSec); Style = $script:Pal.Green }
    )
    $note = 'Skim pc-audit.txt before pasting or uploading to any cloud AI.'
    $innerW = $minW
    foreach ($r in $rows) {
        $len = 2 + $r.Label.Length + 2 + $r.Value.Length + 2
        if ($len -gt $innerW) { $innerW = $len }
    }
    if (($note.Length + 4) -gt $innerW) { $innerW = $note.Length + 4 }
    if ($innerW -gt $maxW) { $innerW = $maxW }

    $horiz = [string]::new($S.H, $innerW)
    Write-Host ''
    Write-Host (C $script:Pal.Green ("  $($S.TL)$horiz$($S.TR)"))
    $title = "  $($S.Check) Audit Snapshot Saved"
    Write-Host ((C $script:Pal.Green "  $($S.V)") + (C $script:Pal.Bold $title.PadRight($innerW)) + (C $script:Pal.Green $S.V))
    Write-Host (C $script:Pal.Green ("  $($S.V)$horiz$($S.V)"))
    foreach ($r in $rows) {
        $prefix = "  $($r.Label)  "
        $avail = $innerW - $prefix.Length - 2
        $val = $r.Value
        if ($val.Length -gt $avail) { $val = $val.Substring(0, $avail - 3) + '...' }
        $pad = ' ' * ($innerW - $prefix.Length - $val.Length)
        Write-Host ((C $script:Pal.Green "  $($S.V)") + (C $script:Pal.Muted $prefix) + (C $r.Style $val) + $pad + (C $script:Pal.Green $S.V))
    }
    $noteLine = "  $($S.Dot) $note"
    if ($noteLine.Length -gt $innerW) { $noteLine = $noteLine.Substring(0, $innerW - 3) + '...' }
    Write-Host ((C $script:Pal.Green "  $($S.V)") + (C $script:Pal.Amber $noteLine.PadRight($innerW)) + (C $script:Pal.Green $S.V))
    Write-Host (C $script:Pal.Green ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ''
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    Show-BoxHeader -Title "WINDOWS-SETUP-AUDIT  $($S.Mid)  Read-Only PC Snapshot (PS 5.1+)" -Width 72
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'USAGE'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'windows-setup-audit.ps1                          '), 'Write %TEMP%\pc-audit.txt & reveal')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'windows-setup-audit.ps1 -OutPath <file> -NoReveal'), 'Custom output without Explorer')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'OPTIONS'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-OutPath <path>    '), 'Output file path (def: %TEMP%\pc-audit.txt)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-ExtraDirs <dirs>  '), 'Portable dirs to list (def: C:\Tools, C:\PortableApps)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Muted '-NoReveal          '), 'Skip opening File Explorer with /select')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Muted '-Help, -h          '), 'Show this command reference and exit')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan '.\windows-setup-audit.ps1                            '), (C $script:Pal.Muted '# Default audit + Explorer select'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan '.\windows-setup-audit.ps1 -OutPath .\pc.txt -NoReveal'), (C $script:Pal.Muted '# Quiet custom snapshot'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan '.\windows-setup-audit.ps1 -ExtraDirs C:\Tools,D:\Apps'), (C $script:Pal.Muted '# Include extra portable folders'))
    Write-Host ''
}

function Write-SectionStatus {
    param(
        [string]$Label,
        [string]$Detail,
        [bool]$Ok = $true
    )
    $S = $script:Sym
    $glyph = if ($Ok) { C $script:Pal.Green $S.Check } else { C $script:Pal.Muted $S.Mid }
    $labelText = $Label.PadRight(28)
    $detailStyle = if ($Ok) { $script:Pal.Muted } else { $script:Pal.Dim }
    Write-Host ("  $glyph  $labelText  " + (C $detailStyle $Detail))
}

try {
    if ($Help) {
        Show-HelpCheatSheet
        $script:ExitCode = 0
    } else {
        $S = $script:Sym
        $sw = [Diagnostics.Stopwatch]::StartNew()
        Show-BoxHeader -Title "WINDOWS-SETUP-AUDIT  $($S.Mid)  Read-Only Snapshot" -Width 72
        Write-Host ''

    $sb = New-Object System.Text.StringBuilder
    $secretKeyPattern = '(?i)(KEY|TOKEN|SECRET|PASS|PWD|AUTH|CRED|COOKIE|PAT(?!H)|PRIVATE|CERT)'
    $urlCredPattern = '://[^/\s:@]+:[^/\s@]+@'
    $tokenPrefixPattern = '(ghp_|github_pat_|\bsk-|AIza)'

    function Add-Line {
        param([string]$Text = '')
        [void]$sb.Append($Text)
        [void]$sb.Append("`n")
    }

    function Add-Section {
        param([string]$Title)
        Add-Line ''
        Add-Line ('=' * 72)
        Add-Line $Title
        Add-Line ('=' * 72)
    }

    function Protect-AuditValue {
        param(
            [string]$Key,
            [string]$Value
        )
        if ($null -eq $Value) {
            return ''
        }
        if ($Key -and $Key -match $secretKeyPattern) {
            $script:RedactedCount++
            return '[REDACTED]'
        }
        if ($Value -match $urlCredPattern -or $Value -cmatch $tokenPrefixPattern) {
            $script:RedactedCount++
            return '[REDACTED]'
        }
        return $Value
    }

    function Protect-FreeText {
        param([string]$Text)
        if ([string]::IsNullOrEmpty($Text)) {
            return $Text
        }
        if ($Text -match $urlCredPattern -or $Text -cmatch $tokenPrefixPattern) {
            $script:RedactedCount++
            return '[REDACTED]'
        }
        return $Text
    }

    function Invoke-ToolCapture {
        param(
            [Parameter(Mandatory)][string]$CommandName,
            [string[]]$Arguments = @()
        )
        $cmd = Get-Command -Name $CommandName -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd) {
            return [pscustomobject]@{
                Available = $false
                ExitCode  = $null
                Lines     = @()
                Reason    = '(unavailable)'
            }
        }
        try {
            $localEap = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            $global:LASTEXITCODE = 0
            try {
                $raw = & $cmd.Source @Arguments 2>&1
                $exitCode = $LASTEXITCODE
            } finally {
                $ErrorActionPreference = $localEap
            }
            $lines = @(
                foreach ($item in @($raw)) {
                    if ($null -ne $item) {
                        $item.ToString()
                    }
                }
            )
            return [pscustomobject]@{
                Available = $true
                ExitCode  = $exitCode
                Lines     = $lines
                Reason    = ''
            }
        } catch {
            return [pscustomobject]@{
                Available = $false
                ExitCode  = $null
                Lines     = @()
                Reason    = "(unavailable: $($_.Exception.Message))"
            }
        }
    }

    function Clean-WingetOutput {
        param([string[]]$Lines)
        $ansiPattern = '\x1b\[[0-9;?]*[ -/]*[@-~]'
        $cleaned = New-Object System.Collections.Generic.List[string]
        foreach ($line in @($Lines)) {
            if ($null -eq $line) { continue }
            $parts = $line -split "`r"
            $last = ''
            for ($i = $parts.Length - 1; $i -ge 0; $i--) {
                $candidate = ($parts[$i] -replace $ansiPattern, '').TrimEnd()
                if (-not [string]::IsNullOrWhiteSpace($candidate)) {
                    $last = $candidate
                    break
                }
            }
            if ([string]::IsNullOrWhiteSpace($last)) { continue }
            if ($last -match '^\s*[-\\|/]+\s*$') { continue }
            if ($last -match '[\u2588\u2592\u2591\u2593]') { continue }
            if ($last -match '\d+(?:\.\d+)?\s*(?:B|KB|MB|GB)\s*/\s*\d+(?:\.\d+)?\s*(?:B|KB|MB|GB)') { continue }
            $cleaned.Add($last)
        }
        return $cleaned.ToArray()
    }

    function Get-ShortcutTarget {
        param([string]$Path)
        if (-not $Path.EndsWith('.lnk', [System.StringComparison]::OrdinalIgnoreCase)) {
            return ''
        }
        $shell = $null
        try {
            $shell = New-Object -ComObject WScript.Shell
            $sc = $shell.CreateShortcut($Path)
            if ($sc.TargetPath) {
                $argsPart = if ($sc.Arguments) { " $(Protect-FreeText -Text $sc.Arguments)" } else { '' }
                return " -> $($sc.TargetPath)$argsPart"
            }
        } catch {
            # Ignore unreadable shortcut metadata
        } finally {
            if ($null -ne $shell) {
                [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell)
            }
        }
        return ''
    }

    function Write-FolderListing {
        param([string]$Path)
        if (-not (Test-Path -LiteralPath $Path)) {
            Add-Line "  (not found: $Path)"
            return
        }
        try {
            $items = @(Get-ChildItem -LiteralPath $Path -Force -ErrorAction Stop | Where-Object { $_.Name -ne 'desktop.ini' } | Sort-Object @{ Expression = { -not $_.PSIsContainer } }, Name)
            if ($items.Count -eq 0) {
                Add-Line '  (empty)'
                return
            }
            foreach ($item in $items) {
                $kind = if ($item.PSIsContainer) { '[DIR] ' } else { '[FILE]' }
                $target = if (-not $item.PSIsContainer) { Get-ShortcutTarget -Path $item.FullName } else { '' }
                Add-Line "  $kind $($item.Name)$target"
            }
        } catch {
            Add-Line "  (unavailable: $($_.Exception.Message))"
        }
    }

    Add-Line 'Windows Setup Audit Snapshot (Read-Only)'
    Add-Line "Generated : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Add-Line "Output    : $OutPath"
    Add-Line 'Note      : Secret-like env/git values are masked, but skim this file before sharing externally.'

    # 1. OS & SHELL
    Add-Section '1. OS & SHELL'
    $cv = $null
    try {
        $cv = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
    } catch {
        $cv = $null
    }
    $osCaption = $null
    $osVersion = $null
    $installDateIso = '(unknown)'
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $osCaption = $os.Caption
        $osVersion = $os.Version
        if ($os.InstallDate) {
            $installDateIso = $os.InstallDate.ToString('yyyy-MM-dd HH:mm')
        }
    } catch {
        if ($cv -and $cv.ProductName) {
            $osCaption = $cv.ProductName
        }
    }
    if ($installDateIso -eq '(unknown)' -and $cv -and $cv.InstallDate) {
        try {
            $epoch = [DateTime]::SpecifyKind([DateTime]'1970-01-01 00:00:00', [DateTimeKind]::Utc)
            $installDateIso = $epoch.AddSeconds([int64]$cv.InstallDate).ToLocalTime().ToString('yyyy-MM-dd HH:mm')
        } catch {
            $installDateIso = '(unknown)'
        }
    }
    $displayVersion = if ($cv -and $cv.DisplayVersion) { $cv.DisplayVersion } else { '(unknown)' }
    $buildStr = if ($cv -and $cv.CurrentBuild) {
        if ($null -ne $cv.UBR) { "$($cv.CurrentBuild).$($cv.UBR)" } else { "$($cv.CurrentBuild)" }
    } else {
        [Environment]::OSVersion.Version.ToString()
    }
    $arch = if ([Environment]::Is64BitOperatingSystem) { '64-bit' } else { '32-bit' }
    Add-Line "OS              : $(if ($osCaption) { $osCaption } else { '(unknown)' }) ($arch)"
    Add-Line "Display Version : $displayVersion"
    Add-Line "Build           : $buildStr$(if ($osVersion) { " ($osVersion)" } else { '' })"
    Add-Line "Install Date    : $installDateIso"
    Add-Line "PowerShell      : $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))"
    Write-SectionStatus -Label 'OS & shell' -Detail "$displayVersion ($buildStr) $($S.Mid) PS $($PSVersionTable.PSVersion)" -Ok ($null -ne $osCaption)

    # 2. WINGET APPS & STORE APPS
    Add-Section '2. WINGET APPS (--source winget)'
    $wgOk = $false
    $wgDetail = 'unavailable'
    $wg = Invoke-ToolCapture -CommandName 'winget' -Arguments @('list', '--source', 'winget', '--disable-interactivity', '--accept-source-agreements')
    if (-not $wg.Available) {
        Add-Line "  $($wg.Reason)"
    } else {
        $wgLines = Clean-WingetOutput -Lines $wg.Lines
        if ($wgLines.Count -eq 0) {
            Add-Line $(if ($wg.ExitCode -ne 0) { "  (unavailable: winget exit $($wg.ExitCode))" } else { '  (none)' })
            $wgOk = ($wg.ExitCode -eq 0)
            $wgDetail = if ($wgOk) { '0 lines' } else { "unavailable (exit $($wg.ExitCode))" }
        } else {
            foreach ($l in $wgLines) { Add-Line $l }
            $wgOk = $true
            $wgDetail = "$($wgLines.Count) lines"
        }
    }
    Write-SectionStatus -Label 'WinGet apps' -Detail $wgDetail -Ok $wgOk

    Add-Section '2b. STORE APPS (--source msstore)'
    $msOk = $false
    $msDetail = 'unavailable'
    $ms = Invoke-ToolCapture -CommandName 'winget' -Arguments @('list', '--source', 'msstore', '--disable-interactivity', '--accept-source-agreements')
    if (-not $ms.Available) {
        Add-Line "  $($ms.Reason)"
    } else {
        $msLines = Clean-WingetOutput -Lines $ms.Lines
        if ($msLines.Count -eq 0) {
            Add-Line $(if ($ms.ExitCode -ne 0) { "  (unavailable: winget exit $($ms.ExitCode))" } else { '  (none)' })
            $msOk = ($ms.ExitCode -eq 0)
            $msDetail = if ($msOk) { '0 lines' } else { "unavailable (exit $($ms.ExitCode))" }
        } else {
            foreach ($l in $msLines) { Add-Line $l }
            $msOk = $true
            $msDetail = "$($msLines.Count) lines"
        }
    }
    Write-SectionStatus -Label 'Store apps' -Detail $msDetail -Ok $msOk

    # 3. INSTALLED APPS BY DATE
    Add-Section '3. INSTALLED APPS BY DATE'
    $uninstallRoots = @(
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Scope = 'HKLM' },
        @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'; Scope = 'WOW6432' },
        @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Scope = 'HKCU' }
    )
    $noisePattern = 'Visual C\+\+|Redistributable|Targeting Pack|KB\d+'
    $rawApps = New-Object System.Collections.Generic.List[object]
    foreach ($root in $uninstallRoots) {
        try {
            $entries = @(Get-ItemProperty -Path $root.Path -ErrorAction SilentlyContinue)
            foreach ($e in $entries) {
                if ([string]::IsNullOrWhiteSpace($e.DisplayName)) { continue }
                if ($e.SystemComponent -eq 1) { continue }
                $name = ([string]$e.DisplayName).Trim()
                if ($name -match $noisePattern) { continue }
                $dateKey = ''
                $dateLabel = '(no date) '
                if ($e.InstallDate -and ([string]$e.InstallDate) -match '^(\d{4})(\d{2})(\d{2})$') {
                    $dateKey = "$($Matches[1])$($Matches[2])$($Matches[3])"
                    $dateLabel = "$($Matches[1])-$($Matches[2])-$($Matches[3])"
                }
                $ver = if ($e.DisplayVersion) { ([string]$e.DisplayVersion).Trim() } else { '' }
                $pub = if ($e.Publisher) { ([string]$e.Publisher).Trim() } else { '' }
                $rawApps.Add([pscustomobject]@{
                    DateKey   = $dateKey
                    DateLabel = $dateLabel
                    Name      = $name
                    Version   = $ver
                    Publisher = $pub
                    Scope     = $root.Scope
                })
            }
        } catch {
            Add-Line "  (warning: failed reading $($root.Path): $($_.Exception.Message))"
        }
    }
    $seenNames = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $sortedApps = @(
        $rawApps | Sort-Object @{ Expression = { $_.DateKey }; Descending = $true }, @{ Expression = { $_.Name }; Descending = $false }
    )
    $dedupedApps = New-Object System.Collections.Generic.List[object]
    foreach ($app in $sortedApps) {
        if ($seenNames.Add($app.Name)) {
            $dedupedApps.Add($app)
        }
    }
    if ($dedupedApps.Count -eq 0) {
        Add-Line '  (none)'
    } else {
        Add-Line ("  Count: $($dedupedApps.Count)")
        foreach ($app in $dedupedApps) {
            $verPart = if ($app.Version) { " | v$($app.Version)" } else { '' }
            $pubPart = if ($app.Publisher) { " | $($app.Publisher)" } else { '' }
            Add-Line "  $($app.DateLabel) | $($app.Name)$verPart$pubPart [$($app.Scope)]"
        }
    }
    Write-SectionStatus -Label 'Installed apps by date' -Detail "$($dedupedApps.Count) unique" -Ok ($dedupedApps.Count -gt 0)

    # 4. USER PATH & USER ENV VARS
    Add-Section '4. USER PATH & USER ENV VARS'
    Add-Line '--- User PATH ---'
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $pathEntries = @($userPath -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($pathEntries.Count -eq 0) {
        Add-Line '  (empty)'
    } else {
        foreach ($p in $pathEntries) { Add-Line "  $p" }
    }
    Add-Line ''
    Add-Line '--- User Environment Variables (excluding Path; redacted) ---'
    $envTable = [Environment]::GetEnvironmentVariables('User')
    $envKeys = @($envTable.Keys | Where-Object { $_ -and ([string]$_) -ine 'Path' } | Sort-Object)
    if ($envKeys.Count -eq 0) {
        Add-Line '  (none)'
    } else {
        foreach ($k in $envKeys) {
            $safeVal = Protect-AuditValue -Key ([string]$k) -Value ([string]$envTable[$k])
            Add-Line "  $k = $safeVal"
        }
    }
    Write-SectionStatus -Label 'User PATH & env vars' -Detail "$($pathEntries.Count) PATH $($S.Mid) $($envKeys.Count) vars" -Ok $true

    # 5. STARTUP, SENDTO, HKCU RUN & CUSTOM SCHEDULED TASKS
    Add-Section '5. STARTUP, SENDTO, HKCU RUN & SCHEDULED TASKS'
    Add-Line '--- User Startup Folder ---'
    Write-FolderListing -Path ([Environment]::GetFolderPath('Startup'))
    Add-Line ''
    Add-Line '--- SendTo Folder ---'
    Write-FolderListing -Path ([Environment]::GetFolderPath('SendTo'))
    Add-Line ''
    Add-Line '--- HKCU Run ---'
    $runPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    if (Test-Path -LiteralPath $runPath) {
        try {
            $runItem = Get-ItemProperty -LiteralPath $runPath -ErrorAction Stop
            $runProps = @($runItem.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | Sort-Object Name)
            if ($runProps.Count -eq 0) {
                Add-Line '  (none)'
            } else {
                foreach ($prop in $runProps) {
                    $safeVal = Protect-AuditValue -Key $prop.Name -Value ([string]$prop.Value)
                    Add-Line "  $($prop.Name) = $safeVal"
                }
            }
        } catch {
            Add-Line "  (unavailable: $($_.Exception.Message))"
        }
    } else {
        Add-Line '  (not found)'
    }
    Add-Line ''
    Add-Line '--- Custom Scheduled Tasks (TaskPath = "\") ---'
    $taskCountLabel = 'unavailable'
    $taskOk = $false
    if (Get-Command -Name 'Get-ScheduledTask' -ErrorAction SilentlyContinue) {
        try {
            $tasks = @(Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.TaskPath -eq '\' } | Sort-Object TaskName)
            $taskOk = $true
            $taskCountLabel = "$($tasks.Count) tasks"
            if ($tasks.Count -eq 0) {
                Add-Line '  (none)'
            } else {
                foreach ($t in $tasks) {
                    $actionList = @()
                    foreach ($a in @($t.Actions)) {
                        if ($a.Execute) {
                            $argText = if ($a.Arguments) { " $(Protect-FreeText -Text $a.Arguments)" } else { '' }
                            $actionList += "$($a.Execute)$argText"
                        }
                    }
                    $actSummary = if ($actionList.Count -gt 0) { $actionList -join ' ; ' } else { '(no execute action)' }
                    Add-Line "  $($t.TaskName) [$($t.State)] -> $actSummary"
                }
            }
        } catch {
            Add-Line "  (unavailable: $($_.Exception.Message))"
        }
    } else {
        Add-Line '  (unavailable)'
    }
    Write-SectionStatus -Label 'Startup, SendTo, Run, tasks' -Detail $taskCountLabel -Ok $taskOk

    # 6. OS TWEAKS, FONTS, FIREWALL & POWERTOYS
    Add-Section '6. OS TWEAKS, FONTS, FIREWALL & POWERTOYS'
    Add-Line '--- Registry Tweaks ---'
    $tweakChecks = @(
        @{ Label = 'AllowDevelopmentWithoutDevLicense'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'; Name = 'AllowDevelopmentWithoutDevLicense' },
        @{ Label = 'Explorer\Advanced Hidden'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Hidden' },
        @{ Label = 'Explorer\Advanced HideFileExt'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt' },
        @{ Label = 'Policies\Associations LowRiskFileTypes'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Associations'; Name = 'LowRiskFileTypes' }
    )
    foreach ($chk in $tweakChecks) {
        $valStr = '(not set)'
        if (Test-Path -LiteralPath $chk.Path) {
            try {
                $props = Get-ItemProperty -LiteralPath $chk.Path -Name $chk.Name -ErrorAction Stop
                $val = $props.($chk.Name)
                if ($null -ne $val -and [string]$val -ne '') {
                    $valStr = [string]$val
                }
            } catch {
                $valStr = '(not set)'
            }
        }
        Add-Line "  $($chk.Label) = $valStr"
    }

    Add-Line ''
    Add-Line '--- User Fonts (%LOCALAPPDATA%\Microsoft\Windows\Fonts) ---'
    $fontCount = 0
    $userFontsDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    if (Test-Path -LiteralPath $userFontsDir) {
        $fonts = @(Get-ChildItem -LiteralPath $userFontsDir -File -ErrorAction SilentlyContinue | Sort-Object Name)
        $fontCount = $fonts.Count
        if ($fonts.Count -eq 0) {
            Add-Line '  (none)'
        } else {
            foreach ($f in $fonts) { Add-Line "  $($f.Name)" }
        }
    } else {
        Add-Line '  (none / folder missing)'
    }

    Add-Line ''
    Add-Line '--- Firewall Rules (Enabled, Inbound, Ungrouped) ---'
    $fwLabel = 'fw unavailable'
    if (Get-Command -Name 'Get-NetFirewallRule' -ErrorAction SilentlyContinue) {
        try {
            $rules = @(
                Get-NetFirewallRule -Enabled True -Direction Inbound -ErrorAction Stop |
                    Where-Object { [string]::IsNullOrWhiteSpace($_.Group) } |
                    Sort-Object DisplayName
            )
            $fwLabel = "$($rules.Count) fw rules"
            if ($rules.Count -eq 0) {
                Add-Line '  (none)'
            } else {
                Add-Line "  Count: $($rules.Count)"
                foreach ($r in $rules) {
                    Add-Line "  $($r.DisplayName) [Action=$($r.Action); Profile=$($r.Profile)]"
                }
            }
        } catch {
            Add-Line "  (unavailable: $($_.Exception.Message))"
        }
    } else {
        Add-Line '  (unavailable)'
    }

    Add-Line ''
    Add-Line '--- PowerToys Keyboard Manager (default.json) ---'
    $ptLabel = 'no PowerToys KBM'
    $ptKbm = Join-Path $env:LOCALAPPDATA 'Microsoft\PowerToys\Keyboard Manager\default.json'
    if (Test-Path -LiteralPath $ptKbm) {
        try {
            $kbmLines = @(Get-Content -LiteralPath $ptKbm -Encoding UTF8 -ErrorAction Stop)
            $ptLabel = "KBM $($kbmLines.Count) lines"
            $cap = 200
            $showCount = [Math]::Min($kbmLines.Count, $cap)
            for ($i = 0; $i -lt $showCount; $i++) {
                Add-Line "  $($kbmLines[$i])"
            }
            if ($kbmLines.Count -gt $cap) {
                Add-Line "  ... (truncated, $($kbmLines.Count) total lines)"
            }
        } catch {
            Add-Line "  (unavailable: $($_.Exception.Message))"
        }
    } else {
        Add-Line '  (not found)'
    }
    Write-SectionStatus -Label 'Tweaks, fonts, fw, PowerToys' -Detail "$fontCount fonts $($S.Mid) $fwLabel $($S.Mid) $ptLabel" -Ok $true

    # 7. PORTABLE DIRS & COMMON DOTFILES
    Add-Section '7. PORTABLE DIRS & COMMON DOTFILES'
    Add-Line '--- Extra Portable Directories ---'
    foreach ($dir in @($ExtraDirs)) {
        if ([string]::IsNullOrWhiteSpace($dir)) { continue }
        Add-Line "  [$dir]"
        Write-FolderListing -Path $dir
    }

    Add-Line ''
    Add-Line '--- Common Dotfiles & Terminal Configs ---'
    $docsDir = [Environment]::GetFolderPath('MyDocuments')
    $defaultDocs = Join-Path $env:USERPROFILE 'Documents'
    $ps5Profiles = New-Object System.Collections.Generic.List[string]
    $ps7Profiles = New-Object System.Collections.Generic.List[string]
    $ps5Profiles.Add((Join-Path $docsDir 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'))
    $ps7Profiles.Add((Join-Path $docsDir 'PowerShell\Microsoft.PowerShell_profile.ps1'))
    if ($docsDir -ine $defaultDocs) {
        $ps5Profiles.Add((Join-Path $defaultDocs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'))
        $ps7Profiles.Add((Join-Path $defaultDocs 'PowerShell\Microsoft.PowerShell_profile.ps1'))
    }

    $configChecks = New-Object System.Collections.Generic.List[object]
    foreach ($p in $ps5Profiles) { $configChecks.Add(@{ Label = 'PowerShell 5.1 Profile'; Path = $p }) }
    foreach ($p in $ps7Profiles) { $configChecks.Add(@{ Label = 'PowerShell 7 Profile'; Path = $p }) }
    $configChecks.Add(@{ Label = '.bashrc'; Path = (Join-Path $env:USERPROFILE '.bashrc') })
    $configChecks.Add(@{ Label = '.bash_profile'; Path = (Join-Path $env:USERPROFILE '.bash_profile') })
    $configChecks.Add(@{ Label = '.gitconfig'; Path = (Join-Path $env:USERPROFILE '.gitconfig') })
    $configChecks.Add(@{ Label = '.gitignore_global'; Path = (Join-Path $env:USERPROFILE '.gitignore_global') })
    $configChecks.Add(@{ Label = 'Starship config'; Path = (Join-Path $env:USERPROFILE '.config\starship.toml') })
    $configChecks.Add(@{ Label = 'Windows Terminal Stable'; Path = (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json') })
    $configChecks.Add(@{ Label = 'Windows Terminal Preview'; Path = (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json') })

    $foundCfgCount = 0
    foreach ($c in $configChecks) {
        if (Test-Path -LiteralPath $c.Path) {
            $foundCfgCount++
            try {
                $fi = Get-Item -LiteralPath $c.Path -Force -ErrorAction Stop
                Add-Line "  [EXISTS]  $($c.Label): $($c.Path) ($($fi.Length) bytes, $($fi.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))"
            } catch {
                Add-Line "  [EXISTS]  $($c.Label): $($c.Path)"
            }
        } else {
            Add-Line "  [MISSING] $($c.Label): $($c.Path)"
        }
    }
    Write-SectionStatus -Label 'Portable dirs & dotfiles' -Detail "$foundCfgCount/$($configChecks.Count) configs found" -Ok $true

    # 8. GLOBAL CLIs, GIT CONFIG & VS CODE EXTENSIONS
    Add-Section '8. GLOBAL CLIs, GIT CONFIG & VS CODE EXTENSIONS'
    $cliTags = New-Object System.Collections.Generic.List[string]
    Add-Line '--- Git Global Config (redacted) ---'
    $gitCfg = Invoke-ToolCapture -CommandName 'git' -Arguments @('config', '--global', '--list')
    if (-not $gitCfg.Available) {
        Add-Line "  $($gitCfg.Reason)"
        $cliTags.Add('git:n/a')
    } elseif ($gitCfg.ExitCode -ne 0 -and $gitCfg.Lines.Count -eq 0) {
        Add-Line '  (none)'
        $cliTags.Add('git:0')
    } else {
        $gitLineCount = 0
        foreach ($line in $gitCfg.Lines) {
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            $gitLineCount++
            $kv = $line -split '=', 2
            if ($kv.Length -eq 2) {
                $safeVal = Protect-AuditValue -Key $kv[0] -Value $kv[1]
                Add-Line "  $($kv[0])=$safeVal"
            } else {
                Add-Line "  $(Protect-FreeText -Text $line)"
            }
        }
        $cliTags.Add("git:$gitLineCount")
    }

    Add-Line ''
    Add-Line '--- Git core.excludesfile (capped at 50 lines) ---'
    $gitExcl = Invoke-ToolCapture -CommandName 'git' -Arguments @('config', '--global', '--get', 'core.excludesfile')
    if (-not $gitExcl.Available) {
        Add-Line "  $($gitExcl.Reason)"
    } elseif ($gitExcl.ExitCode -ne 0 -or $gitExcl.Lines.Count -eq 0 -or [string]::IsNullOrWhiteSpace($gitExcl.Lines[0])) {
        Add-Line '  (not set)'
    } else {
        $exclRaw = $gitExcl.Lines[0].Trim()
        $exclPath = $exclRaw
        if ($exclPath -match '^~[\\/]') {
            $exclPath = Join-Path $env:USERPROFILE ($exclPath.Substring(2))
        } elseif ($exclPath -eq '~') {
            $exclPath = $env:USERPROFILE
        }
        $exclPath = $exclPath -replace '/', '\'
        Add-Line "  Path: $exclRaw"
        if (Test-Path -LiteralPath $exclPath) {
            try {
                $exclLines = @(Get-Content -LiteralPath $exclPath -Encoding UTF8 -ErrorAction Stop)
                $cap = 50
                $showCount = [Math]::Min($exclLines.Count, $cap)
                for ($i = 0; $i -lt $showCount; $i++) {
                    Add-Line "    $($exclLines[$i])"
                }
                if ($exclLines.Count -gt $cap) {
                    Add-Line "    ... (truncated, $($exclLines.Count) total lines)"
                }
            } catch {
                Add-Line "  (unavailable: $($_.Exception.Message))"
            }
        } else {
            Add-Line "  (file not found: $exclPath)"
        }
    }

    Add-Line ''
    Add-Line '--- Global npm Packages (npm list -g --depth=0) ---'
    $npmRes = Invoke-ToolCapture -CommandName 'npm' -Arguments @('list', '-g', '--depth=0')
    if (-not $npmRes.Available) {
        Add-Line "  $($npmRes.Reason)"
        $cliTags.Add('npm:n/a')
    } elseif ($npmRes.ExitCode -ne 0 -and $npmRes.Lines.Count -eq 0) {
        Add-Line "  (unavailable: npm exit $($npmRes.ExitCode))"
        $cliTags.Add('npm:n/a')
    } else {
        foreach ($line in $npmRes.Lines) {
            if (-not [string]::IsNullOrWhiteSpace($line)) { Add-Line "  $line" }
        }
        $cliTags.Add('npm:ok')
    }

    Add-Line ''
    Add-Line '--- Python Packages (python -m pip list --format=freeze) ---'
    $pyRes = Invoke-ToolCapture -CommandName 'python' -Arguments @('-m', 'pip', 'list', '--format=freeze')
    if (-not $pyRes.Available) {
        Add-Line "  $($pyRes.Reason)"
        $cliTags.Add('pip:n/a')
    } elseif ($pyRes.ExitCode -ne 0) {
        Add-Line '  (unavailable)'
        $cliTags.Add('pip:n/a')
    } else {
        $nonEmpty = @($pyRes.Lines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        if ($nonEmpty.Count -eq 0) {
            Add-Line '  (none)'
        } else {
            foreach ($line in $nonEmpty) { Add-Line "  $line" }
        }
        $cliTags.Add("pip:$($nonEmpty.Count)")
    }

    Add-Line ''
    Add-Line '--- VS Code Extensions (code --list-extensions) ---'
    $codeRes = Invoke-ToolCapture -CommandName 'code' -Arguments @('--list-extensions')
    if (-not $codeRes.Available) {
        Add-Line "  $($codeRes.Reason)"
        $cliTags.Add('code:n/a')
    } elseif ($codeRes.ExitCode -ne 0 -and $codeRes.Lines.Count -eq 0) {
        Add-Line '  (unavailable)'
        $cliTags.Add('code:n/a')
    } else {
        $extLines = @($codeRes.Lines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Sort-Object)
        if ($extLines.Count -eq 0) {
            Add-Line '  (none)'
        } else {
            foreach ($line in $extLines) { Add-Line "  $line" }
        }
        $cliTags.Add("code:$($extLines.Count)")
    }
    Write-SectionStatus -Label 'Git, npm, pip & VS Code' -Detail ($cliTags -join '  ') -Ok $true

    # Atomic write as UTF-8 without BOM (PS 5.1 safe Replace/Move)
    $outDir = Split-Path -Path $OutPath -Parent
    $outLeaf = Split-Path -Path $OutPath -Leaf
    if ($outDir) {
        if (-not (Test-Path -LiteralPath $outDir)) {
            New-Item -ItemType Directory -Path $outDir -Force | Out-Null
        }
        $resolvedOut = Join-Path (Resolve-Path -LiteralPath $outDir).Path $outLeaf
    } else {
        $resolvedOut = Join-Path (Get-Location).Path $outLeaf
    }

    $payload = $sb.ToString()
    $tmpPath = "$resolvedOut.tmp"
    try {
        [System.IO.File]::WriteAllText($tmpPath, $payload, $script:Utf8NoBom)
        if (Test-Path -LiteralPath $resolvedOut -PathType Leaf) {
            [System.IO.File]::Replace($tmpPath, $resolvedOut, [NullString]::Value)
        } else {
            [System.IO.File]::Move($tmpPath, $resolvedOut)
        }
    } catch {
        if (Test-Path -LiteralPath $tmpPath) {
            Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
        }
        throw
    }

    $sw.Stop()
    $outBytes = (Get-Item -LiteralPath $resolvedOut).Length
    $outLineCount = ($payload -split "`n").Count
    if ($payload.EndsWith("`n")) { $outLineCount-- }
    Show-SummaryBox -SavedPath $resolvedOut -SizeBytes $outBytes -LineCount $outLineCount -RedactedCount $script:RedactedCount -ElapsedSec $sw.Elapsed.TotalSeconds

    if (-not $NoReveal) {
        try {
            Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"{0}"' -f $resolvedOut) | Out-Null
        } catch {
            Write-Host ('  ' + (C $script:Pal.Amber "$($S.Dot) Could not open File Explorer: $($_.Exception.Message)"))
        }
    }
    $script:ExitCode = 0
    }
} catch {
    $script:ExitCode = 1
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Red "$($script:Sym.Cross) Audit failed: $($_.Exception.Message)"))
    Write-Host ''
} finally {
    if ($null -ne $origOutputEncoding) {
        try {
            [Console]::OutputEncoding = $origOutputEncoding
        } catch {
            # Ignore restore failure on non-console hosts
        }
    }
}
exit $script:ExitCode
