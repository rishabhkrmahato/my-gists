# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    party - Hardened local/Tailscale Copyparty launcher & health manager (PS 5.1+).
.DESCRIPTION
    Launches Copyparty strictly with -c party.conf (refusing bare wide-open execution),
    guards against duplicate instances, prints active Home LAN and Tailscale URLs in a
    TrueColor rounded-box UI, runs read-only health diagnostics (-Check), edits party.conf,
    updates copyparty.exe safely (size + PE MZ check), and rotates view/admin passwords
    without echoing secrets.
.PARAMETER Check
    Run a read-only health report (files, config, Wi-Fi profile, firewall, lid action,
    endpoints, running process, and optional OpenSSH/Task status) (alias: -c).
.PARAMETER Bg
    Start Copyparty silently in the background via the Copyparty_Server Scheduled Task
    (alias: -b).
.PARAMETER Stop
    Stop the Copyparty_Server task and terminate any copyparty.exe worker tree
    (alias: -s).
.PARAMETER Edit
    Open party.conf in Notepad++ (fallback: notepad.exe) (alias: -e).
.PARAMETER Update
    Stop-check and safely download latest copyparty.exe (>1 MB + PE MZ check) (alias: -u).
.PARAMETER Pass
    Rotate view: and admin: passwords in party.conf using masked input (alias: -p).
.PARAMETER Help
    Display the TrueColor command reference and cheat sheet (alias: -h).
.EXAMPLE
    party
.EXAMPLE
    party -Check
.EXAMPLE
    party -Bg
.EXAMPLE
    party -Stop
.EXAMPLE
    party -Edit
.EXAMPLE
    party -Update
.EXAMPLE
    party -Pass
#>
param(
    [Alias('c')]
    [switch]$Check,

    [Alias('b')]
    [switch]$Bg,

    [Alias('s')]
    [switch]$Stop,

    [Alias('e')]
    [switch]$Edit,

    [Alias('u')]
    [switch]$Update,

    [Alias('p')]
    [switch]$Pass,

    [Alias('h')]
    [switch]$Help,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs
)

$origOutEnc = $null
$origInEnc  = $null
$utf8NoBom  = New-Object System.Text.UTF8Encoding($false)
$utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)
$script:ExitCode = 0

try { $origOutEnc = [Console]::OutputEncoding } catch {}
try { $origInEnc  = [Console]::InputEncoding } catch {}
try { [Console]::OutputEncoding = $utf8NoBom } catch {}
try { [Console]::InputEncoding  = $utf8NoBom } catch {}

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

function Format-Bytes {
    param([long]$Bytes)
    if ($Bytes -lt 1024) { return "$Bytes B" }
    if ($Bytes -lt 1048576) { return ('{0:N1} KB' -f ($Bytes / 1024)) }
    return ('{0:N2} MB' -f ($Bytes / 1048576))
}

function Write-BoxHeader {
    param(
        [string]$Title,
        [string]$BorderStyle = $script:Pal.Cyan,
        [int]$Width = 74
    )
    $S = $script:Sym
    $horiz = [string]::new($S.H, $Width)
    $lineText = "  $Title"
    if ($lineText.Length -lt $Width) {
        $lineText = $lineText.PadRight($Width)
    } elseif ($lineText.Length -gt $Width) {
        $lineText = $lineText.Substring(0, $Width)
    }
    Write-Host ''
    Write-Host (C $BorderStyle "  $($S.TL)$horiz$($S.TR)")
    Write-Host ((C $BorderStyle "  $($S.V)") + (C $script:Pal.Bold $lineText) + (C $BorderStyle $S.V))
    Write-Host (C $BorderStyle "  $($S.BL)$horiz$($S.BR)")
    Write-Host ''
}

function Write-Err {
    param([string]$Message)
    [Console]::Error.WriteLine((C $script:Pal.Red "  $($script:Sym.Cross) ERROR: ") + $Message)
}

function Write-StatusRow {
    param(
        [string]$Glyph,
        [string]$GlyphStyle,
        [string]$Label,
        [string]$Value,
        [string]$ValueStyle = '',
        [int]$LabelWidth = 13
    )
    $g = C $GlyphStyle $Glyph
    $l = C $script:Pal.Muted $Label.PadRight($LabelWidth)
    $v = if ($ValueStyle) { C $ValueStyle $Value } else { $Value }
    Write-Host "    $g  $l $v"
}

$PartyDir = if ([string]::IsNullOrWhiteSpace($env:PARTY_DIR)) {
    'C:\Tools\copyparty'
} else {
    $env:PARTY_DIR.Trim().Trim('"')
}
$ExePath  = Join-Path $PartyDir 'copyparty.exe'
$ConfPath = Join-Path $PartyDir 'party.conf'

$script:SectionHeaderRegex = '^\s*\[([^\]]+)\]\s*(?:#.*)?$'

function Show-HelpCheatSheet {
    $S = $script:Sym
    Write-BoxHeader -Title "PARTY  $($S.Mid)  Command Reference & Cheat Sheet" -BorderStyle $script:Pal.Cyan -Width 74

    Write-Host ('  ' + (C $script:Pal.Bold 'USAGE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party                          '), 'Launch server with party.conf (LAN + Tailscale)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party -Check                   '), 'Run read-only health report (alias: -c)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party -<Mode>                  '), 'Run a single management mode below')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'MODES'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green  '-Check   (-c)  '), 'Check files, config, Wi-Fi, firewall, lid, PID')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green  '-Bg      (-b)  '), 'Start silently via Copyparty_Server task')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Red    '-Stop    (-s)  '), 'Stop Copyparty_Server task and worker tree')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-Edit    (-e)  '), 'Open party.conf in Notepad++ (fallback: notepad)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber  '-Update  (-u)  '), 'Update copyparty.exe (>1 MB + PE MZ header check)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber  '-Pass    (-p)  '), 'Rotate view:/admin: passwords (masked, 3 tries)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted  '-Help    (-h)  '), 'Show this reference (also --help, /?, -?, /h)')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'ENVIRONMENT'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet 'PARTY_DIR      '), 'Install dir override (default: C:\Tools\copyparty)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted  'Active dir     '), (C $script:Pal.Muted $PartyDir))
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party          '), (C $script:Pal.Muted '# Launch safely (refuses bare wide-open .exe)'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party -c       '), (C $script:Pal.Muted '# Inspect config, firewall, Wi-Fi, lid & remote'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party -b       '), (C $script:Pal.Muted '# Start silently via Scheduled Task'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party -s       '), (C $script:Pal.Muted '# Stop background task and child workers'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party -p       '), (C $script:Pal.Muted '# Rotate view and admin passwords cleanly'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'party -u       '), (C $script:Pal.Muted '# Stop first, then safely update copyparty.exe'))
    Write-Host ''
}

