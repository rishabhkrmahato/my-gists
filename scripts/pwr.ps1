# SPDX-License-Identifier: MIT
# Copyright (c) 2027 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    pwr - Fast Windows power controls (lock, screen off, sleep, off, reboot, abort).
.DESCRIPTION
    Single lightweight PowerShell 5.1+ CLI for instant workstation lock, display power-off,
    system sleep, delayed or immediate shutdown/reboot with confirmation, and abort.
.PARAMETER Action
    Action name or alias: lock (l), screen (scr), black (blk), sleep (s), off (sd), reboot (r), abort (a), help.
.PARAMETER Delay
    Delay in seconds (0..315360000) for 'off' or 'reboot' only (alias: -t).
.PARAMETER Force
    Skip interactive [y/N] confirmation for 'off' or 'reboot' (alias: -f).
.PARAMETER Help
    Display the TrueColor rounded-box command reference (alias: -h).
.PARAMETER ExtraArgs
    Captures raw help tokens (--help, -help, /?, -?, /h) and rejects unknown arguments.
.EXAMPLE
    pwr lock
.EXAMPLE
    pwr scr
.EXAMPLE
    pwr off -t 1800
.EXAMPLE
    pwr abort
#>
param(
    [Parameter(Position = 0)]
    [string]$Action,

    [Alias('t')]
    [int]$Delay = -1,

    [Alias('f')]
    [switch]$Force,

    [Alias('h')]
    [switch]$Help,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs
)

$script:DelayProvided = $PSBoundParameters.ContainsKey('Delay')
$origOutEnc = $null
$origInEnc  = $null
try { $origOutEnc = [Console]::OutputEncoding } catch {}
try { $origInEnc  = [Console]::InputEncoding  } catch {}
$script:Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
try {
    try { [Console]::OutputEncoding = $script:Utf8NoBom } catch {}
    try { [Console]::InputEncoding  = $script:Utf8NoBom } catch {}
} catch {}

$script:ExitCode = 0
$script:UseColor = $false
try {
    if (-not [Console]::IsOutputRedirected) {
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

function Ensure-PwrNative {
    if (-not ('PwrNative' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class PwrNative {
    public const uint ES_CONTINUOUS = 0x80000000u;
    public const uint ES_KEEP_AWAKE = 0x80000003u;

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool LockWorkStation();

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool PostMessageW(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    [DllImport("PowrProf.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetSuspendState(
        [MarshalAs(UnmanagedType.Bool)] bool hibernate,
        [MarshalAs(UnmanagedType.Bool)] bool forceCritical,
        [MarshalAs(UnmanagedType.Bool)] bool disableWakeEvent);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern uint SetThreadExecutionState(uint esFlags);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetProcessDpiAwarenessContext(IntPtr value);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetProcessDPIAware();

    public static void EnablePerMonitorDpi() {
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return; } catch { }
        try { SetProcessDPIAware(); } catch { }
    }
}
"@
    }
}

function Format-DelayText {
    param([int]$Seconds)
    if ($Seconds -le 0) { return '0s' }
    if ($Seconds -ge 3600 -and ($Seconds % 3600) -eq 0) {
        return "$([int]($Seconds / 3600))h (${Seconds}s)"
    }
    if ($Seconds -ge 60 -and ($Seconds % 60) -eq 0) {
        return "$([int]($Seconds / 60))m (${Seconds}s)"
    }
    return "${Seconds}s"
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    $w = 72
    $horiz = [string]::new($S.H, $w)
    Write-Host ''
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  PWR  $($S.Mid)  Windows Power Controls"
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($w)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'USAGE'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan 'pwr <action> [options]  '), 'Run a Windows power action')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'ACTIONS'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green  'lock   (l)              '), 'Lock workstation immediately (no prompt)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green  'screen (scr)            '), 'Turn displays off (Modern Standby on S0ix laptops)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Green  'black  (blk)            '), 'Pure black OLED overlay (stays awake; any key/move exits)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Violet 'sleep  (s)              '), 'Suspend system to sleep after 300 ms')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber  'off    (sd)             '), 'Shut down PC (optional -Delay, prompts [y/N])')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber  'reboot (r)              '), 'Restart PC (optional -Delay, prompts [y/N])')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Cyan   'abort  (a)              '), 'Cancel a scheduled shutdown or restart')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Muted  'help                    '), 'Show this command reference')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'OPTIONS'))
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Delay <sec>  (-t)      '), 'Delay 0..315360000 s (off/reboot only; def: 0)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Amber '-Force        (-f)      '), 'Skip [y/N] confirmation (required if piped)')
    Write-Host ('    {0}   {1}' -f (C $script:Pal.Muted '-Help         (-h)      '), 'Show this command reference')
    Write-Host ''
    Write-Host ('  ' + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'pwr l                   '), (C $script:Pal.Muted '# Lock immediately'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'pwr scr                 '), (C $script:Pal.Muted '# Turn monitors off'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'pwr blk                 '), (C $script:Pal.Muted '# OLED blackout without sleep'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'pwr off -t 1800         '), (C $script:Pal.Muted '# Shut down in 30 minutes'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'pwr r -f                '), (C $script:Pal.Muted '# Reboot now without prompt'))
    Write-Host ('    {0}  {1}' -f (C $script:Pal.Cyan 'pwr a                   '), (C $script:Pal.Muted '# Abort pending shutdown/restart'))
    Write-Host ''
}

