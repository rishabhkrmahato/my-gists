# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
<#
.SYNOPSIS
    sym - Windows PowerShell 5.1+ TrueColor CLI & Explorer SendTo symlink workbench.
.DESCRIPTION
    Creates, inspects, scans, and safely removes NTFS Symbolic Links, Directory Junctions,
    and Hard Links without mklink argument-order traps. Uses Win32 CreateSymbolicLinkW
    directly (supporting Windows Developer Mode 0x2 in PS 5.1 and verbatim relative paths)
    and never deletes real files, real folders, or hardlinks via -Force or -Unlink.
.PARAMETER PosArgs
    Positional arguments: none (interactive workbench), <target>, <target> <link>,
    or paths passed via -Inspect / -Scan / -Unlink / -SendTo.
.PARAMETER Target
    Existing file or directory that the link will point to (alias: -t).
.PARAMETER Link
    Destination path (or existing parent directory) for the new link (alias: -l).
.PARAMETER Junction
    Create a Directory Junction (local directories only, no elevation required; alias: -j).
.PARAMETER HardLink
    Create an NTFS file Hard Link on the same volume (alias: -hl).
.PARAMETER Relative
    Store a relative symlink target path (requires same drive/root; alias: -r).
.PARAMETER Force
    Replace an existing SymbolicLink or Junction (never overwrites real files/folders/hardlinks; alias: -f).
.PARAMETER WhatIf
    Preview the planned link or unlink operation without modifying the filesystem.
.PARAMETER Reveal
    Select the newly created link in File Explorer (alias: -e).
.PARAMETER Inspect
    Inspect a path's link type, stored target, resolved target, and health (alias: -i).
.PARAMETER Scan
    Recursively scan a directory for reparse points without looping into link targets.
.PARAMETER Unlink
    Safely remove a SymbolicLink or Junction without touching target contents (alias: -u).
.PARAMETER SendTo
    Explorer SendTo multi-item workflow (auto-detects valid clipboard destination folder).
.PARAMETER InstallSendTo
    Install "Symlink (sym).lnk" into the Windows SendTo menu.
.PARAMETER UninstallSendTo
    Remove "Symlink (sym).lnk" from the Windows SendTo menu.
.PARAMETER ElevatedChild
    Internal flag used by UAC relaunch to execute a single link creation silently.
.PARAMETER Help
    Display the full colorful command reference and cheat sheet (alias: -h).
.EXAMPLE
    sym
.EXAMPLE
    sym .\config.json C:\Users\you\.config.json
.EXAMPLE
    sym -j C:\Data\Vault D:\Links\Vault
.EXAMPLE
    sym -r .\src\app.js .\dist\app-link.js
.EXAMPLE
    sym -Inspect .\dist\app-link.js
.EXAMPLE
    sym -Scan C:\Projects
.EXAMPLE
    sym -Unlink D:\Links\Vault
.EXAMPLE
    sym -InstallSendTo
#>
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$PosArgs,

    [Alias('t')]
    [string]$Target,

    [Alias('l')]
    [string]$Link,

    [Alias('j')]
    [switch]$Junction,

    [Alias('hl')]
    [switch]$HardLink,

    [Alias('r')]
    [switch]$Relative,

    [Alias('f')]
    [switch]$Force,

    [switch]$WhatIf,

    [Alias('e')]
    [switch]$Reveal,

    [Alias('i')]
    [switch]$Inspect,

    [switch]$Scan,

    [Alias('u')]
    [switch]$Unlink,

    [switch]$SendTo,
    [switch]$InstallSendTo,
    [switch]$UninstallSendTo,
    [switch]$ElevatedChild,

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

$script:Sym = @{
    Dot    = [char]0x25CF
    Check  = [char]0x2713
    Cross  = [char]0x2717
    Arrow  = [char]0x2192
    Up     = [char]0x2191
    Down   = [char]0x2193
    Mid    = [char]0x00B7
    EmDash = [char]0x2014
    TL     = [char]0x256D
    TR     = [char]0x256E
    BL     = [char]0x2570
    BR     = [char]0x256F
    H      = [char]0x2500
    V      = [char]0x2502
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

function Read-Trimmed {
    param([string]$Prompt)
    $v = Read-Host $Prompt
    if ($null -eq $v) { return '' }
    return $v.Trim()
}

function Reveal-InExplorer {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    $info = Get-PathEntryInfo -Path $Path
    if (-not $info.Exists) { return }
    Start-Process -FilePath 'explorer.exe' -ArgumentList ('/select,"' + $Path + '"')
}

if (-not ('SymWin32' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class SymWin32 {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.U1)]
    public static extern bool CreateSymbolicLinkW(string lpSymlinkFileName, string lpTargetFileName, uint dwFlags);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool CreateHardLinkW(string lpFileName, string lpExistingFileName, IntPtr lpSecurityAttributes);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern IntPtr CreateFileW(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSec, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);

    [StructLayout(LayoutKind.Sequential, Pack = 4)]
    public struct BY_HANDLE_FILE_INFORMATION {
        public uint FileAttributes; public long CreationTime; public long LastAccessTime; public long LastWriteTime;
        public uint VolumeSerialNumber; public uint FileSizeHigh; public uint FileSizeLow;
        public uint NumberOfLinks; public uint FileIndexHigh; public uint FileIndexLow;
    }
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool GetFileInformationByHandle(IntPtr hFile, out BY_HANDLE_FILE_INFORMATION lpFileInfo);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool CloseHandle(IntPtr hObject);
}
"@
}

function Get-PrivilegeState {
    $isAdmin = $false
    try {
        $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
        $isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {}

    $devMode = $false
    try {
        $regVal = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -Name 'AllowDevelopmentWithoutDevLicense' -ErrorAction SilentlyContinue
        if ($null -ne $regVal -and $regVal.AllowDevelopmentWithoutDevLicense -eq 1) {
            $devMode = $true
        }
    } catch {}

    $S = $script:Sym
    if ($isAdmin) {
        return @{
            IsAdmin    = $true
            DevMode    = $devMode
            CanSymlink = $true
            BadgeText  = "Admin $($S.Mid) Full Access"
            BadgeStyle = $script:Pal.Green
        }
    }
    if ($devMode) {
        return @{
            IsAdmin    = $false
            DevMode    = $true
            CanSymlink = $true
            BadgeText  = "DevMode: ON $($S.Mid) Symlinks Ready"
            BadgeStyle = $script:Pal.Green
        }
    }
    return @{
        IsAdmin    = $false
        DevMode    = $false
        CanSymlink = $false
        BadgeText  = "Standard $($S.Mid) Junctions / UAC"
        BadgeStyle = $script:Pal.Amber
    }
}

function Show-HeaderCard {
    $S = $script:Sym
    $w = 74
    $horiz = [string]::new($S.H, $w)
    $priv = Get-PrivilegeState
    $leftText = "  SYM  $($S.Mid)  Windows Symlink Workbench"
    $rightText = $priv.BadgeText
    $gap = $w - $leftText.Length - $rightText.Length - 2
    if ($gap -lt 1) { $gap = 1 }
    $padGap = ' ' * $gap

    Write-Host ""
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    Write-Host (
        (C $script:Pal.Cyan "  $($S.V)") +
        (C $script:Pal.Bold $leftText) +
        $padGap +
        (C $priv.BadgeStyle $rightText) +
        '  ' +
        (C $script:Pal.Cyan $S.V)
    )
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ""
}

function Show-HelpCheatSheet {
    $S = $script:Sym
    $w = 74
    $horiz = [string]::new($S.H, $w)
    Write-Host ""
    Write-Host (C $script:Pal.Cyan ("  $($S.TL)$horiz$($S.TR)"))
    $hdr = "  SYM  $($S.Mid)  Command Reference & Cheat Sheet"
    Write-Host ((C $script:Pal.Cyan "  $($S.V)") + (C $script:Pal.Bold $hdr.PadRight($w)) + (C $script:Pal.Cyan $S.V))
    Write-Host (C $script:Pal.Cyan ("  $($S.BL)$horiz$($S.BR)"))
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'USAGE'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'sym                          '), 'Interactive symlink workbench')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'sym <target>                 '), 'Interactive destination/type prompt for <target>')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'sym <target> <link>          '), 'Direct create (existing dir link auto-appends name)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Cyan 'sym -t <target> -l <link>    '), 'Explicit named parameters for scripted usage')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'LINK TYPES'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '(default)          '), 'Symbolic link (files or folders; Admin or DevMode)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-Junction  (-j)    '), 'Directory Junction (local folders, no Admin needed)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-HardLink  (-hl)   '), 'NTFS file Hard Link (same volume, no Admin needed)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Violet '-Relative  (-r)    '), 'Store relative symlink target (same drive/root)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'SAFETY & INSPECTION'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Force     (-f)    '), 'Replace existing symlink/junction (refuses real data)')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-WhatIf            '), 'Dry-run preview without modifying the filesystem')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Reveal    (-e)    '), 'Select created link in File Explorer')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Inspect   (-i)    '), 'Inspect link type, stored target & Valid/Broken health')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Scan [dir]        '), 'Loop-safe recursive scan of reparse points')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Amber '-Unlink    (-u)    '), 'Remove symlink/junction only (refuses real/hardlinks)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'EXPLORER SENDTO'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-InstallSendTo     '), 'Add "Symlink (sym)" to Explorer right-click SendTo')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Green '-UninstallSendTo   '), 'Remove "Symlink (sym)" from Explorer SendTo')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted '-SendTo            '), 'Invoked by SendTo shortcut (clipboard folder aware)')
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'EXAMPLES'))
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted 'sym .\app.json .\links\app.json  '), 'Create file symlink')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted 'sym -j D:\Data\Logs C:\Logs      '), 'Create directory junction')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted 'sym -r .\src\cfg.ini .\out\      '), 'Relative symlink inside .\out\')
    Write-Host ("    {0}   {1}" -f (C $script:Pal.Muted 'sym -i .\out\cfg.ini             '), 'Verify target and health')
    Write-Host ""
}

