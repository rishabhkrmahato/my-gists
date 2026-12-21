[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-symlink-maker.md)

# Windows Symlink Maker (`sym`)

A Windows PowerShell 5.1+ TrueColor CLI and Explorer `SendTo` workbench for NTFS **Symbolic Links**, **Directory Junctions**, and **Hard Links**—without `mklink` argument-order traps.

Direct script: [`scripts/sym.ps1`](../scripts/sym.ps1)

Prerequisites: Windows PowerShell 5.1+ (built-in), NTFS volume, and Admin or Windows Developer Mode (symlinks only; not required for junctions or hard links).

---

## Why `sym` Exists

* **Consistent `target → link` order:** Always `<existing-target> <new-link>` (like `ln -s`), with a built-in **swap-guard** that catches reversed arguments before touching disk.
* **Developer Mode in PS 5.1:** PowerShell 5.1's `New-Item -ItemType SymbolicLink` ignores Windows Developer Mode (`AllowDevelopmentWithoutDevLicense`) and demands elevation. `sym` calls Win32 `CreateSymbolicLinkW` directly with `SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE` (`0x2`) and marshals the 1-byte `BOOLEAN` return properly.
* **Verbatim relative symlinks:** Computes PS 5.1-safe relative targets (`-r`) and stores them verbatim instead of expanding to absolute paths.
* **Non-destructive safety:** `-Force` and `-Unlink` only ever remove `SymbolicLink` or `Junction` reparse points—and delete directory links via `[System.IO.Directory]::Delete($path, $false)` so real files, real folders, hardlinks, and target contents are never touched.

---

## Setup

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads sym.ps1, writes sym.cmd, adds PATH)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
New-Item -ItemType Directory -Path $bin -Force | Out-Null
Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/sym.ps1' -OutFile (Join-Path $bin 'sym.ps1')
$cmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0sym.ps1`" %*`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'sym.cmd'), $cmd, $utf8NoBom)

$entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
if ($entries -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $bin) -join ';'), 'User')
}
```

Close and reopen your terminal so Windows loads the updated `PATH`.

</details>

1. Or manually place [`sym.ps1`](../scripts/sym.ps1) in `%USERPROFILE%\Documents\GitHub\_bin\` alongside a 2-line `sym.cmd` wrapper:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0sym.ps1" %*
```

2. *(Optional)* Register Explorer right-click **SendTo** (`Symlink (sym)`):

```powershell
sym -InstallSendTo
```

On Windows 11, use **Shift + Right-click** (or **Right-click → Show more options**) → **Send to → Symlink (sym)**. When invoked from **SendTo**, `sym` auto-detects any folder path currently on your clipboard so pressing `Enter` links the selected items straight into it. Run `sym -UninstallSendTo` to remove the shortcut. *(Pairs well with [`tre`](./windows-folder-snapshotter.md), which also uses `_bin\` and Explorer `SendTo`.)*

---

## Common CLI Recipes

<!-- copy: lines -->
```powershell
# Launch the interactive workbench (target -> destination -> mode -> preview)
sym

# Create a file or folder symlink (auto-appends leaf name if destination is an existing folder)
sym .\config\settings.json C:\Users\you\.config\settings.json
sym .\Assets D:\Links\

# Store a relative symlink (same drive/root required)
sym -r .\src\app.js .\dist\app.js

# Create a Directory Junction (local folders only, no Admin or Dev Mode needed)
sym -j D:\Data\Vault C:\Vault

# Create an NTFS file Hard Link (same volume, no Admin needed)
sym -hl .\notes.txt .\notes-mirror.txt

# Preview without writing, or reveal the created link in File Explorer
sym -WhatIf .\a.txt .\b.txt
sym -e .\a.txt .\b.txt

# Inspect health, loop-safe scan a tree, or safely unlink
sym -i .\dist\app.js
sym -Scan C:\Projects
sym -u C:\Vault
```

---

## Developer Mode vs. Junctions

| Link Type | Scope | Elevation / Dev Mode | Relative Paths |
| :--- | :--- | :--- | :--- |
| **Symbolic Link** (default) | Files, folders, UNC paths | Admin **or** Windows Developer Mode (`ON`) | Yes (`-r`) |
| **Directory Junction** (`-j`) | Local NTFS folders only | **None required** | No (always absolute) |
| **Hard Link** (`-hl`) | Files on the same NTFS volume | **None required** | N/A (inode alias) |

* If you run `sym` on a standard account without Developer Mode, interactive and `-SendTo` modes offer a one-key fallback to **`[J]` create a Junction** (for local folders) or **`[E]` relaunch elevated via UAC**.
* Enable Developer Mode once in **Windows Settings → System → For developers → Developer Mode** for friction-free unprivileged symlinks.