function Invoke-OledBlackout {
    $S = $script:Sym
    if (-not [Environment]::UserInteractive -or -not [string]::IsNullOrEmpty($env:SSH_CONNECTION) -or -not [string]::IsNullOrEmpty($env:SSH_TTY)) {
        Write-Host (C $script:Pal.Amber "  $($S.Dot) 'black' requires an interactive local desktop session.")
        Write-Host (C $script:Pal.Muted "  Hint: cannot draw an OLED blackout overlay over SSH or a non-interactive session.")
        $script:ExitCode = 1
        return
    }

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    Ensure-PwrNative

    [PwrNative]::EnablePerMonitorDpi()

    $screens = @([System.Windows.Forms.Screen]::AllScreens)
    if ($screens.Count -eq 0) {
        Write-Host (C $script:Pal.Red "  $($S.Cross) No displays detected.")
        $script:ExitCode = 1
        return
    }

    $forms = New-Object System.Collections.Generic.List[System.Windows.Forms.Form]
    $primaryForm = $null
    $cursorHidden = $false
    $execStateSet = $false

    try {
        Write-Host (C $script:Pal.Cyan "  $($S.Dot) OLED blackout active (press any key or move mouse to wake)...")
        [void][PwrNative]::SetThreadExecutionState([PwrNative]::ES_KEEP_AWAKE)
        $execStateSet = $true
        [System.Windows.Forms.Cursor]::Hide()
        $cursorHidden = $true

        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $initPos = [System.Windows.Forms.Cursor]::Position

        $primaryScreen = $screens | Where-Object { $_.Primary } | Select-Object -First 1
        if ($null -eq $primaryScreen) { $primaryScreen = $screens[0] }

        foreach ($scr in $screens) {
            $form = New-Object System.Windows.Forms.Form
            $form.BackColor = [System.Drawing.Color]::Black
            $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
            $form.TopMost = $true
            $form.ShowInTaskbar = $false
            $form.KeyPreview = $true
            $form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
            $form.Bounds = $scr.Bounds
            $forms.Add($form)
            if ($scr -eq $primaryScreen -and $null -eq $primaryForm) {
                $primaryForm = $form
            }
        }
        if ($null -eq $primaryForm) { $primaryForm = $forms[0] }

        foreach ($form in $forms) {
            $form.Add_KeyDown({
                param($sender, $e)
                if ($sw.ElapsedMilliseconds -ge 500 -and $null -ne $primaryForm -and -not $primaryForm.IsDisposed) {
                    $primaryForm.Close()
                }
            })
            $form.Add_MouseDown({
                param($sender, $e)
                if ($sw.ElapsedMilliseconds -ge 500 -and $null -ne $primaryForm -and -not $primaryForm.IsDisposed) {
                    $primaryForm.Close()
                }
            })
            $form.Add_MouseMove({
                param($sender, $e)
                if ($sw.ElapsedMilliseconds -ge 500 -and $null -ne $primaryForm -and -not $primaryForm.IsDisposed) {
                    $pos = [System.Windows.Forms.Cursor]::Position
                    if ([Math]::Abs($pos.X - $initPos.X) -ge 24 -or [Math]::Abs($pos.Y - $initPos.Y) -ge 24) {
                        $primaryForm.Close()
                    }
                }
            })
        }

        foreach ($form in $forms) {
            if ($form -ne $primaryForm) {
                $form.Show()
            }
        }
        $primaryForm.Add_Shown({
            $primaryForm.Activate()
            [void]$primaryForm.Focus()
        })
        [System.Windows.Forms.Application]::Run($primaryForm)
    } finally {
        foreach ($form in $forms) {
            if ($null -ne $form) {
                try { if (-not $form.IsDisposed) { $form.Close() } } catch {}
                try { $form.Dispose() } catch {}
            }
        }
        if ($cursorHidden) {
            try { [System.Windows.Forms.Cursor]::Show() } catch {}
        }
        if ($execStateSet) {
            try { [void][PwrNative]::SetThreadExecutionState([PwrNative]::ES_CONTINUOUS) } catch {}
        }
        Write-Host (C $script:Pal.Green "  $($S.Check) Display restored.")
    }
}