function Read-PartyConfigInfo {
    param([string]$Path)
    $info = [PSCustomObject]@{
        Exists              = $false
        ValidUtf8           = $false
        Port                = 3923
        PortExplicit        = $false
        ViewCount           = 0
        AdminCount          = 0
        HasPlaceholder      = $false
        PlaceholderAccounts = @()
        Error               = $null
    }

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $info
    }
    $info.Exists = $true

    try {
        $rawBytes = [System.IO.File]::ReadAllBytes($Path)
        $offset = if ($rawBytes.Length -ge 3 -and $rawBytes[0] -eq 0xEF -and $rawBytes[1] -eq 0xBB -and $rawBytes[2] -eq 0xBF) { 3 } else { 0 }
        try {
            $rawText = $utf8Strict.GetString($rawBytes, $offset, $rawBytes.Length - $offset)
            $info.ValidUtf8 = $true
        } catch {
            $info.ValidUtf8 = $false
            $info.Error = 'File is not valid UTF-8.'
            return $info
        }
        $rawText = $rawText.TrimStart([char]0xFEFF)
        $lines = ($rawText -replace "`r`n|`r", "`n").Split([char]"`n")

        $section = 'global'
        $placeholders = @()
        foreach ($line in $lines) {
            if ($line -match $script:SectionHeaderRegex) {
                $section = $Matches[1].Trim().ToLowerInvariant()
                continue
            }
            if ($section -eq 'global' -and -not $info.PortExplicit -and $line -match '^\s*p:\s*(\d+)') {
                $parsed = 0
                if ([int]::TryParse($Matches[1], [ref]$parsed) -and $parsed -ge 1 -and $parsed -le 65535) {
                    $info.Port = $parsed
                    $info.PortExplicit = $true
                }
            } elseif ($section -eq 'accounts') {
                if ($line -match '^[ \t]*view[ \t]*:[ \t]*(.*)$') {
                    $info.ViewCount++
                    $val = $Matches[1].Trim()
                    if ($val -match '^CHANGE_ME') {
                        $placeholders += 'view'
                    }
                    $val = $null
                } elseif ($line -match '^[ \t]*admin[ \t]*:[ \t]*(.*)$') {
                    $info.AdminCount++
                    $val = $Matches[1].Trim()
                    if ($val -match '^CHANGE_ME') {
                        $placeholders += 'admin'
                    }
                    $val = $null
                }
            }
        }
        $info.PlaceholderAccounts = $placeholders
        $info.HasPlaceholder = ($placeholders.Count -gt 0)
    } catch {
        $info.Error = $_.Exception.Message
    }
    return $info
}

function Test-ExcludedIPv4 {
    param([string]$Ip)
    if ([string]::IsNullOrWhiteSpace($Ip)) { return $true }
    if ($Ip -match '^(127|169\.254|0)\.') { return $true }
    if ($Ip -match '^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.') { return $true }
    return $false
}

function Get-LanInfo {
    $virtualPattern = 'Tailscale|ZeroTier|WireGuard|vEthernet|WSL|Hyper-V|VMware|VirtualBox|VBox|Loopback|Bluetooth|TAP|TUN|WAN Miniport|Virtual|Npcap|Docker|NordLynx|Proton|Mullvad'
    try {
        $adapters = @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object {
            $_.Status -eq 'Up' -and
            -not $_.Virtual -and
            $_.Name -notmatch $virtualPattern -and
            $_.InterfaceDescription -notmatch $virtualPattern
        })
        if ($adapters.Count -eq 0) { return $null }

        $gwIndices = @{}
        try {
            $routes = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue)
            foreach ($r in $routes) {
                $gwIndices[$r.InterfaceIndex] = $true
            }
        } catch {}

        $candidates = @()
        foreach ($nic in $adapters) {
            $ifMetric = 9999
            try {
                $ipIf = Get-NetIPInterface -AddressFamily IPv4 -InterfaceIndex $nic.ifIndex -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($null -ne $ipIf -and $null -ne $ipIf.InterfaceMetric) {
                    $ifMetric = [int]$ipIf.InterfaceMetric
                }
            } catch {}

            $addrs = @(Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $nic.ifIndex -ErrorAction SilentlyContinue |
                Where-Object { -not (Test-ExcludedIPv4 -Ip $_.IPAddress) -and $_.AddressState -eq 'Preferred' })
            foreach ($a in $addrs) {
                $isPrivate = ($a.IPAddress -match '^(192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)')
                $hasGw     = $gwIndices.ContainsKey($nic.ifIndex)
                $isLanNic  = ($nic.Name -match 'Wi-?Fi|Wireless|WLAN|Ethernet') -or ($nic.InterfaceDescription -match 'Wi-?Fi|Wireless|WLAN|Ethernet|802\.11')
                $rank = 0
                if ($hasGw) { $rank += 4 }
                if ($isPrivate) { $rank += 2 }
                if ($isLanNic) { $rank += 1 }
                $candidates += [PSCustomObject]@{
                    Ip             = $a.IPAddress
                    AdapterName    = $nic.Name
                    InterfaceIndex = $nic.ifIndex
                    Rank           = $rank
                    Metric         = $ifMetric
                }
            }
        }

        if ($candidates.Count -gt 0) {
            $best = $candidates |
                Sort-Object @{ Expression = 'Rank'; Descending = $true }, @{ Expression = 'Metric'; Descending = $false } |
                Select-Object -First 1

            $category = $null
            $netName  = $null
            try {
                $prof = Get-NetConnectionProfile -InterfaceIndex $best.InterfaceIndex -ErrorAction SilentlyContinue | Select-Object -First 1
                if ($null -ne $prof) {
                    $category = "$($prof.NetworkCategory)"
                    $netName  = "$($prof.Name)"
                }
            } catch {}

            return [PSCustomObject]@{
                Ip              = $best.Ip
                AdapterName     = $best.AdapterName
                InterfaceIndex  = $best.InterfaceIndex
                NetworkCategory = $category
                NetworkName     = $netName
            }
        }
    } catch {}
    return $null
}

function Get-TailscaleIPv4 {
    $tsExe = $null
    $cmdTs = Get-Command 'tailscale.exe' -ErrorAction SilentlyContinue
    if (-not $cmdTs) { $cmdTs = Get-Command 'tailscale' -ErrorAction SilentlyContinue }
    if ($cmdTs) {
        $tsExe = $cmdTs.Source
    } else {
        $candidates = @()
        if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles 'Tailscale\tailscale.exe') }
        $pf86 = ${env:ProgramFiles(x86)}
        if ($pf86) { $candidates += (Join-Path $pf86 'Tailscale\tailscale.exe') }
        foreach ($cand in $candidates) {
            if (Test-Path -LiteralPath $cand -PathType Leaf) {
                $tsExe = $cand
                break
            }
        }
    }
    if (-not $tsExe) {
        return [PSCustomObject]@{ Installed = $false; Ip = $null }
    }
    try {
        $out = & $tsExe ip -4 2>$null
        if ($LASTEXITCODE -eq 0 -and $out) {
            foreach ($line in @($out)) {
                $ip = "$line".Trim()
                $parsedIp = $null
                if ($ip -match '^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.\d{1,3}\.\d{1,3}$' -and
                    [System.Net.IPAddress]::TryParse($ip, [ref]$parsedIp)) {
                    return [PSCustomObject]@{ Installed = $true; Ip = $ip }
                }
            }
        }
    } catch {}
    return [PSCustomObject]@{ Installed = $true; Ip = $null }
}