function Clean-InputPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $p = $Path.Trim()
    while ($p.Length -ge 2 -and (
        ($p.StartsWith('"') -and $p.EndsWith('"')) -or
        ($p.StartsWith("'") -and $p.EndsWith("'"))
    )) {
        $p = $p.Substring(1, $p.Length - 2).Trim()
    }
    if ([string]::IsNullOrWhiteSpace($p)) { return '' }
    $p = $p -replace '/', '\'
    if ($p -match '^[A-Za-z]:\\+$') {
        return ($p.Substring(0, 2) + '\')
    }
    if ($p -match '^(\\\\[^\\]+\\[^\\]+)\\*$') {
        return $Matches[1]
    }
    return $p.TrimEnd('\')
}

function Resolve-FullPath {
    param([string]$InputPath)
    $cleaned = Clean-InputPath -Path $InputPath
    if ([string]::IsNullOrWhiteSpace($cleaned)) { return $null }

    $full = $null
    if ($cleaned -match '^[A-Za-z]:$') {
        $full = $cleaned + '\'
    } elseif ([System.IO.Path]::IsPathRooted($cleaned)) {
        $full = [System.IO.Path]::GetFullPath($cleaned)
    } else {
        $cwd = (Get-Location).ProviderPath
        $combined = [System.IO.Path]::Combine($cwd, $cleaned)
        $full = [System.IO.Path]::GetFullPath($combined)
    }

    if ($full -match '^[A-Za-z]:\\+$') {
        return ($full.Substring(0, 2) + '\')
    }
    if ($full -match '^(\\\\[^\\]+\\[^\\]+)\\*$') {
        return $Matches[1]
    }
    return $full.TrimEnd('\')
}

function Get-HardLinkCount {
    param([string]$Path)
    $handle = [IntPtr]::Zero
    try {
        # FILE_READ_ATTRIBUTES (0x80), share all (7), OPEN_EXISTING (3), FILE_FLAG_BACKUP_SEMANTICS (0x02000000)
        $handle = [SymWin32]::CreateFileW($Path, 0x80, 7, [IntPtr]::Zero, 3, 0x02000000, [IntPtr]::Zero)
        if ($handle -eq [IntPtr]::Zero -or $handle -eq [IntPtr](-1)) { return 1 }
        $info = New-Object SymWin32+BY_HANDLE_FILE_INFORMATION
        if ([SymWin32]::GetFileInformationByHandle($handle, [ref]$info)) {
            return [int]$info.NumberOfLinks
        }
        return 1
    } catch {
        return 1
    } finally {
        if ($handle -ne [IntPtr]::Zero -and $handle -ne [IntPtr](-1)) {
            [void][SymWin32]::CloseHandle($handle)
        }
    }
}

function Get-PathEntryInfo {
    param([string]$Path)
    $result = @{
        Exists      = $false
        FullPath    = $Path
        IsDir       = $false
        IsReparse   = $false
        LinkType    = $null
        RawTarget   = $null
        NumberLinks = 1
    }
    if ([string]::IsNullOrWhiteSpace($Path)) { return $result }

    $attrs = $null
    try {
        $attrs = [System.IO.File]::GetAttributes($Path)
    } catch {
        return $result
    }

    $result.Exists    = $true
    $result.IsDir     = (($attrs -band [System.IO.FileAttributes]::Directory) -ne 0)
    $result.IsReparse = (($attrs -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)

    if ($result.IsReparse) {
        try {
            $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
            if ($null -ne $item) {
                $result.LinkType = $item.LinkType
                if ($null -ne $item.Target) {
                    $targets = @($item.Target)
                    if ($targets.Count -gt 0) { $result.RawTarget = [string]$targets[0] }
                }
            }
        } catch {}
    }

    return $result
}

function Test-ReparseEntry {
    param([string]$Path)
    $info = Get-PathEntryInfo -Path $Path
    if (-not $info.Exists) { return $false }
    if (-not $info.IsReparse) { return $false }
    return ($info.LinkType -eq 'SymbolicLink' -or $info.LinkType -eq 'Junction')
}

function Remove-ReparseOnly {
    param([string]$Path)
    $info = Get-PathEntryInfo -Path $Path
    if (-not $info.Exists) {
        throw "Path does not exist: $Path"
    }
    if (-not $info.IsReparse -or ($info.LinkType -notin @('SymbolicLink', 'Junction'))) {
        throw "Refusing to delete non-reparse entry (only SymbolicLink or Junction may be unlinked): $Path"
    }
    if ($info.IsDir) {
        [System.IO.Directory]::Delete($Path, $false)
    } else {
        [System.IO.File]::Delete($Path)
    }
}

function Get-RelativeLinkTarget {
    param(
        [string]$LinkFull,
        [string]$TargetFull
    )
    $parentDir = [System.IO.Path]::GetDirectoryName($LinkFull)
    if ([string]::IsNullOrWhiteSpace($parentDir)) {
        return @{ Success = $false; Error = "Cannot determine link parent directory for: $LinkFull" }
    }
    $linkRoot   = [System.IO.Path]::GetPathRoot($parentDir)
    $targetRoot = [System.IO.Path]::GetPathRoot($TargetFull)
    if ($linkRoot -ine $targetRoot) {
        return @{ Success = $false; Error = "Relative symlinks require target and link on the same drive/root ($targetRoot vs $linkRoot)." }
    }

    $parentWithSlash = $parentDir
    if (-not $parentWithSlash.EndsWith('\')) { $parentWithSlash += '\' }

    $parentUri = [System.Uri]::new($parentWithSlash)
    $targetUri = [System.Uri]::new($TargetFull)
    $relUri = $parentUri.MakeRelativeUri($targetUri)
    $rel = [System.Uri]::UnescapeDataString($relUri.ToString()) -replace '/', '\'
    if ([string]::IsNullOrWhiteSpace($rel)) { $rel = '.' }
    return @{ Success = $true; RelativePath = $rel }
}

function Resolve-StoredTargetPath {
    param(
        [string]$LinkFull,
        [string]$RawTarget
    )
    if ([string]::IsNullOrWhiteSpace($RawTarget)) {
        return @{ Resolved = $null; IsRelative = $false }
    }
    $cleanRaw = $RawTarget
    if ($cleanRaw.StartsWith('\??\UNC\')) {
        $cleanRaw = '\\' + $cleanRaw.Substring(8)
    } elseif ($cleanRaw.StartsWith('\??\')) {
        $cleanRaw = $cleanRaw.Substring(4)
    }

    if ([System.IO.Path]::IsPathRooted($cleanRaw)) {
        try {
            return @{ Resolved = [System.IO.Path]::GetFullPath($cleanRaw); IsRelative = $false }
        } catch {
            return @{ Resolved = $cleanRaw; IsRelative = $false }
        }
    }

    $linkParent = [System.IO.Path]::GetDirectoryName($LinkFull)
    $combined = [System.IO.Path]::Combine($linkParent, $cleanRaw)
    try {
        return @{ Resolved = [System.IO.Path]::GetFullPath($combined); IsRelative = $true }
    } catch {
        return @{ Resolved = $combined; IsRelative = $true }
    }
}

function New-LinkCore {
    param(
        [string]$TargetInput,
        [string]$LinkInput,
        [ValidateSet('Symlink', 'Junction', 'HardLink')]
        [string]$Mode = 'Symlink',
        [switch]$UseRelative,
        [switch]$UseForce,
        [switch]$DryRun,
        [switch]$IsPositional2Arg,
        [scriptblock]$ConfirmOverwrite
    )

    if ($Mode -eq 'Junction' -and $UseRelative) {
        return @{ Status = 'Error'; Message = 'Cannot combine -Junction with -Relative (junctions require absolute paths).' }
    }
    if ($Mode -eq 'HardLink' -and $UseRelative) {
        return @{ Status = 'Error'; Message = 'Cannot combine -HardLink with -Relative.' }
    }

    $targetFull = Resolve-FullPath -InputPath $TargetInput
    $linkFull   = Resolve-FullPath -InputPath $LinkInput
    if ([string]::IsNullOrWhiteSpace($targetFull)) {
        return @{ Status = 'Error'; Message = 'Target path is empty.' }
    }
    if ([string]::IsNullOrWhiteSpace($linkFull)) {
        return @{ Status = 'Error'; Message = 'Link path is empty.' }
    }

    $targetInfo = Get-PathEntryInfo -Path $targetFull
    $linkProbe  = Get-PathEntryInfo -Path $linkFull

    if (-not $targetInfo.Exists) {
        if ($IsPositional2Arg -and $linkProbe.Exists) {
            return @{
                Status  = 'Error'
                Message = "Paths look swapped $($script:Sym.EmDash) expected: sym <existing-target> <new-link>"
            }
        }
        return @{ Status = 'Error'; Message = "Target does not exist: $targetFull" }
    }

    # Folder auto-append when Link resolves to an existing directory
    if ($linkProbe.Exists -and $linkProbe.IsDir) {
        $shouldAppend = $true
        if ($linkProbe.IsReparse) {
            $probeRes = Resolve-StoredTargetPath -LinkFull $linkFull -RawTarget $linkProbe.RawTarget
            $probeValid = (-not [string]::IsNullOrWhiteSpace($probeRes.Resolved)) -and ([System.IO.Directory]::Exists($probeRes.Resolved))
            $sameLeaf = ([System.IO.Path]::GetFileName($linkFull) -ieq [System.IO.Path]::GetFileName($targetFull))
            if ($UseForce -or (-not $probeValid) -or $sameLeaf) { $shouldAppend = $false }
        }
        if ($shouldAppend) {
            $leaf = Split-Path -Leaf $targetFull
            if ([string]::IsNullOrWhiteSpace($leaf)) {
                return @{ Status = 'Error'; Message = "Cannot infer link filename from root target: $targetFull" }
            }
            $linkFull = [System.IO.Path]::Combine($linkFull, $leaf)
        }
    }

    if ($targetFull -ieq $linkFull) {
        return @{ Status = 'Error'; Message = "Target and link cannot be the same path: $targetFull" }
    }

    $isDir = $targetInfo.IsDir
    $parentDir = [System.IO.Path]::GetDirectoryName($linkFull)
    if ([string]::IsNullOrWhiteSpace($parentDir)) {
        return @{ Status = 'Error'; Message = "Invalid link destination path: $linkFull" }
    }
    $leafName = [System.IO.Path]::GetFileName($linkFull)

    if ($Mode -eq 'Junction') {
        if (-not $isDir) {
            return @{ Status = 'Error'; Message = "Junctions only support directories (target is a file): $targetFull" }
        }
        if ($targetFull.StartsWith('\\') -or $linkFull.StartsWith('\\')) {
            return @{ Status = 'Error'; Message = 'Junctions only support local directories (UNC network paths are not supported).' }
        }
    }

    if ($Mode -eq 'HardLink') {
        if ($isDir) {
            return @{ Status = 'Error'; Message = "Hard links only support files (target is a directory): $targetFull" }
        }
        $targetRoot = [System.IO.Path]::GetPathRoot($targetFull)
        $linkRoot   = [System.IO.Path]::GetPathRoot($parentDir)
        if ($targetRoot -ine $linkRoot) {
            return @{ Status = 'Error'; Message = "Hard links require target and link on the same NTFS volume ($targetRoot vs $linkRoot)." }
        }
    }

    $existingLink = Get-PathEntryInfo -Path $linkFull
    $replaced = $false
    if ($existingLink.Exists) {
        if (-not $existingLink.IsReparse -or ($existingLink.LinkType -notin @('SymbolicLink', 'Junction'))) {
            $kindLabel = if ($existingLink.IsDir) { 'directory' } else {
                $hlCount = Get-HardLinkCount -Path $linkFull
                if ($hlCount -gt 1) { 'hardlinked file' } else { 'file' }
            }
            return @{
                Status  = 'Error'
                Message = "Refusing to overwrite existing real ${kindLabel}: $linkFull"
            }
        }
        if ($UseForce) {
            $replaced = $true
        } elseif ($null -ne $ConfirmOverwrite) {
            $ok = & $ConfirmOverwrite $linkFull $existingLink.LinkType
            if (-not $ok) {
                return @{ Status = 'Cancelled'; Message = "Cancelled overwrite of existing $($existingLink.LinkType): $linkFull" }
            }
            $replaced = $true
        } else {
            return @{
                Status  = 'Error'
                Message = "Link already exists ($($existingLink.LinkType)): $linkFull (pass -Force to replace)"
            }
        }
    }

    $storedTarget = $targetFull
    if ($Mode -eq 'Symlink' -and $UseRelative) {
        $relRes = Get-RelativeLinkTarget -LinkFull $linkFull -TargetFull $targetFull
        if (-not $relRes.Success) {
            return @{ Status = 'Error'; Message = $relRes.Error }
        }
        $storedTarget = $relRes.RelativePath
    }

    $outBase = @{
        LinkType     = $Mode
        TargetFull   = $targetFull
        LinkFull     = $linkFull
        StoredTarget = $storedTarget
        IsDir        = $isDir
        IsRelative   = [bool]($Mode -eq 'Symlink' -and $UseRelative)
        Replaced     = $replaced
    }

    if ($DryRun) {
        $outBase.Status = 'WhatIf'
        return $outBase
    }

    if ($Mode -eq 'Symlink' -and -not (Get-PrivilegeState).CanSymlink) {
        $outBase.Status  = 'PrivilegeDenied'
        $outBase.Message = 'Symbolic link creation requires Administrator privileges or Windows Developer Mode.'
        return $outBase
    }

    try {
        [void][System.IO.Directory]::CreateDirectory($parentDir)
        if ($replaced) {
            Remove-ReparseOnly -Path $linkFull
        }

        if ($Mode -eq 'Symlink') {
            $dirFlag = if ($isDir) { 0x1 } else { 0x0 }
            $flags = [uint32]($dirFlag -bor 0x2)
            $ok = [SymWin32]::CreateSymbolicLinkW($linkFull, $storedTarget, $flags)
            if (-not $ok) {
                $err = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
                if ($err -eq 87) {
                    $ok = [SymWin32]::CreateSymbolicLinkW($linkFull, $storedTarget, [uint32]$dirFlag)
                    if (-not $ok) {
                        $err = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
                    }
                }
                if (-not $ok) {
                    if ($err -eq 1314) {
                        $outBase.Status  = 'PrivilegeDenied'
                        $outBase.Message = 'Symbolic link creation requires Administrator privileges or Windows Developer Mode.'
                        return $outBase
                    }
                    $winMsg = ([System.ComponentModel.Win32Exception]::new($err)).Message
                    $outBase.Status  = 'Error'
                    $outBase.Message = "CreateSymbolicLinkW failed (Win32 $err): $winMsg"
                    return $outBase
                }
            }
        } elseif ($Mode -eq 'Junction') {
            $escapedParent = [WildcardPattern]::Escape($parentDir)
            $null = New-Item -ItemType Junction -Path $escapedParent -Name $leafName -Value $targetFull -ErrorAction Stop
        } elseif ($Mode -eq 'HardLink') {
            $ok = [SymWin32]::CreateHardLinkW($linkFull, $targetFull, [IntPtr]::Zero)
            if (-not $ok) {
                $err = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
                if ($err -eq 17) {
                    $outBase.Status  = 'Error'
                    $outBase.Message = 'Hard links cannot span different volumes/drives; both files must reside on the same NTFS volume (Win32 17).'
                    return $outBase
                }
                $winMsg = ([System.ComponentModel.Win32Exception]::new($err)).Message
                $outBase.Status  = 'Error'
                $outBase.Message = "CreateHardLinkW failed (Win32 $err): $winMsg"
                return $outBase
            }
        }

        $outBase.Status = 'Success'
        return $outBase
    } catch {
        $outBase.Status  = 'Error'
        $outBase.Message = $_.Exception.Message
        return $outBase
    }
}

function Show-LinkResult {
    param([hashtable]$Result)
    $S = $script:Sym
    $kindTag = $Result.LinkType
    if ($Result.LinkType -eq 'Symlink') {
        $kindTag += if ($Result.IsDir) { ' (Dir)' } else { ' (File)' }
        if ($Result.IsRelative) { $kindTag += ' [Relative]' }
    }

    if ($Result.Status -eq 'WhatIf') {
        Write-Host ("  " + (C $script:Pal.Amber "[WhatIf] ") + (C $script:Pal.Bold $kindTag))
        if ($Result.Replaced) {
            Write-Host ("    " + (C $script:Pal.Amber "Would replace existing link at: ") + $Result.LinkFull)
        }
        Write-Host ("    " + (C $script:Pal.Cyan 'Link   ') + (C $script:Pal.Muted "$($S.Arrow) ") + $Result.LinkFull)
        Write-Host ("    " + (C $script:Pal.Green 'Target ') + (C $script:Pal.Muted "$($S.Arrow) ") + $Result.StoredTarget)
        return
    }

    Write-Host ("  " + (C $script:Pal.Green "$($S.Check) Created ") + (C $script:Pal.Bold $kindTag))
    Write-Host ("    " + (C $script:Pal.Cyan 'Link   ') + (C $script:Pal.Muted "$($S.Arrow) ") + $Result.LinkFull)
    Write-Host ("    " + (C $script:Pal.Green 'Target ') + (C $script:Pal.Muted "$($S.Arrow) ") + $Result.StoredTarget)
}

function Select-FolderDialog {
    param(
        [string]$InitialDirectory,
        [switch]$AllowFile
    )
    Add-Type -AssemblyName System.Windows.Forms
    $owner = $null
    $dlg = $null
    try {
        $owner = New-Object System.Windows.Forms.Form
        $owner.TopMost = $true
        $owner.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
        $owner.Location = New-Object System.Drawing.Point(-32000, -32000)
        $owner.Size = New-Object System.Drawing.Size(1, 1)
        $owner.ShowInTaskbar = $false

        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.ValidateNames = $false
        $dlg.CheckFileExists = $false
        $dlg.CheckPathExists = $true
        $dlg.FileName = 'Select Folder'
        $dlg.Title = if ($AllowFile) { 'Select Target File or Folder (open folder to pick folder)' } else { 'Select Destination Folder' }
        if (-not [string]::IsNullOrWhiteSpace($InitialDirectory) -and [System.IO.Directory]::Exists($InitialDirectory)) {
            $dlg.InitialDirectory = $InitialDirectory
        }

        $res = $dlg.ShowDialog($owner)
        if ($res -ne [System.Windows.Forms.DialogResult]::OK) { return $null }

        $chosen = $dlg.FileName
        if ($AllowFile -and ([System.IO.Path]::GetFileName($chosen) -ne 'Select Folder') -and [System.IO.File]::Exists($chosen)) {
            return $chosen
        }
        return (Split-Path -Parent $chosen)
    } finally {
        if ($null -ne $dlg) { $dlg.Dispose() }
        if ($null -ne $owner) { $owner.Dispose() }
    }
}

function Format-ProcessArg {
    param([string]$Value)
    if ($null -eq $Value) { return '""' }
    return '"' + ($Value -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Invoke-ElevatedCreate {
    param(
        [string]$TargetFull,
        [string]$LinkFull,
        [switch]$UseRelative,
        [switch]$UseForce
    )
    $argParts = @(
        '-NoLogo',
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', (Format-ProcessArg $PSCommandPath),
        '-ElevatedChild',
        '-Target', (Format-ProcessArg $TargetFull),
        '-Link', (Format-ProcessArg $LinkFull)
    )
    if ($UseRelative) { $argParts += '-Relative' }
    if ($UseForce) { $argParts += '-Force' }
    $argLine = $argParts -join ' '

    try {
        $proc = Start-Process -FilePath 'powershell.exe' -ArgumentList $argLine -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ErrorAction Stop
        if ($null -ne $proc -and $proc.ExitCode -eq 0) {
            return $true
        }
        return $false
    } catch {
        return $false
    }
}

function Resolve-PrivilegeFallbackInteractive {
    param(
        [hashtable]$FailedResult,
        [string]$TargetInput,
        [string]$LinkInput,
        [switch]$UseRelative,
        [switch]$UseForce,
        [scriptblock]$ConfirmOverwrite
    )
    $S = $script:Sym
    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Amber "$($S.Cross) Symlink requires Administrator privileges or Developer Mode."))
    $isDir = $FailedResult.IsDir
    $isLocalDir = $isDir -and (-not $FailedResult.TargetFull.StartsWith('\\')) -and (-not $FailedResult.LinkFull.StartsWith('\\'))

    if ($isLocalDir) {
        Write-Host ("    " + (C $script:Pal.Cyan '[J]') + ' Create Junction instead   ' + (C $script:Pal.Violet '[E]') + ' Relaunch elevated (UAC)   ' + (C $script:Pal.Muted '[C]') + ' Cancel')
    } else {
        Write-Host ("    " + (C $script:Pal.Violet '[E]') + ' Relaunch elevated (UAC)   ' + (C $script:Pal.Muted '[C]') + ' Cancel')
    }

    $choice = (Read-Trimmed '  Choice').ToLowerInvariant()
    if ($isLocalDir -and $choice -eq 'j') {
        $jRes = New-LinkCore -TargetInput $TargetInput -LinkInput $LinkInput -Mode 'Junction' -UseForce:($UseForce -or $FailedResult.Replaced) -ConfirmOverwrite $ConfirmOverwrite
        if ($jRes.Status -eq 'Success') {
            Show-LinkResult -Result $jRes
            return $jRes
        }
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($jRes.Message)"))
        return $jRes
    }

    if ($choice -eq 'e') {
        Write-Host ("  " + (C $script:Pal.Muted 'Requesting UAC elevation...'))
        $ok = Invoke-ElevatedCreate -TargetFull $FailedResult.TargetFull -LinkFull $FailedResult.LinkFull -UseRelative:$UseRelative -UseForce:($UseForce -or $FailedResult.Replaced)
        if ($ok) {
            $elevRes = @{
                Status       = 'Success'
                LinkType     = 'Symlink'
                TargetFull   = $FailedResult.TargetFull
                LinkFull     = $FailedResult.LinkFull
                StoredTarget = $FailedResult.StoredTarget
                IsDir        = $FailedResult.IsDir
                IsRelative   = $FailedResult.IsRelative
                Replaced     = $FailedResult.Replaced
            }
            Show-LinkResult -Result $elevRes
            return $elevRes
        }
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Elevated creation failed or UAC prompt was cancelled."))
        return @{ Status = 'Error'; Message = 'Elevated creation failed or cancelled.' }
    }

    Write-Host ("  " + (C $script:Pal.Muted 'Cancelled.'))
    return @{ Status = 'Cancelled'; Message = 'Cancelled.' }
}

function Invoke-Inspect {
    param([string]$InputPath)
    $S = $script:Sym
    if ([string]::IsNullOrWhiteSpace($InputPath)) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Provide a path to inspect: sym -i <path>"))
        $script:ExitCode = 1
        return
    }
    $fullPath = Resolve-FullPath -InputPath $InputPath
    $info = Get-PathEntryInfo -Path $fullPath
    if (-not $info.Exists) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Path does not exist: $fullPath"))
        $script:ExitCode = 1
        return
    }

    $typeLabel = 'Regular File'
    $typeStyle = $script:Pal.Muted
    if ($info.IsReparse) {
        if ($info.LinkType -eq 'SymbolicLink') {
            $typeLabel = if ($info.IsDir) { 'SymbolicLink (Dir)' } else { 'SymbolicLink (File)' }
            $typeStyle = $script:Pal.Cyan
        } elseif ($info.LinkType -eq 'Junction') {
            $typeLabel = 'Junction (Dir)'
            $typeStyle = $script:Pal.Violet
        } else {
            $typeLabel = 'ReparsePoint (Other)'
            $typeStyle = $script:Pal.Amber
        }
    } elseif ($info.IsDir) {
        $typeLabel = 'Regular Directory'
    } else {
        $hlCount = Get-HardLinkCount -Path $fullPath
        if ($hlCount -gt 1) {
            $typeLabel = "HardLink ($hlCount links)"
            $typeStyle = $script:Pal.Amber
        }
    }

    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'INSPECT ') + (C $script:Pal.Muted $S.Mid) + ' ' + $fullPath)
    Write-Host ("    " + (C $script:Pal.Muted 'Type     ') + (C $typeStyle $typeLabel))

    if ($info.IsReparse -and ($info.LinkType -in @('SymbolicLink', 'Junction'))) {
        $raw = $info.RawTarget
        $resInfo = Resolve-StoredTargetPath -LinkFull $fullPath -RawTarget $raw
        $resolved = $resInfo.Resolved
        $relTag = if ($resInfo.IsRelative) { 'Relative' } else { 'Absolute' }
        $targetExists = $false
        if (-not [string]::IsNullOrWhiteSpace($resolved)) {
            $targetExists = [System.IO.File]::Exists($resolved) -or [System.IO.Directory]::Exists($resolved)
        }
        $health = if ($targetExists) {
            C $script:Pal.Green "$($S.Check) Valid"
        } else {
            C $script:Pal.Red "$($S.Cross) Broken / Dangling"
        }

        Write-Host ("    " + (C $script:Pal.Muted 'Stored   ') + "$raw " + (C $script:Pal.Dim "[$relTag]"))
        Write-Host ("    " + (C $script:Pal.Muted 'Resolved ') + $resolved)
        Write-Host ("    " + (C $script:Pal.Muted 'Health   ') + $health)
    }
    Write-Host ""
}

function Invoke-Scan {
    param([string]$InputDir)
    $S = $script:Sym
    $rootPath = if ([string]::IsNullOrWhiteSpace($InputDir)) {
        (Get-Location).ProviderPath
    } else {
        Resolve-FullPath -InputPath $InputDir
    }

    $rootInfo = Get-PathEntryInfo -Path $rootPath
    if (-not $rootInfo.Exists -or -not $rootInfo.IsDir) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Scan path is not an existing directory: $rootPath"))
        $script:ExitCode = 1
        return
    }

    $rows = New-Object 'System.Collections.Generic.List[object]'
    $queue = New-Object 'System.Collections.Generic.Queue[System.IO.DirectoryInfo]'
    $queue.Enqueue([System.IO.DirectoryInfo]::new($rootPath))

    while ($queue.Count -gt 0) {
        $curDir = $queue.Dequeue()
        $entries = $null
        try {
            $entries = $curDir.GetFileSystemInfos()
        } catch {
            continue
        }

        foreach ($entry in $entries) {
            $isReparse = (($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
            $isDir     = (($entry.Attributes -band [System.IO.FileAttributes]::Directory) -ne 0)

            if ($isReparse) {
                $entryInfo = Get-PathEntryInfo -Path $entry.FullName
                if ($entryInfo.LinkType -in @('SymbolicLink', 'Junction')) {
                    $rawTarget = $entryInfo.RawTarget
                    $resInfo = Resolve-StoredTargetPath -LinkFull $entry.FullName -RawTarget $rawTarget
                    $exists = $false
                    if (-not [string]::IsNullOrWhiteSpace($resInfo.Resolved)) {
                        $exists = [System.IO.File]::Exists($resInfo.Resolved) -or [System.IO.Directory]::Exists($resInfo.Resolved)
                    }
                    $healthStr = if ($exists) { 'Valid' } else { 'Broken' }
                    $isBroken  = (-not $exists)
                    $rows.Add([PSCustomObject]@{
                        Type     = $entryInfo.LinkType
                        Health   = $healthStr
                        IsBroken = $isBroken
                        Link     = $entry.FullName
                        Target   = if ($rawTarget) { $rawTarget } else { '(none)' }
                    })
                }
                # Never recurse into reparse directories to prevent infinite loops
                continue
            }

            if ($isDir) {
                $queue.Enqueue([System.IO.DirectoryInfo]$entry)
            }
        }
    }

    Write-Host ""
    Write-Host ("  " + (C $script:Pal.Bold 'SCAN ') + (C $script:Pal.Muted $S.Mid) + ' ' + $rootPath)
    if ($rows.Count -eq 0) {
        Write-Host ("  " + (C $script:Pal.Muted 'No symbolic links or junctions found.'))
        Write-Host ""
        return
    }

    $brokenCount = @($rows | Where-Object { $_.IsBroken }).Count
    Write-Host ("  {0} {1} {2} {3}" -f (C $script:Pal.Bold ('Type'.PadRight(14))), (C $script:Pal.Bold ('Health'.PadRight(10))), (C $script:Pal.Bold ('Link'.PadRight(42))), (C $script:Pal.Bold 'Target'))
    Write-Host ("  " + (C $script:Pal.Dim ([string]::new($S.H, 92))))

    foreach ($row in $rows) {
        $tCol = $row.Type.PadRight(14)
        $tStyle = if ($row.Type -eq 'Junction') { $script:Pal.Violet } else { $script:Pal.Cyan }
        $hIcon = if ($row.IsBroken) { "$($S.Cross) Broken" } else { "$($S.Check) Valid " }
        $hCol = $hIcon.PadRight(10)
        $hStyle = if ($row.IsBroken) { $script:Pal.Red } else { $script:Pal.Green }

        $relLink = $row.Link
        if ($relLink.StartsWith($rootPath, [System.StringComparison]::OrdinalIgnoreCase)) {
            $trimmed = $relLink.Substring($rootPath.Length).TrimStart('\')
            if ($trimmed) { $relLink = '.\' + $trimmed }
        }
        $lCol = $relLink.PadRight(42)

        Write-Host ("  {0} {1} {2} {3}" -f (C $tStyle $tCol), (C $hStyle $hCol), $lCol, (C $script:Pal.Muted $row.Target))
    }

    Write-Host ""
    $summaryColor = if ($brokenCount -gt 0) { $script:Pal.Amber } else { $script:Pal.Green }
    Write-Host ("  " + (C $summaryColor "Total: $($rows.Count)  $($S.Mid)  Broken: $brokenCount"))
    Write-Host ""
}

function Invoke-Unlink {
    param(
        [string]$InputPath,
        [switch]$DryRun
    )
    $S = $script:Sym
    if ([string]::IsNullOrWhiteSpace($InputPath)) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Provide a link path to remove: sym -u <path>"))
        $script:ExitCode = 1
        return
    }
    $fullPath = Resolve-FullPath -InputPath $InputPath
    $info = Get-PathEntryInfo -Path $fullPath
    if (-not $info.Exists) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Path does not exist: $fullPath"))
        $script:ExitCode = 1
        return
    }

    if (-not (Test-ReparseEntry -Path $fullPath)) {
        $kindLabel = if ($info.IsDir) { 'real directory' } else {
            $hlCount = Get-HardLinkCount -Path $fullPath
            if ($hlCount -gt 1) { "hardlinked file ($hlCount links)" } else { 'regular file' }
        }
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Refusing to unlink ${kindLabel}: $fullPath"))
        Write-Host ("    " + (C $script:Pal.Muted 'Only SymbolicLink and Junction entries can be removed with -Unlink.'))
        $script:ExitCode = 1
        return
    }

    if ($DryRun) {
        Write-Host ("  " + (C $script:Pal.Amber "[WhatIf] Would unlink $($info.LinkType): ") + $fullPath)
        return
    }

    try {
        Remove-ReparseOnly -Path $fullPath
        Write-Host ("  " + (C $script:Pal.Green "$($S.Check) Unlinked $($info.LinkType): ") + $fullPath)
    } catch {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Failed to unlink: $($_.Exception.Message)"))
        $script:ExitCode = 1
    }
}

function Install-SendToShortcut {
    $S = $script:Sym
    $shell = New-Object -ComObject WScript.Shell
    $sendToDir = $shell.SpecialFolders.Item('SendTo')
    $lnkPath = Join-Path $sendToDir 'Symlink (sym).lnk'

    $sc = $shell.CreateShortcut($lnkPath)
    $sc.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $sc.Arguments = "-NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -SendTo"
    $sc.WorkingDirectory = $env:USERPROFILE
    $sc.IconLocation = 'shell32.dll,263'
    $sc.Description = 'Create symlink/junction via sym'
    $sc.Save()

    Write-Host ("  " + (C $script:Pal.Green "$($S.Check) Installed SendTo shortcut: ") + $lnkPath)
}

function Uninstall-SendToShortcut {
    $S = $script:Sym
    $shell = New-Object -ComObject WScript.Shell
    $sendToDir = $shell.SpecialFolders.Item('SendTo')
    $lnkPath = Join-Path $sendToDir 'Symlink (sym).lnk'
    if ([System.IO.File]::Exists($lnkPath)) {
        [System.IO.File]::Delete($lnkPath)
        Write-Host ("  " + (C $script:Pal.Green "$($S.Check) Removed SendTo shortcut: ") + $lnkPath)
    } else {
        Write-Host ("  " + (C $script:Pal.Muted "SendTo shortcut not found: $lnkPath"))
    }
}

function Get-ClipboardFolder {
    try {
        $raw = Get-Clipboard -Raw -ErrorAction SilentlyContinue
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        $firstLine = ($raw -split "`r?`n")[0]
        $resolved = Resolve-FullPath -InputPath $firstLine
        if (-not [string]::IsNullOrWhiteSpace($resolved) -and [System.IO.Directory]::Exists($resolved)) {
            return $resolved
        }
    } catch {}
    return $null
}

function Confirm-OverwritePrompt {
    param([string]$LinkPath, [string]$LinkType)
    $S = $script:Sym
    Write-Host ("  " + (C $script:Pal.Amber "! Existing $LinkType found: ") + $LinkPath)
    $ans = (Read-Trimmed '  Replace existing link? [y/N]').ToLowerInvariant()
    return ($ans -eq 'y' -or $ans -eq 'yes')
}

function Invoke-SendToFlow {
    param([string[]]$Items)
    $S = $script:Sym
    Show-HeaderCard

    $validItems = @($Items | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object { Resolve-FullPath -InputPath $_ })
    if ($validItems.Count -eq 0) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) No items passed from SendTo."))
        $script:ExitCode = 1
        $null = Read-Trimmed '  Press Enter to close'
        return
    }

    Write-Host ("  " + (C $script:Pal.Bold "SELECTED ($($validItems.Count))"))
    foreach ($it in $validItems) {
        $info = Get-PathEntryInfo -Path $it
        $tag = if ($info.IsDir) { '[DIR]' } else { '[FILE]' }
        Write-Host ("    " + (C $script:Pal.Cyan $tag) + ' ' + $it)
    }
    Write-Host ""

    $clipDir = Get-ClipboardFolder
    if ($clipDir) {
        Write-Host ("  " + (C $script:Pal.Green 'Clipboard folder: ') + $clipDir)
        Write-Host ("  " + (C $script:Pal.Cyan '[Enter]') + ' Clipboard  ' + (C $script:Pal.Violet '[b]') + ' Browse  ' + (C $script:Pal.Violet '[d]') + ' Desktop  ' + (C $script:Pal.Violet '[h]') + ' Here (rename)  or paste path')
    } else {
        Write-Host ("  " + (C $script:Pal.Muted 'Clipboard: (no existing folder detected)'))
        Write-Host ("  " + (C $script:Pal.Violet '[b]') + ' Browse  ' + (C $script:Pal.Violet '[d]') + ' Desktop  ' + (C $script:Pal.Violet '[h]') + ' Here (rename)  or paste path')
    }

    $trimmedChoice = Read-Trimmed '  Destination'
    $lowerChoice = $trimmedChoice.ToLowerInvariant()

    $destBase = $null
    $isHereRename = $false
    if ([string]::IsNullOrWhiteSpace($trimmedChoice)) {
        if ($clipDir) {
            $destBase = $clipDir
        } else {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) No clipboard folder available; cancelled."))
            $script:ExitCode = 1
            $null = Read-Trimmed '  Press Enter to close'
            return
        }
    } elseif ($lowerChoice -eq 'b') {
        $destBase = Select-FolderDialog -InitialDirectory (Split-Path -Parent $validItems[0])
        if ([string]::IsNullOrWhiteSpace($destBase)) {
            Write-Host ("  " + (C $script:Pal.Muted 'Cancelled.'))
            return
        }
    } elseif ($lowerChoice -eq 'd') {
        $destBase = [Environment]::GetFolderPath('Desktop')
    } elseif ($lowerChoice -eq 'h') {
        $isHereRename = $true
    } else {
        $destBase = Resolve-FullPath -InputPath $trimmedChoice
    }

    $overwriteCb = {
        param($p, $t)
        Confirm-OverwritePrompt -LinkPath $p -LinkType $t
    }

    $lastCreated = $null
    $hadError = $false
    Write-Host ""

    foreach ($src in $validItems) {
        $linkTargetPath = $destBase
        if ($isHereRename) {
            $srcParent = [System.IO.Path]::GetDirectoryName($src)
            $srcLeaf   = [System.IO.Path]::GetFileName($src)
            $stem      = [System.IO.Path]::GetFileNameWithoutExtension($srcLeaf)
            $ext       = [System.IO.Path]::GetExtension($srcLeaf)
            $srcInfo   = Get-PathEntryInfo -Path $src
            $defaultName = if ($srcInfo.IsDir) { "$srcLeaf - Symlink" } else { "$stem - Symlink$ext" }
            $entered = Read-Trimmed "  New name in $srcParent [$defaultName]"
            $newName = if ([string]::IsNullOrWhiteSpace($entered)) { $defaultName } else { $entered }
            $linkTargetPath = [System.IO.Path]::Combine($srcParent, $newName)
        } elseif ($validItems.Count -gt 1 -and (-not [System.IO.Directory]::Exists($destBase))) {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Multi-item SendTo destination must be an existing folder: $destBase"))
            $hadError = $true
            break
        }

        $res = New-LinkCore -TargetInput $src -LinkInput $linkTargetPath -Mode 'Symlink' -UseRelative:$Relative -UseForce:$Force -ConfirmOverwrite $overwriteCb
        if ($res.Status -eq 'Success') {
            Show-LinkResult -Result $res
            $lastCreated = $res.LinkFull
        } elseif ($res.Status -eq 'PrivilegeDenied') {
            $fallback = Resolve-PrivilegeFallbackInteractive -FailedResult $res -TargetInput $src -LinkInput $linkTargetPath -UseRelative:$Relative -UseForce:$Force -ConfirmOverwrite $overwriteCb
            if ($fallback.Status -eq 'Success') {
                $lastCreated = $fallback.LinkFull
            } elseif ($fallback.Status -ne 'Cancelled') {
                $hadError = $true
            }
        } elseif ($res.Status -eq 'Cancelled') {
            Write-Host ("  " + (C $script:Pal.Muted $res.Message))
        } else {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($res.Message)"))
            $hadError = $true
        }
    }

    if ($hadError) { $script:ExitCode = 1 }

    Write-Host ""
    if ($null -ne $lastCreated) {
        $post = (Read-Trimmed '  [e] Reveal in Explorer   [Enter] Close').ToLowerInvariant()
        if ($post -eq 'e') {
            Reveal-InExplorer -Path $lastCreated
        }
    } else {
        $null = Read-Trimmed '  Press Enter to close'
    }
}

function Invoke-InteractiveWorkbench {
    param([string]$InitialTarget)
    $S = $script:Sym
    $overwriteCb = {
        param($p, $t)
        Confirm-OverwritePrompt -LinkPath $p -LinkType $t
    }

    $presetTarget = $InitialTarget

    while ($true) {
        Show-HeaderCard

        # 1. Target selection
        $chosenTarget = $null
        if (-not [string]::IsNullOrWhiteSpace($presetTarget)) {
            $tFull = Resolve-FullPath -InputPath $presetTarget
            $tInfo = Get-PathEntryInfo -Path $tFull
            if (-not $tInfo.Exists) {
                Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Target does not exist: $tFull"))
                $script:ExitCode = 1
                return
            }
            $chosenTarget = $tFull
            Write-Host ("  " + (C $script:Pal.Bold 'TARGET ') + $chosenTarget)
            $presetTarget = $null
        } else {
            while ($true) {
                Write-Host ("  " + (C $script:Pal.Bold '1. TARGET ') + (C $script:Pal.Muted '(paste path, [b] Browse, [q] Quit)'))
                $trimT = Read-Trimmed '  Target'
                if ($trimT -ieq 'q') { return }
                if ($trimT -ieq 'b') {
                    $picked = Select-FolderDialog -InitialDirectory (Get-Location).ProviderPath -AllowFile
                    if ([string]::IsNullOrWhiteSpace($picked)) { continue }
                    $trimT = $picked
                }
                $tFull = Resolve-FullPath -InputPath $trimT
                $tInfo = Get-PathEntryInfo -Path $tFull
                if (-not [string]::IsNullOrWhiteSpace($tFull) -and $tInfo.Exists) {
                    $chosenTarget = $tFull
                    break
                }
                Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Path does not exist: $tFull"))
            }
        }

        $targetInfo = Get-PathEntryInfo -Path $chosenTarget
        $targetLeaf = Split-Path -Leaf $chosenTarget

        # 2. Destination selection
        $clipDir = Get-ClipboardFolder
        $defaultDest = if (-not [string]::IsNullOrWhiteSpace($InitialTarget)) {
            (Get-Location).ProviderPath
        } elseif ($clipDir) {
            $clipDir
        } else {
            (Get-Location).ProviderPath
        }
        $InitialTarget = $null

        while ($true) {
            Write-Host ""
            Write-Host ("  " + (C $script:Pal.Bold '2. DESTINATION ') + (C $script:Pal.Muted '([Enter] default, [b] Browse, [d] Desktop, or path)'))
            Write-Host ("     " + (C $script:Pal.Muted "Default: $defaultDest"))
            $trimD = Read-Trimmed '  Link / Folder'
            if ($trimD -ieq 'q') { return }

            if ([string]::IsNullOrWhiteSpace($trimD)) {
                $chosenDest = $defaultDest
                break
            } elseif ($trimD -ieq 'b') {
                $chosenDest = Select-FolderDialog -InitialDirectory $defaultDest
                if (-not [string]::IsNullOrWhiteSpace($chosenDest)) { break }
            } elseif ($trimD -ieq 'd') {
                $chosenDest = [Environment]::GetFolderPath('Desktop')
                break
            } else {
                $chosenDest = Resolve-FullPath -InputPath $trimD
                if (-not [string]::IsNullOrWhiteSpace($chosenDest)) { break }
            }
        }

        # Resolve final preview link path (apply folder auto-append preview)
        $previewLink = $chosenDest
        $destProbe = Get-PathEntryInfo -Path $chosenDest
        if ($destProbe.Exists -and $destProbe.IsDir) {
            $shouldAppend = $true
            if ($destProbe.IsReparse) {
                $probeRes = Resolve-StoredTargetPath -LinkFull $chosenDest -RawTarget $destProbe.RawTarget
                $probeValid = (-not [string]::IsNullOrWhiteSpace($probeRes.Resolved)) -and ([System.IO.Directory]::Exists($probeRes.Resolved))
                $sameLeaf = ([System.IO.Path]::GetFileName($chosenDest) -ieq [System.IO.Path]::GetFileName($chosenTarget))
                if ($Force -or (-not $probeValid) -or $sameLeaf) { $shouldAppend = $false }
            }
            if ($shouldAppend -and (-not [string]::IsNullOrWhiteSpace($targetLeaf))) {
                $previewLink = [System.IO.Path]::Combine($chosenDest, $targetLeaf)
            }
        }

        # 3. Link type toggle
        $curMode = if ($Junction) { 'Junction' } elseif ($HardLink) { 'HardLink' } else { 'Symlink' }
        $curRel  = [bool]$Relative
        while ($true) {
            Write-Host ""
            $relTag = if ($curMode -eq 'Symlink') {
                if ($curRel) { C $script:Pal.Green 'ON' } else { C $script:Pal.Muted 'OFF' }
            } else {
                C $script:Pal.Dim 'N/A'
            }
            Write-Host ("  " + (C $script:Pal.Bold '3. MODE: ') + (C $script:Pal.Cyan $curMode) + '   ' + (C $script:Pal.Muted 'Relative: ') + $relTag)
            Write-Host ("     " + (C $script:Pal.Cyan '[s]') + ' Symlink  ' + (C $script:Pal.Violet '[j]') + ' Junction  ' + (C $script:Pal.Amber '[hl]') + ' HardLink  ' + (C $script:Pal.Green '[r]') + ' Toggle Relative  ' + (C $script:Pal.Muted '[Enter] Continue'))
            $modeIn = (Read-Trimmed '  Mode').ToLowerInvariant()
            if ([string]::IsNullOrWhiteSpace($modeIn)) { break }
            elseif ($modeIn -eq 's') { $curMode = 'Symlink' }
            elseif ($modeIn -eq 'j') {
                if (-not $targetInfo.IsDir) {
                    Write-Host ("  " + (C $script:Pal.Amber '! Junctions only work on directories.'))
                } else {
                    $curMode = 'Junction'; $curRel = $false
                }
            }
            elseif ($modeIn -eq 'hl') {
                if ($targetInfo.IsDir) {
                    Write-Host ("  " + (C $script:Pal.Amber '! Hard links only work on files.'))
                } else {
                    $curMode = 'HardLink'; $curRel = $false
                }
            }
            elseif ($modeIn -eq 'r') {
                if ($curMode -ne 'Symlink') {
                    Write-Host ("  " + (C $script:Pal.Amber '! Relative paths apply to Symlinks only.'))
                } else {
                    $curRel = -not $curRel
                }
            }
            elseif ($modeIn -eq 'q') { return }
        }

        # 4. Unmistakable preview
        $storedPreview = $chosenTarget
        $relWarn = $null
        if ($curMode -eq 'Symlink' -and $curRel) {
            $relPreview = Get-RelativeLinkTarget -LinkFull $previewLink -TargetFull $chosenTarget
            if ($relPreview.Success) {
                $storedPreview = $relPreview.RelativePath
            } else {
                $relWarn = $relPreview.Error
            }
        }

        Write-Host ""
        Write-Host ("  " + (C $script:Pal.Cyan 'NEW Link    ') + (C $script:Pal.Bold $previewLink) + ' ' + (C $script:Pal.Dim "($curMode)"))
        Write-Host ("  " + (C $script:Pal.Muted "    $($S.Arrow) points to $($S.Arrow)"))
        Write-Host ("  " + (C $script:Pal.Green 'REAL Target ') + (C $script:Pal.Bold $storedPreview))
        if ($relWarn) {
            Write-Host ("  " + (C $script:Pal.Amber "! $relWarn"))
        }
        Write-Host ""

        $confirm = (Read-Trimmed '  Create link? [Y/n]').ToLowerInvariant()
        if ($confirm -eq 'n' -or $confirm -eq 'no') {
            Write-Host ("  " + (C $script:Pal.Muted 'Cancelled.'))
            continue
        }

        $res = New-LinkCore -TargetInput $chosenTarget -LinkInput $chosenDest -Mode $curMode -UseRelative:$curRel -UseForce:$Force -DryRun:$WhatIf -ConfirmOverwrite $overwriteCb
        $createdLink = $null
        if ($res.Status -eq 'Success' -or $res.Status -eq 'WhatIf') {
            Show-LinkResult -Result $res
            if ($res.Status -eq 'Success') {
                $createdLink = $res.LinkFull
                if ($Reveal) { Reveal-InExplorer -Path $createdLink }
            }
        } elseif ($res.Status -eq 'PrivilegeDenied') {
            $fallback = Resolve-PrivilegeFallbackInteractive -FailedResult $res -TargetInput $chosenTarget -LinkInput $chosenDest -UseRelative:$curRel -UseForce:$Force -ConfirmOverwrite $overwriteCb
            if ($fallback.Status -eq 'Success') {
                $createdLink = $fallback.LinkFull
                if ($Reveal) { Reveal-InExplorer -Path $createdLink }
            }
        } elseif ($res.Status -eq 'Cancelled') {
            Write-Host ("  " + (C $script:Pal.Muted $res.Message))
        } else {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($res.Message)"))
        }

        # 5. Post-action bar
        while ($true) {
            Write-Host ""
            Write-Host ("  " + (C $script:Pal.Muted '[Enter/q] Exit') + '  ' + (C $script:Pal.Cyan '[n] New') + '  ' + (C $script:Pal.Violet '[e] Reveal') + '  ' + (C $script:Pal.Green '[i] Inspect') + '  ' + (C $script:Pal.Amber '[?] Help'))
            $post = (Read-Trimmed '  Action').ToLowerInvariant()
            if ([string]::IsNullOrWhiteSpace($post) -or $post -eq 'q') { return }
            elseif ($post -eq 'n') { break }
            elseif ($post -eq 'e') {
                if ($createdLink) { Reveal-InExplorer -Path $createdLink }
                else { Write-Host ("  " + (C $script:Pal.Muted 'No created link to reveal.')) }
            }
            elseif ($post -eq 'i') {
                if ($createdLink) { Invoke-Inspect -InputPath $createdLink }
                else { Write-Host ("  " + (C $script:Pal.Muted 'No created link to inspect.')) }
            }
            elseif ($post -eq '?') {
                Show-HelpCheatSheet
            }
        }
    }
}

function Main {
    $S = $script:Sym

    # 1. Help routing
    if ($Help) {
        Show-HelpCheatSheet
        return
    }
    if ($null -ne $PosArgs) {
        foreach ($arg in $PosArgs) {
            if ($arg -in @('--help', '-help', '/?', '-?', '/h', '-h')) {
                Show-HelpCheatSheet
                return
            }
        }
    }

    # 2. Validate mutually exclusive creation flags early
    $modeCount = 0
    if ($Junction) { $modeCount++ }
    if ($HardLink) { $modeCount++ }
    if ($modeCount -gt 1) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Cannot combine -Junction and -HardLink."))
        $script:ExitCode = 1
        return
    }
    if ($Junction -and $Relative) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Cannot combine -Junction with -Relative."))
        $script:ExitCode = 1
        return
    }
    if ($HardLink -and $Relative) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Cannot combine -HardLink with -Relative."))
        $script:ExitCode = 1
        return
    }

    # 3. Elevated child (silent execution for UAC relaunch)
    if ($ElevatedChild) {
        $res = New-LinkCore -TargetInput $Target -LinkInput $Link -Mode 'Symlink' -UseRelative:$Relative -UseForce:$Force
        if ($res.Status -ne 'Success') {
            $script:ExitCode = 1
        }
        return
    }

    # 4. Install / Uninstall SendTo
    if ($InstallSendTo) {
        Install-SendToShortcut
        return
    }
    if ($UninstallSendTo) {
        Uninstall-SendToShortcut
        return
    }

    # 5. Diagnostics (-Inspect, -Scan, -Unlink)
    $pos0 = if ($null -ne $PosArgs -and $PosArgs.Count -gt 0) { $PosArgs[0] } else { $null }
    if ($Inspect) {
        $inspectPath = if (-not [string]::IsNullOrWhiteSpace($pos0)) { $pos0 } elseif (-not [string]::IsNullOrWhiteSpace($Link)) { $Link } else { $Target }
        Invoke-Inspect -InputPath $inspectPath
        return
    }
    if ($Scan) {
        $scanDir = if (-not [string]::IsNullOrWhiteSpace($pos0)) { $pos0 } elseif (-not [string]::IsNullOrWhiteSpace($Target)) { $Target } else { $null }
        Invoke-Scan -InputDir $scanDir
        return
    }
    if ($Unlink) {
        $unlinkPath = if (-not [string]::IsNullOrWhiteSpace($pos0)) { $pos0 } elseif (-not [string]::IsNullOrWhiteSpace($Link)) { $Link } else { $Target }
        Invoke-Unlink -InputPath $unlinkPath -DryRun:$WhatIf
        return
    }

    # 6. Explorer SendTo mode
    if ($SendTo) {
        Invoke-SendToFlow -Items $PosArgs
        return
    }

    # Coalesce 1 positional + 1 named arg before Direct CLI routing
    $posCount = if ($null -eq $PosArgs) { 0 } else { $PosArgs.Count }
    if (-not $Target -and $Link -and $posCount -eq 1) { $Target = $PosArgs[0]; $posCount = 0 }
    if ($Target -and -not $Link -and $posCount -eq 1) { $Link = $PosArgs[0]; $posCount = 0 }

    # 7. Direct CLI mode (both -Target & -Link OR 2 positional args)
    $mode = if ($Junction) { 'Junction' } elseif ($HardLink) { 'HardLink' } else { 'Symlink' }
    if (-not [string]::IsNullOrWhiteSpace($Target) -and -not [string]::IsNullOrWhiteSpace($Link)) {
        $res = New-LinkCore -TargetInput $Target -LinkInput $Link -Mode $mode -UseRelative:$Relative -UseForce:$Force -DryRun:$WhatIf
        if ($res.Status -eq 'Success' -or $res.Status -eq 'WhatIf') {
            Show-LinkResult -Result $res
            if ($Reveal -and $res.Status -eq 'Success') { Reveal-InExplorer -Path $res.LinkFull }
        } elseif ($res.Status -eq 'PrivilegeDenied') {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($res.Message)"))
            Write-Host ("    " + (C $script:Pal.Muted 'Hint: Use -Junction for folders, enable Windows Developer Mode, or run from an elevated terminal.'))
            $script:ExitCode = 1
        } else {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($res.Message)"))
            $script:ExitCode = 1
        }
        return
    }

    if ($posCount -eq 2 -and [string]::IsNullOrWhiteSpace($Target) -and [string]::IsNullOrWhiteSpace($Link)) {
        $res = New-LinkCore -TargetInput $PosArgs[0] -LinkInput $PosArgs[1] -Mode $mode -UseRelative:$Relative -UseForce:$Force -DryRun:$WhatIf -IsPositional2Arg
        if ($res.Status -eq 'Success' -or $res.Status -eq 'WhatIf') {
            Show-LinkResult -Result $res
            if ($Reveal -and $res.Status -eq 'Success') { Reveal-InExplorer -Path $res.LinkFull }
        } elseif ($res.Status -eq 'PrivilegeDenied') {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($res.Message)"))
            Write-Host ("    " + (C $script:Pal.Muted 'Hint: Use -Junction for folders, enable Windows Developer Mode, or run from an elevated terminal.'))
            $script:ExitCode = 1
        } else {
            Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) $($res.Message)"))
            $script:ExitCode = 1
        }
        return
    }

    if ($posCount -gt 2) {
        Write-Host ("  " + (C $script:Pal.Red "$($S.Cross) Unexpected extra arguments. Expected: sym <target> <link>"))
        $script:ExitCode = 1
        return
    }

    # 8. 1-Arg CLI or Bare interactive workbench
    $initialTarget = if (-not [string]::IsNullOrWhiteSpace($Target)) { $Target } elseif ($posCount -eq 1) { $PosArgs[0] } else { $null }
    Invoke-InteractiveWorkbench -InitialTarget $initialTarget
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