function Invoke-ShutdownTool {
    param([string[]]$ToolArgs)
    $shutdownExe = Join-Path $env:SystemRoot 'System32\shutdown.exe'
    $output = & $shutdownExe @ToolArgs 2>&1
    $rc = $LASTEXITCODE
    $msg = (@($output | ForEach-Object { "$_".Trim() } | Where-Object { $_ }) -join ' ')
    return [pscustomobject]@{ ExitCode = $rc; Message = $msg }
}

function Invoke-ScheduledPower {
    param(
        [ValidateSet('off', 'reboot')]
        [string]$Kind,
        [int]$Seconds,
        [bool]$SkipPrompt
    )
    $S = $script:Sym
    $isReboot = ($Kind -eq 'reboot')
    $flag = if ($isReboot) { '/r' } else { '/s' }
    $label = if ($isReboot) { 'Restart' } else { 'Shut down' }
    $noun  = if ($isReboot) { 'Restart' } else { 'Shutdown' }
    $whenText = if ($Seconds -eq 0) { 'now' } else { "in $(Format-DelayText -Seconds $Seconds)" }

    if (-not $SkipPrompt) {
        if ([Console]::IsInputRedirected) {
            Write-Host (C $script:Pal.Amber "  $($S.Dot) Stdin is redirected $($S.Em) refusing interactive prompt.")
            Write-Host (C $script:Pal.Muted "  Hint: pass -Force (-f) to confirm '$Kind' non-interactively.")
            $script:ExitCode = 1
            return
        }
        $resp = $null
        try {
            $resp = Read-Host "  $label PC $whenText? [y/N]"
        } catch {
            $resp = $null
        }
        if ($null -eq $resp -or $resp.Trim([char]0xFEFF, ' ', "`t") -notmatch '^y(es)?$') {
            Write-Host (C $script:Pal.Muted '  Cancelled.')
            return
        }
    }

    $res = Invoke-ShutdownTool -ToolArgs @($flag, '/t', [string]$Seconds)
    if ($res.ExitCode -eq 0) {
        if ($Seconds -eq 0) {
            Write-Host (C $script:Pal.Green "  $($S.Check) $noun initiated.")
        } else {
            Write-Host (C $script:Pal.Green "  $($S.Check) $noun scheduled $whenText (run 'pwr abort' to cancel).")
        }
        return
    }
    if ($res.ExitCode -eq 1190) {
        Write-Host (C $script:Pal.Amber "  $($S.Dot) Already scheduled $($S.Em) run 'pwr abort' first.")
        $script:ExitCode = 1
        return
    }
    $detail = if ($res.Message) { ": $($res.Message)" } else { '' }
    Write-Host (C $script:Pal.Red "  $($S.Cross) shutdown.exe failed (code $($res.ExitCode))$detail")
    $script:ExitCode = 1
}