function Get-LidActionStatus {
    $map = @{ 0 = 'Do Nothing'; 1 = 'Sleep'; 2 = 'Hibernate'; 3 = 'Shut Down' }
    $result = [PSCustomObject]@{
        Available = $false
        AcIndex   = $null
        DcIndex   = $null
        AcLabel   = $null
        DcLabel   = $null
    }
    try {
        $out = & powercfg.exe /qh SCHEME_CURRENT SUB_BUTTONS LIDACTION 2>$null
        if ($LASTEXITCODE -ne 0 -or -not $out) {
            $out = & powercfg.exe /query SCHEME_CURRENT SUB_BUTTONS LIDACTION 2>$null
        }
        if ($LASTEXITCODE -ne 0 -or -not $out) { return $result }
        foreach ($line in @($out)) {
            if ($line -match 'Current AC Power Setting Index:\s*0x([0-9a-fA-F]+)') {
                $val = [Convert]::ToInt32($Matches[1], 16)
                $result.AcIndex = $val
                $result.AcLabel = if ($map.ContainsKey($val)) { $map[$val] } else { "Unknown (0x$($Matches[1]))" }
            } elseif ($line -match 'Current DC Power Setting Index:\s*0x([0-9a-fA-F]+)') {
                $val = [Convert]::ToInt32($Matches[1], 16)
                $result.DcIndex = $val
                $result.DcLabel = if ($map.ContainsKey($val)) { $map[$val] } else { "Unknown (0x$($Matches[1]))" }
            }
        }
        $result.Available = ($null -ne $result.AcIndex -or $null -ne $result.DcIndex)
    } catch {}
    return $result
}

function Get-FirewallStatus {
    param([int]$Port)
    $seen = @{}
    $matched = @()
    $appOk = $false
    $portOk = $false
    $lastErr = $null

    try {
        $appFilters = @(Get-NetFirewallApplicationFilter -Program '*copyparty.exe' -ErrorAction Stop)
        $appOk = $true
        foreach ($af in $appFilters) {
            $rules = @(Get-NetFirewallRule -AssociatedNetFirewallApplicationFilter $af -ErrorAction SilentlyContinue)
            foreach ($r in $rules) {
                if (-not $seen.ContainsKey($r.Name)) {
                    $seen[$r.Name] = $true
                    $matched += $r
                }
            }
        }
    } catch {
        $lastErr = $_.Exception.Message
    }

    try {
        $portStr = "$Port"
        $portFilters = @(Get-NetFirewallPortFilter -Protocol TCP -ErrorAction Stop | Where-Object { $_.LocalPort -eq $portStr })
        $portOk = $true
        foreach ($pf in $portFilters) {
            $rules = @(Get-NetFirewallRule -AssociatedNetFirewallPortFilter $pf -ErrorAction SilentlyContinue)
            foreach ($r in $rules) {
                if (-not $seen.ContainsKey($r.Name)) {
                    $seen[$r.Name] = $true
                    $matched += $r
                }
            }
        }
    } catch {
        if (-not $lastErr) { $lastErr = $_.Exception.Message }
    }

    if (-not $appOk -and -not $portOk) {
        return [PSCustomObject]@{
            Available      = $false
            PortLimited    = $false
            AllowCount     = 0
            RuleNames      = @()
            IncludesPublic = $false
            Error          = $lastErr
        }
    }

    $allowRules = @($matched | Where-Object {
        "$($_.Direction)" -eq 'Inbound' -and
        "$($_.Enabled)" -eq 'True' -and
        "$($_.Action)" -eq 'Allow' -and
        "$($_.Profile)" -match 'Private|Any'
    })

    return [PSCustomObject]@{
        Available      = $true
        PortLimited    = (-not $portOk)
        AllowCount     = $allowRules.Count
        RuleNames      = @($allowRules | ForEach-Object { "$($_.DisplayName)" } | Select-Object -Unique)
        IncludesPublic = (@($allowRules | Where-Object { "$($_.Profile)" -match 'Public|Any' }).Count -gt 0)
        Error          = $lastErr
    }
}

function Get-SshdStatus {
    $svc = Get-Service -Name 'sshd' -ErrorAction SilentlyContinue
    if ($null -eq $svc) {
        return 'Not installed'
    }
    return "$($svc.Status)"
}

function Get-ScheduledTaskStatus {
    param([string]$TaskName = 'Copyparty_Server')
    try {
        $out = & schtasks.exe /query /tn $TaskName /fo CSV /nh 2>$null
        if ($LASTEXITCODE -ne 0) {
            return [PSCustomObject]@{ Exists = $false; Status = 'Not registered' }
        }
        $line = @($out) | Where-Object { -not [string]::IsNullOrWhiteSpace("$_") -and ("$_".TrimStart()).StartsWith('"') } | Select-Object -First 1
        if ($line) {
            $row = $line | ConvertFrom-Csv -Header 'TaskName', 'NextRunTime', 'Status' | Select-Object -First 1
            $st = if ($null -ne $row -and -not [string]::IsNullOrWhiteSpace("$($row.Status)")) { "$($row.Status)".Trim() } else { 'Ready' }
            return [PSCustomObject]@{ Exists = $true; Status = $st }
        }
        return [PSCustomObject]@{ Exists = $true; Status = 'Ready' }
    } catch {
        return [PSCustomObject]@{ Exists = $false; Status = 'Not registered' }
    }
}

function Test-TcpPort {
    param(
        [string]$TargetHost = '127.0.0.1',
        [int]$Port = 3923,
        [int]$TimeoutMs = 400
    )
    $client = $null
    $ar = $null
    try {
        $client = New-Object System.Net.Sockets.TcpClient
        $ar = $client.BeginConnect($TargetHost, $Port, $null, $null)
        if (-not $ar.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            return $false
        }
        $client.EndConnect($ar)
        return $client.Connected
    } catch {
        return $false
    } finally {
        if ($null -ne $ar -and $null -ne $ar.AsyncWaitHandle) {
            try { $ar.AsyncWaitHandle.Close() } catch {}
        }
        if ($null -ne $client) {
            try { $client.Close() } catch {}
            try { $client.Dispose() } catch {}
        }
    }
}

function Write-EndpointRows {
    param(
        $Lan,
        $Ts,
        [int]$Port,
        [string]$LanStyle = $script:Pal.Cyan
    )
    $S = $script:Sym
    if ($null -ne $Lan -and $Lan.Ip) {
        Write-StatusRow -Glyph $S.Arrow -GlyphStyle $LanStyle -Label 'Home LAN' -Value "http://$($Lan.Ip):$Port/" -ValueStyle $LanStyle
    } else {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Home LAN' -Value '(none detected)' -ValueStyle $script:Pal.Amber
    }
    if ($Ts.Installed) {
        if ($Ts.Ip) {
            Write-StatusRow -Glyph $S.Arrow -GlyphStyle $script:Pal.Violet -Label 'Tailscale' -Value "http://$($Ts.Ip):$Port/" -ValueStyle $script:Pal.Violet
        } else {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Tailscale' -Value '(offline)' -ValueStyle $script:Pal.Muted
        }
    }
}

function Invoke-Check {
    $S = $script:Sym
    Write-BoxHeader -Title "PARTY  $($S.Mid)  Health Check (Read-Only)" -BorderStyle $script:Pal.Cyan -Width 74

    $cfg = Read-PartyConfigInfo -Path $ConfPath
    $port = $cfg.Port

    Write-Host ('  ' + (C $script:Pal.Bold 'FILES & CONFIG'))
    if (Test-Path -LiteralPath $ExePath -PathType Leaf) {
        $exeInfo = Get-Item -LiteralPath $ExePath
        $exeSize = Format-Bytes -Bytes $exeInfo.Length
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Binary' -Value "$ExePath ($exeSize)"
    } else {
        Write-StatusRow -Glyph $S.Cross -GlyphStyle $script:Pal.Red -Label 'Binary' -Value "Missing: $ExePath" -ValueStyle $script:Pal.Red
    }

    if (-not $cfg.Exists) {
        Write-StatusRow -Glyph $S.Cross -GlyphStyle $script:Pal.Red -Label 'Config' -Value "Missing: $ConfPath" -ValueStyle $script:Pal.Red
    } elseif (-not $cfg.ValidUtf8) {
        Write-StatusRow -Glyph $S.Cross -GlyphStyle $script:Pal.Red -Label 'Config' -Value "$ConfPath (invalid UTF-8)" -ValueStyle $script:Pal.Red
    } else {
        $portNote = if ($cfg.PortExplicit) { "port $port" } else { "port $port (default)" }
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Config' -Value "$ConfPath (UTF-8, $portNote)"
    }

    if ($cfg.Exists -and $cfg.ValidUtf8) {
        if ($cfg.ViewCount -eq 1 -and $cfg.AdminCount -eq 1) {
            Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Accounts' -Value 'view: and admin: present under [accounts]'
        } else {
            Write-StatusRow -Glyph $S.Cross -GlyphStyle $script:Pal.Red -Label 'Accounts' -Value "Expected 1 view + 1 admin (found view=$($cfg.ViewCount), admin=$($cfg.AdminCount))" -ValueStyle $script:Pal.Red
        }
        if ($cfg.HasPlaceholder) {
            $names = $cfg.PlaceholderAccounts -join ', '
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Passwords' -Value "CHANGE_ME placeholder on [$names] $($S.Em) run 'party -Pass'" -ValueStyle $script:Pal.Amber
        } else {
            Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Passwords' -Value 'No CHANGE_ME placeholders detected'
        }
    }

    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'NETWORK & FIREWALL'))
    $lan = Get-LanInfo
    if ($null -eq $lan) {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Wi-Fi/LAN' -Value 'No active physical LAN adapter detected' -ValueStyle $script:Pal.Amber
    } elseif ($lan.NetworkCategory -eq 'Private') {
        $labelText = if ($lan.NetworkName) { "Private ($($lan.AdapterName) / $($lan.NetworkName))" } else { "Private ($($lan.AdapterName))" }
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Wi-Fi Profile' -Value $labelText
    } elseif ($lan.NetworkCategory -eq 'Public') {
        $labelText = if ($lan.NetworkName) { "Public ($($lan.AdapterName) / $($lan.NetworkName)) $($S.Em) LAN blocked/unsafe" } else { "Public ($($lan.AdapterName)) $($S.Em) LAN blocked/unsafe" }
        Write-StatusRow -Glyph $S.Cross -GlyphStyle $script:Pal.Red -Label 'Wi-Fi Profile' -Value $labelText -ValueStyle $script:Pal.Red
    } else {
        $catText = if ($lan.NetworkCategory) { $lan.NetworkCategory } else { 'unknown' }
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Wi-Fi Profile' -Value "$catText ($($lan.AdapterName))" -ValueStyle $script:Pal.Amber
    }

    $fw = Get-FirewallStatus -Port $port
    if (-not $fw.Available) {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Firewall' -Value "Query unavailable ($($fw.Error))" -ValueStyle $script:Pal.Muted
    } elseif ($fw.AllowCount -gt 0) {
        $ruleSummary = ($fw.RuleNames | Select-Object -First 2) -join ', '
        if ($fw.RuleNames.Count -gt 2) { $ruleSummary += " (+$($fw.RuleNames.Count - 2) more)" }
        if ($fw.IncludesPublic) {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Firewall' -Value "Allow rule(s) active, includes Public/Any ($ruleSummary)" -ValueStyle $script:Pal.Amber
        } else {
            Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Firewall' -Value "Inbound Allow on Private ($ruleSummary)"
        }
    } else {
        if ($fw.PortLimited) {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Firewall' -Value "No app rule for copyparty.exe (TCP $port port-filter check needs admin)" -ValueStyle $script:Pal.Amber
        } else {
            Write-StatusRow -Glyph $S.Cross -GlyphStyle $script:Pal.Red -Label 'Firewall' -Value "No enabled Inbound Allow rule found for copyparty.exe or TCP $port" -ValueStyle $script:Pal.Red
        }
    }

    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'LID-CLOSED POWER'))
    $lid = Get-LidActionStatus
    if (-not $lid.Available) {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Lid Action' -Value 'powercfg query unavailable' -ValueStyle $script:Pal.Muted
    } else {
        if ($lid.AcIndex -eq 0) {
            Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'AC (Plugged)' -Value "$($lid.AcLabel) (0x0)"
        } elseif ($null -ne $lid.AcIndex) {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'AC (Plugged)' -Value "$($lid.AcLabel) (0x$($lid.AcIndex.ToString('x'))) $($S.Em) lid close will interrupt server" -ValueStyle $script:Pal.Amber
        }
        if ($lid.DcIndex -eq 1) {
            Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'DC (Battery)' -Value "$($lid.DcLabel) (0x1)"
        } elseif ($null -ne $lid.DcIndex) {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'DC (Battery)' -Value "$($lid.DcLabel) (0x$($lid.DcIndex.ToString('x')))" -ValueStyle $script:Pal.Muted
        }
    }

    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'ENDPOINTS & PROCESS'))
    if ($null -ne $lan -and $lan.Ip) {
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Home LAN' -Value "http://$($lan.Ip):$port/" -ValueStyle $script:Pal.Cyan
    } else {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Home LAN' -Value '(none detected)' -ValueStyle $script:Pal.Amber
    }

    $ts = Get-TailscaleIPv4
    if ($ts.Installed) {
        if ($ts.Ip) {
            Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Tailscale' -Value "http://$($ts.Ip):$port/" -ValueStyle $script:Pal.Violet
        } else {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Tailscale' -Value '(offline)' -ValueStyle $script:Pal.Muted
        }
    } else {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Tailscale' -Value '(not installed)' -ValueStyle $script:Pal.Muted
    }

    $running = @(Get-Process -Name 'copyparty' -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        $pids = ($running | ForEach-Object { $_.Id }) -join ', '
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Process' -Value "Running (PID: $pids)" -ValueStyle $script:Pal.Green
    } else {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Process' -Value 'Stopped' -ValueStyle $script:Pal.Muted
    }

    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'REMOTE MODE (OPTIONAL)'))
    $sshdState = Get-SshdStatus
    if ($sshdState -eq 'Running') {
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'OpenSSH (sshd)' -Value 'Running' -ValueStyle $script:Pal.Green -LabelWidth 24
    } elseif ($sshdState -eq 'Stopped') {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'OpenSSH (sshd)' -Value 'Stopped' -ValueStyle $script:Pal.Amber -LabelWidth 24
    } else {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'OpenSSH (sshd)' -Value $sshdState -ValueStyle $script:Pal.Muted -LabelWidth 24
    }

    $taskInfo = Get-ScheduledTaskStatus -TaskName 'Copyparty_Server'
    if (-not $taskInfo.Exists) {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Task (Copyparty_Server)' -Value 'Not registered' -ValueStyle $script:Pal.Muted -LabelWidth 24
    } elseif ($taskInfo.Status -eq 'Ready' -or $taskInfo.Status -eq 'Running') {
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Task (Copyparty_Server)' -Value $taskInfo.Status -ValueStyle $script:Pal.Green -LabelWidth 24
    } else {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Task (Copyparty_Server)' -Value $taskInfo.Status -ValueStyle $script:Pal.Amber -LabelWidth 24
    }

    Write-Host ''
    return 0
}