function Main {
    $S = $script:Sym
    $extra = @($ExtraArgs | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $helpTokens = @('help', '-h', '--help', '-help', '/?', '-?', '/h')

    $actionNorm = if ($null -eq $Action) { '' } else { $Action.Trim().ToLowerInvariant() }
    $hasHelpToken = $Help.IsPresent -or ($helpTokens -contains $actionNorm) -or (@($extra | Where-Object { $helpTokens -contains $_.ToLowerInvariant() }).Count -gt 0)

    if ($hasHelpToken) {
        Show-HelpCheatSheet
        return
    }

    if ([string]::IsNullOrEmpty($actionNorm)) {
        if ($script:DelayProvided -or $Force.IsPresent -or $extra.Count -gt 0) {
            $detail = if ($extra.Count -gt 0) { "Unrecognized argument(s): $($extra -join ' ')" } else { 'Missing power action.' }
            Write-Host (C $script:Pal.Amber "  $($S.Dot) $detail")
            Write-Host (C $script:Pal.Muted "  Hint: run 'pwr -h' for actions and options.")
            $script:ExitCode = 1
            return
        }
        Show-HelpCheatSheet
        return
    }

    if ($extra.Count -gt 0) {
        $bad = $extra -join ' '
        Write-Host (C $script:Pal.Amber "  $($S.Dot) Unexpected extra argument(s): $bad")
        Write-Host (C $script:Pal.Muted "  Hint: run 'pwr -h' for usage and examples.")
        $script:ExitCode = 1
        return
    }

    $canonical = switch ($actionNorm) {
        'lock'   { 'lock';   break }
        'l'      { 'lock';   break }
        'screen' { 'screen'; break }
        'scr'    { 'screen'; break }
        'black'  { 'black';  break }
        'blk'    { 'black';  break }
        'sleep'  { 'sleep';  break }
        's'      { 'sleep';  break }
        'off'    { 'off';    break }
        'sd'     { 'off';    break }
        'reboot' { 'reboot'; break }
        'r'      { 'reboot'; break }
        'abort'  { 'abort';  break }
        'a'      { 'abort';  break }
        default  { '' }
    }

    if ([string]::IsNullOrEmpty($canonical)) {
        Write-Host (C $script:Pal.Amber "  $($S.Dot) Unknown action: '$Action'")
        Write-Host (C $script:Pal.Muted "  Hint: valid actions are lock (l), screen (scr), black (blk), sleep (s), off (sd), reboot (r), abort (a). Run 'pwr -h'.")
        $script:ExitCode = 1
        return
    }

    $delayAllowed = ($canonical -eq 'off' -or $canonical -eq 'reboot')
    $hasDelay = $script:DelayProvided -or ($Delay -ge 0)
    if ($hasDelay -and -not $delayAllowed) {
        Write-Host (C $script:Pal.Amber "  $($S.Dot) -Delay is only supported for 'off' or 'reboot'.")
        Write-Host (C $script:Pal.Muted "  Hint: example 'pwr off -t 1800' or 'pwr reboot -t 60'.")
        $script:ExitCode = 1
        return
    }

    $sec = 0
    if ($delayAllowed -and $script:DelayProvided) {
        if ($Delay -lt 0 -or $Delay -gt 315360000) {
            Write-Host (C $script:Pal.Amber "  $($S.Dot) Invalid -Delay '$Delay'. Must be 0..315360000 seconds.")
            Write-Host (C $script:Pal.Muted "  Hint: pass -t 0 for immediate or up to 315360000 (10 years).")
            $script:ExitCode = 1
            return
        }
        $sec = $Delay
    }

    switch ($canonical) {
        'lock' {
            Ensure-PwrNative
            if (-not [PwrNative]::LockWorkStation()) {
                $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
                Write-Host (C $script:Pal.Red "  $($S.Cross) LockWorkStation failed (Win32 error $err).")
                $script:ExitCode = 1
                return
            }
            Write-Host (C $script:Pal.Green "  $($S.Check) Workstation locked.")
        }
        'screen' {
            Ensure-PwrNative
            Write-Host (C $script:Pal.Cyan "  $($S.Dot) Turning displays off...")
            Start-Sleep -Milliseconds 450
            if (-not [PwrNative]::PostMessageW([IntPtr]0xFFFF, 0x0112, [IntPtr]0xF170, [IntPtr]2)) {
                $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
                Write-Host (C $script:Pal.Red "  $($S.Cross) PostMessageW failed (Win32 error $err).")
                $script:ExitCode = 1
            }
        }
        'black' {
            Invoke-OledBlackout
        }
        'sleep' {
            Ensure-PwrNative
            Write-Host (C $script:Pal.Violet "  $($S.Dot) Suspending system...")
            Start-Sleep -Milliseconds 300
            if (-not [PwrNative]::SetSuspendState($false, $false, $false)) {
                $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
                Write-Host (C $script:Pal.Red "  $($S.Cross) SetSuspendState failed (Win32 error $err).")
                $script:ExitCode = 1
            }
        }
        'off' {
            Invoke-ScheduledPower -Kind 'off' -Seconds $sec -SkipPrompt $Force.IsPresent
        }
        'reboot' {
            Invoke-ScheduledPower -Kind 'reboot' -Seconds $sec -SkipPrompt $Force.IsPresent
        }
        'abort' {
            $res = Invoke-ShutdownTool -ToolArgs @('/a')
            if ($res.ExitCode -eq 0) {
                Write-Host (C $script:Pal.Green "  $($S.Check) Pending shutdown/restart cancelled.")
                return
            }
            if ($res.ExitCode -eq 1116) {
                Write-Host (C $script:Pal.Amber "  $($S.Dot) No shutdown or restart is currently scheduled.")
                return
            }
            $detail = if ($res.Message) { ": $($res.Message)" } else { '' }
            Write-Host (C $script:Pal.Red "  $($S.Cross) shutdown.exe /a failed (code $($res.ExitCode))$detail")
            $script:ExitCode = 1
        }
    }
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