function Invoke-Bg {
    $S = $script:Sym
    $hasExe  = Test-Path -LiteralPath $ExePath -PathType Leaf
    $hasConf = Test-Path -LiteralPath $ConfPath -PathType Leaf

    if (-not $hasExe -or -not $hasConf) {
        $missing = @()
        if (-not $hasExe)  { $missing += $ExePath }
        if (-not $hasConf) { $missing += $ConfPath }
        Write-Host ''
        Write-Err ('Missing required file(s): ' + ($missing -join ', '))
        Write-Host (C $script:Pal.Amber '  Complete Step 1-2 & Step 7 in my-gists\guides\home-cloud-copyparty.md before using -Bg.')
        Write-Host ''
        return 1
    }

    $taskInfo = Get-ScheduledTaskStatus -TaskName 'Copyparty_Server'
    if (-not $taskInfo.Exists) {
        Write-Host ''
        Write-Err "Scheduled Task 'Copyparty_Server' is not registered."
        Write-Host (C $script:Pal.Amber '  Register it using Step 7.2 of my-gists\guides\home-cloud-copyparty.md, then retry party -Bg.')
        Write-Host ''
        return 1
    }

    $cfg  = Read-PartyConfigInfo -Path $ConfPath
    $port = $cfg.Port
    $lan  = Get-LanInfo
    $ts   = Get-TailscaleIPv4

    $running = @(Get-Process -Name 'copyparty' -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        $pids = ($running | ForEach-Object { $_.Id }) -join ', '
        Write-BoxHeader -Title "PARTY  $($S.Mid)  Already Running" -BorderStyle $script:Pal.Amber -Width 74
        Write-StatusRow -Glyph $S.Dot -GlyphStyle $script:Pal.Amber -Label 'Process' -Value "PID $pids (skipping duplicate start)" -ValueStyle $script:Pal.Amber
        Write-EndpointRows -Lan $lan -Ts $ts -Port $port -LanStyle $script:Pal.Cyan
        Write-Host ''
        Write-Host ('  ' + (C $script:Pal.Muted "Run 'party -Stop' to stop or 'party -Check' for health status."))
        Write-Host ''
        return 0
    }

    $runOut = & schtasks.exe /run /tn 'Copyparty_Server' 2>&1
    if ($LASTEXITCODE -ne 0) {
        $detail = (@($runOut) | ForEach-Object { "$_" }) -join ' '
        Write-Host ''
        Write-Err "Failed to start Scheduled Task 'Copyparty_Server' (exit $LASTEXITCODE): $detail"
        Write-Host (C $script:Pal.Amber '  Verify task permissions in Step 7.2 of my-gists\guides\home-cloud-copyparty.md.')
        Write-Host ''
        return 1
    }

    $ready = $false
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt 6000) {
        if (Test-TcpPort -TargetHost '127.0.0.1' -Port $port -TimeoutMs 400) {
            $ready = $true
            break
        }
        Start-Sleep -Milliseconds 250
    }
    $sw.Stop()

    $after = @(Get-Process -Name 'copyparty' -ErrorAction SilentlyContinue)
    $pidText = if ($after.Count -gt 0) { "PID " + (($after | ForEach-Object { $_.Id }) -join ', ') } else { 'no process detected' }

    if ($ready) {
        Write-BoxHeader -Title "PARTY  $($S.Mid)  Running in Background" -BorderStyle $script:Pal.Green -Width 74
        Write-StatusRow -Glyph $S.Check -GlyphStyle $script:Pal.Green -Label 'Process' -Value "$pidText (via Copyparty_Server)" -ValueStyle $script:Pal.Green
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Port' -Value "$port" -ValueStyle $script:Pal.Muted
        Write-EndpointRows -Lan $lan -Ts $ts -Port $port -LanStyle $script:Pal.Green
        Write-StatusRow -Glyph $S.Dot -GlyphStyle $script:Pal.Muted -Label 'Stop' -Value "Run 'party -Stop'" -ValueStyle $script:Pal.Muted

        $warnings = @()
        if ($null -ne $lan -and $lan.NetworkCategory -eq 'Public') {
            $warnings += "Active Wi-Fi profile is 'Public' ($($lan.AdapterName)) $($S.Em) Windows Firewall may block LAN access."
        }
        if ($cfg.HasPlaceholder) {
            $names = $cfg.PlaceholderAccounts -join ', '
            $warnings += "Placeholder CHANGE_ME password detected on [$names] $($S.Em) run 'party -Pass' to rotate."
        }
        if ($warnings.Count -gt 0) {
            Write-Host ''
            foreach ($w in $warnings) {
                Write-Host ('  ' + (C $script:Pal.Amber "$($S.Mid) WARNING: $w"))
            }
        }
        Write-Host ''
        return 0
    }

    Write-BoxHeader -Title "PARTY  $($S.Mid)  Started (Port Not Ready)" -BorderStyle $script:Pal.Amber -Width 74
    Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Process' -Value $pidText -ValueStyle $script:Pal.Amber
    Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Probe' -Value "127.0.0.1:$port did not respond within 6s" -ValueStyle $script:Pal.Amber
    Write-EndpointRows -Lan $lan -Ts $ts -Port $port -LanStyle $script:Pal.Cyan
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Amber "Run 'party -Check' or inspect Task Scheduler -> Copyparty_Server History."))
    Write-Host ''
    return 1
}

function Invoke-Stop {
    $S = $script:Sym
    $runningBefore = @(Get-Process -Name 'copyparty' -ErrorAction SilentlyContinue)
    $taskInfo = Get-ScheduledTaskStatus -TaskName 'Copyparty_Server'
    $taskWasRunning = ($taskInfo.Exists -and $taskInfo.Status -eq 'Running')

    if ($taskInfo.Exists) {
        & schtasks.exe /end /tn 'Copyparty_Server' 2>$null | Out-Null
    }
    & taskkill.exe /F /T /IM 'copyparty.exe' 2>$null | Out-Null

    $remaining = @()
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    do {
        $remaining = @(Get-Process -Name 'copyparty' -ErrorAction SilentlyContinue)
        if ($remaining.Count -eq 0) { break }
        Start-Sleep -Milliseconds 150
    } while ($sw.ElapsedMilliseconds -lt 2000)
    $sw.Stop()

    if ($remaining.Count -gt 0) {
        $pids = ($remaining | ForEach-Object { $_.Id }) -join ', '
        Write-Err "copyparty is still running (PID: $pids). If started elevated, stop it from an Admin shell."
        return 1
    }

    if ($runningBefore.Count -eq 0 -and -not $taskWasRunning) {
        Write-Host (C $script:Pal.Muted "  $($S.Dot) Copyparty is already stopped.")
        return 0
    }

    if ($runningBefore.Count -gt 0) {
        $pids = ($runningBefore | ForEach-Object { $_.Id }) -join ', '
        $note = if ($taskInfo.Exists) { " (task Copyparty_Server ended; PID $pids cleared)" } else { " (PID $pids cleared)" }
        Write-Host (C $script:Pal.Green "  $($S.Check) Stopped Copyparty$note.")
    } else {
        Write-Host (C $script:Pal.Green "  $($S.Check) Ended Copyparty_Server task (no copyparty processes remain).")
    }
    return 0
}

function Invoke-Launch {
    $S = $script:Sym
    $hasExe  = Test-Path -LiteralPath $ExePath -PathType Leaf
    $hasConf = Test-Path -LiteralPath $ConfPath -PathType Leaf

    if (-not $hasExe -or -not $hasConf) {
        $missing = @()
        if (-not $hasExe)  { $missing += $ExePath }
        if (-not $hasConf) { $missing += $ConfPath }
        Write-Host ''
        Write-Err ('Missing required file(s): ' + ($missing -join ', '))
        Write-Host (C $script:Pal.Red '  Refusing to launch. NEVER run bare copyparty.exe without -c party.conf')
        Write-Host (C $script:Pal.Amber '  (it starts wide-open with anonymous access). Set PARTY_DIR if installed elsewhere.')
        Write-Host ''
        return 1
    }

    $cfg  = Read-PartyConfigInfo -Path $ConfPath
    $port = $cfg.Port
    $lan  = Get-LanInfo
    $ts   = Get-TailscaleIPv4

    $running = @(Get-Process -Name 'copyparty' -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        $pids = ($running | ForEach-Object { $_.Id }) -join ', '
        Write-BoxHeader -Title "PARTY  $($S.Mid)  Already Running" -BorderStyle $script:Pal.Amber -Width 74
        Write-StatusRow -Glyph $S.Dot -GlyphStyle $script:Pal.Amber -Label 'Process' -Value "PID $pids (skipping duplicate launch)" -ValueStyle $script:Pal.Amber
        if ($null -ne $lan -and $lan.Ip) {
            Write-StatusRow -Glyph $S.Arrow -GlyphStyle $script:Pal.Cyan -Label 'Home LAN' -Value "http://$($lan.Ip):$port/" -ValueStyle $script:Pal.Cyan
        } else {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Home LAN' -Value '(none detected)' -ValueStyle $script:Pal.Muted
        }
        if ($ts.Installed) {
            if ($ts.Ip) {
                Write-StatusRow -Glyph $S.Arrow -GlyphStyle $script:Pal.Violet -Label 'Tailscale' -Value "http://$($ts.Ip):$port/" -ValueStyle $script:Pal.Violet
            } else {
                Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Tailscale' -Value '(offline)' -ValueStyle $script:Pal.Muted
            }
        }
        Write-Host ''
        Write-Host ('  ' + (C $script:Pal.Muted "Use the existing server window (Ctrl+C there to stop) or run 'party -Check'."))
        Write-Host ''
        return 0
    }

    Write-BoxHeader -Title "PARTY  $($S.Mid)  Copyparty Home Cloud" -BorderStyle $script:Pal.Cyan -Width 74
    Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Config' -Value $ConfPath -ValueStyle $script:Pal.Muted
    Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Port' -Value "$port" -ValueStyle $script:Pal.Muted
    if ($null -ne $lan -and $lan.Ip) {
        Write-StatusRow -Glyph $S.Arrow -GlyphStyle $script:Pal.Green -Label 'Home LAN' -Value "http://$($lan.Ip):$port/" -ValueStyle $script:Pal.Green
    } else {
        Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Amber -Label 'Home LAN' -Value '(none detected - check Wi-Fi/Ethernet adapter)' -ValueStyle $script:Pal.Amber
    }
    if ($ts.Installed) {
        if ($ts.Ip) {
            Write-StatusRow -Glyph $S.Arrow -GlyphStyle $script:Pal.Violet -Label 'Tailscale' -Value "http://$($ts.Ip):$port/" -ValueStyle $script:Pal.Violet
        } else {
            Write-StatusRow -Glyph $S.Mid -GlyphStyle $script:Pal.Muted -Label 'Tailscale' -Value '(offline)' -ValueStyle $script:Pal.Muted
        }
    }
    Write-StatusRow -Glyph $S.Dot -GlyphStyle $script:Pal.Muted -Label 'Stop' -Value 'Press Ctrl+C' -ValueStyle $script:Pal.Muted

    $warnings = @()
    if ($null -ne $lan -and $lan.NetworkCategory -eq 'Public') {
        $warnings += "Active Wi-Fi profile is 'Public' ($($lan.AdapterName)) $($S.Em) Windows Firewall may block LAN access."
    }
    if ($cfg.HasPlaceholder) {
        $names = $cfg.PlaceholderAccounts -join ', '
        $warnings += "Placeholder CHANGE_ME password detected on [$names] $($S.Em) run 'party -Pass' to rotate."
    }
    if ($warnings.Count -gt 0) {
        Write-Host ''
        foreach ($w in $warnings) {
            Write-Host ('  ' + (C $script:Pal.Amber "$($S.Mid) WARNING: $w"))
        }
    }
    Write-Host ''

    Push-Location -LiteralPath $PartyDir
    try {
        & $ExePath -c $ConfPath
        if ($null -ne $LASTEXITCODE) {
            return [int]$LASTEXITCODE
        }
        return 0
    } finally {
        Pop-Location
    }
}

function Invoke-Edit {
    if (-not (Test-Path -LiteralPath $ConfPath -PathType Leaf)) {
        Write-Err "Config file not found: $ConfPath"
        Write-Host (C $script:Pal.Amber '  Create party.conf first (or set PARTY_DIR to your Copyparty folder).')
        return 1
    }

    $editor = $null
    $cmdNpp = Get-Command 'notepad++.exe' -ErrorAction SilentlyContinue
    if (-not $cmdNpp) { $cmdNpp = Get-Command 'notepad++' -ErrorAction SilentlyContinue }
    if ($cmdNpp) {
        $editor = $cmdNpp.Source
    } else {
        $candidates = @()
        if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles 'Notepad++\notepad++.exe') }
        $pf86 = ${env:ProgramFiles(x86)}
        if ($pf86) { $candidates += (Join-Path $pf86 'Notepad++\notepad++.exe') }
        foreach ($cand in $candidates) {
            if (Test-Path -LiteralPath $cand -PathType Leaf) {
                $editor = $cand
                break
            }
        }
    }
    if (-not $editor) { $editor = 'notepad.exe' }

    Start-Process -FilePath $editor -ArgumentList ('"' + $ConfPath + '"') | Out-Null
    Write-Host (C $script:Pal.Green "  $($script:Sym.Check) Opened $ConfPath in $editor")
    return 0
}

function Invoke-Update {
    $running = @(Get-Process -Name 'copyparty' -ErrorAction SilentlyContinue)
    if ($running.Count -gt 0) {
        $pids = ($running | ForEach-Object { $_.Id }) -join ', '
        Write-Err "copyparty is currently running (PID: $pids). Stop it with 'party -Stop' (or Ctrl+C) before updating."
        return 1
    }

    $curlCmd = Get-Command 'curl.exe' -ErrorAction SilentlyContinue
    if (-not $curlCmd) {
        Write-Err 'curl.exe not found on PATH.'
        return 1
    }

    if (-not (Test-Path -LiteralPath $PartyDir -PathType Container)) {
        New-Item -ItemType Directory -Path $PartyDir -Force | Out-Null
    }

    $tmpPath     = Join-Path $PartyDir 'copyparty.exe.tmp'
    $downloadUrl = 'https' + '://github.com/9001/copyparty/releases/latest/download/copyparty.exe'

    if (Test-Path -LiteralPath $tmpPath -PathType Leaf) {
        Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
    }

    Write-Host (C $script:Pal.Cyan "  Downloading latest copyparty.exe to $tmpPath ...")
    try {
        & $curlCmd.Source -fL '-#' -o $tmpPath $downloadUrl
        if ($LASTEXITCODE -ne 0) {
            Write-Err "Download failed (curl exit code $LASTEXITCODE)."
            return 1
        }
        if (-not (Test-Path -LiteralPath $tmpPath -PathType Leaf)) {
            Write-Err 'Downloaded file is missing.'
            return 1
        }
        $info = Get-Item -LiteralPath $tmpPath
        if ($info.Length -le 1048576) {
            Write-Err "Downloaded file is too small ($($info.Length) bytes; expected > 1 MB). Aborting update."
            return 1
        }

        $fs = [System.IO.File]::OpenRead($tmpPath)
        try {
            $magic = New-Object byte[] 2
            $readCount = $fs.Read($magic, 0, 2)
        } finally {
            $fs.Dispose()
        }
        if ($readCount -ne 2 -or $magic[0] -ne 0x4D -or $magic[1] -ne 0x5A) {
            Write-Err 'Downloaded file is not a valid Windows executable (missing PE MZ header). Aborting update.'
            return 1
        }

        Move-Item -LiteralPath $tmpPath -Destination $ExePath -Force
        $sizeLabel = Format-Bytes -Bytes $info.Length
        Write-Host (C $script:Pal.Green "  $($script:Sym.Check) Updated $ExePath ($sizeLabel, PE MZ verified).")
        return 0
    } catch {
        Write-Err ('Update failed: ' + $_.Exception.Message)
        return 1
    } finally {
        if (Test-Path -LiteralPath $tmpPath -PathType Leaf) {
            Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
        }
    }
}

function ConvertFrom-SecurePlain {
    param([System.Security.SecureString]$Secure)
    if ($null -eq $Secure) { return '' }
    return [System.Net.NetworkCredential]::new('', $Secure).Password
}

function Read-ValidatedPassword {
    param(
        [string]$Label,
        [string]$DisallowEqual = $null,
        [int]$MaxAttempts = 3
    )
    for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
        $sec1 = $null
        $sec2 = $null
        $p1   = $null
        $p2   = $null
        $issue = $null
        try {
            $sec1 = Read-Host -Prompt "  New $Label password" -AsSecureString
            $sec2 = Read-Host -Prompt "  Confirm $Label password" -AsSecureString
            $p1 = ConvertFrom-SecurePlain -Secure $sec1
            $p2 = ConvertFrom-SecurePlain -Secure $sec2

            if ([string]::IsNullOrEmpty($p1)) {
                $issue = "$Label password cannot be empty."
            } elseif ($p1 -cne $p2) {
                $issue = "$Label passwords do not match."
            } elseif ($p1 -match '[#\s]') {
                $issue = "$Label password must not contain '#' or whitespace."
            } elseif (-not [string]::IsNullOrEmpty($DisallowEqual) -and $p1 -ceq $DisallowEqual) {
                $issue = "$Label password must differ from the other account password."
            }

            if ($null -eq $issue) {
                return $p1
            }

            if ($attempt -lt $MaxAttempts) {
                Write-Host (C $script:Pal.Amber "  $($script:Sym.Mid) $issue Try again ($($MaxAttempts - $attempt) left).")
            } else {
                Write-Err "$issue Maximum attempts ($MaxAttempts) reached."
            }
        } finally {
            if ($null -ne $sec1) { $sec1.Dispose() }
            if ($null -ne $sec2) { $sec2.Dispose() }
            $p2 = $null
        }
    }
    return $null
}

function Invoke-Pass {
    if (-not (Test-Path -LiteralPath $ConfPath -PathType Leaf)) {
        Write-Err "Config file not found: $ConfPath"
        return 1
    }

    $rawBytes = [System.IO.File]::ReadAllBytes($ConfPath)
    $offset = if ($rawBytes.Length -ge 3 -and $rawBytes[0] -eq 0xEF -and $rawBytes[1] -eq 0xBB -and $rawBytes[2] -eq 0xBF) { 3 } else { 0 }
    try {
        $rawText = $utf8Strict.GetString($rawBytes, $offset, $rawBytes.Length - $offset)
    } catch {
        Write-Err "$ConfPath is not valid UTF-8. Fix encoding before rotating passwords."
        return 1
    }
    $rawText = $rawText.TrimStart([char]0xFEFF)

    $eol = if ($rawText -match "`r`n") { "`r`n" } else { "`n" }
    $hadTrailingEol = $rawText.EndsWith("`n") -or $rawText.EndsWith("`r")
    $normalized = $rawText -replace "`r`n|`r", "`n"
    if ($hadTrailingEol) {
        $normalized = $normalized.Substring(0, $normalized.Length - 1)
    }
    $lines = $normalized.Split([char]"`n")

    $inAccounts = $false
    $viewMatches  = @()
    $adminMatches = @()
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i]
        if ($line -match $script:SectionHeaderRegex) {
            $inAccounts = ($Matches[1].Trim().ToLowerInvariant() -eq 'accounts')
            continue
        }
        if ($inAccounts) {
            if ($line -match '^([ \t]*view[ \t]*:[ \t]*).*$') {
                $viewMatches += [PSCustomObject]@{ Index = $i; Prefix = $Matches[1] }
            } elseif ($line -match '^([ \t]*admin[ \t]*:[ \t]*).*$') {
                $adminMatches += [PSCustomObject]@{ Index = $i; Prefix = $Matches[1] }
            }
        }
    }

    if ($viewMatches.Count -ne 1 -or $adminMatches.Count -ne 1) {
        Write-Err "Expected exactly one 'view:' and one 'admin:' entry under [accounts] in $ConfPath (found view=$($viewMatches.Count), admin=$($adminMatches.Count))."
        return 1
    }

    Write-BoxHeader -Title "PARTY  $($script:Sym.Mid)  Rotate Passwords" -BorderStyle $script:Pal.Amber -Width 74
    Write-Host ('  ' + (C $script:Pal.Muted "File:  $ConfPath"))
    Write-Host ('  ' + (C $script:Pal.Muted "Rules: non-empty, must differ, no '#' or whitespace (up to 3 tries each)."))
    Write-Host ''

    $viewPw  = $null
    $adminPw = $null
    $tmpConf = $ConfPath + '.tmp'
    try {
        $viewPw = Read-ValidatedPassword -Label 'view' -MaxAttempts 3
        if ($null -eq $viewPw) { return 1 }
        $viewLen = $viewPw.Length
        Write-Host (C $script:Pal.Green "  $($script:Sym.Check) view password accepted ($viewLen chars).")
        Write-Host ''

        $adminPw = Read-ValidatedPassword -Label 'admin' -DisallowEqual $viewPw -MaxAttempts 3
        if ($null -eq $adminPw) { return 1 }
        $adminLen = $adminPw.Length
        Write-Host (C $script:Pal.Green "  $($script:Sym.Check) admin password accepted ($adminLen chars).")

        $lines[$viewMatches[0].Index]  = $viewMatches[0].Prefix + $viewPw
        $lines[$adminMatches[0].Index] = $adminMatches[0].Prefix + $adminPw

        $outText = [string]::Join($eol, $lines)
        if ($hadTrailingEol) { $outText += $eol }

        [System.IO.File]::WriteAllText($tmpConf, $outText, $utf8NoBom)
        Move-Item -LiteralPath $tmpConf -Destination $ConfPath -Force

        Write-Host ''
        Write-Host (C $script:Pal.Green "  $($script:Sym.Check) Updated view ($viewLen chars) and admin ($adminLen chars) (UTF-8 no-BOM).")
        Write-Host (C $script:Pal.Amber "  $($script:Sym.Mid) Reminder: restart 'party' or open Admin control-panel -> 'reload cfg'.")
        Write-Host ''
        return 0
    } catch {
        Write-Err ('Password update failed: ' + $_.Exception.Message)
        return 1
    } finally {
        if (Test-Path -LiteralPath $tmpConf -PathType Leaf) {
            Remove-Item -LiteralPath $tmpConf -Force -ErrorAction SilentlyContinue
        }
        $viewPw  = $null
        $adminPw = $null
    }
}

try {
    if ($ExtraArgs -and $ExtraArgs.Count -gt 0) {
        if ($ExtraArgs.Count -eq 1 -and $ExtraArgs[0] -match '^(--help|-help|/\?|-\?|/h)$') {
            $Help = $true
        } else {
            Write-Err ('Unknown argument(s): ' + ($ExtraArgs -join ' '))
            Write-Host (C $script:Pal.Amber '  Run party -Help for usage.')
            $script:ExitCode = 1
        }
    }

    if ($script:ExitCode -eq 0) {
        if ($Help) {
            Show-HelpCheatSheet
            $script:ExitCode = 0
        } else {
            $modeCount = 0
            if ($Check)  { $modeCount++ }
            if ($Bg)     { $modeCount++ }
            if ($Stop)   { $modeCount++ }
            if ($Edit)   { $modeCount++ }
            if ($Update) { $modeCount++ }
            if ($Pass)   { $modeCount++ }

            if ($modeCount -gt 1) {
                Write-Err 'Specify only one of -Check, -Bg, -Stop, -Edit, -Update, or -Pass.'
                $script:ExitCode = 1
            } elseif ($Check) {
                $script:ExitCode = Invoke-Check
            } elseif ($Bg) {
                $script:ExitCode = Invoke-Bg
            } elseif ($Stop) {
                $script:ExitCode = Invoke-Stop
            } elseif ($Edit) {
                $script:ExitCode = Invoke-Edit
            } elseif ($Update) {
                $script:ExitCode = Invoke-Update
            } elseif ($Pass) {
                $script:ExitCode = Invoke-Pass
            } else {
                $script:ExitCode = Invoke-Launch
            }
        }
    }
} finally {
    if ($null -ne $origOutEnc) { try { [Console]::OutputEncoding = $origOutEnc } catch {} }
    if ($null -ne $origInEnc)  { try { [Console]::InputEncoding  = $origInEnc } catch {} }
}

exit $script:ExitCode
