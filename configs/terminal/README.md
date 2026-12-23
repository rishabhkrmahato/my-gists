[← Back to `my-gists` Index](../../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=configs/terminal/README.md)

# Windows Terminal + Starship + Shell Profiles

AMOLED Minimal [Windows Terminal](https://github.com/microsoft/terminal) configuration paired with a clean [Starship](https://starship.rs/) (cross-shell prompt), [PowerShell 7](https://github.com/PowerShell/PowerShell) (`pwsh`; [PSReadLine](https://github.com/PowerShell/PSReadLine) + `OSC 9;9` pane path inheritance), and [Git for Windows](https://git-scm.com/download/win) (Git Bash) profiles.

*(Pairs with [`Flash Thoughts & Windows PATH Toolkit`](../../guides/windows-path-toolkit.md) and `;;slug` / `;;rnd` in [`Windows Text Expander`](../../guides/windows-text-expander.md).)*

---

## Prerequisites

1. **Windows Terminal** *(built into Windows 11; on Windows 10 install via [WinGet](https://learn.microsoft.com/windows/package-manager/winget/), Windows Package Manager, and launch once so `LocalState\` exists)*.
2. **PowerShell 7** (`pwsh`).
3. **Git for Windows** *(for the Git Bash profile; [`settings.json`](./settings.json) assumes the default `C:\Program Files\Git\` install path)*.
4. **Cascadia Code Nerd Font (`CaskaydiaCove NF`):** Download **`CascadiaCode.zip`** from [Nerd Fonts Releases](https://github.com/ryanoasis/nerd-fonts/releases), unzip it, select the `.ttf` files → Right-click → **Install** so prompt glyphs and icons render properly.
5. **Starship.**

```powershell
# winget install --id Microsoft.WindowsTerminal -e  # Windows 10 only (built into Windows 11)
winget install --id Microsoft.PowerShell -e
winget install --id Git.Git -e
winget install --id Starship.Starship -e
```

> [!IMPORTANT]
> **Close and reopen your terminal** after installing so Windows loads the updated `PATH` and fonts.

---

## Target Paths & Files

Copy each file to its corresponding Windows location (launch Windows Terminal once first so `LocalState\` exists, and **back up any existing `settings.json` first**):

- [`settings.json`](./settings.json) → `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`
  *(Tuned with `font.size: 14` + `cellHeight: "1.2"` so [`prv`](../../guides/website-live-preview.md)'s 18–20 row QR + hotkeys fit inside default 50% Quake Mode without manual `Ctrl+-` zooming.)*
  *(`Ctrl+V` is unbound from Windows Terminal so PSReadLine handles multi-line pastes cleanly; `Ctrl+Shift+V` and `Shift+Insert` remain Terminal paste defaults for CMD/other shells.)*
- [`starship.toml`](./starship.toml) → `%USERPROFILE%\.config\starship.toml`
- [`Microsoft.PowerShell_profile.ps1`](./Microsoft.PowerShell_profile.ps1) → `$PROFILE` *(PowerShell 7 `pwsh`)*
- [`.bashrc`](./.bashrc) & [`.bash_profile`](./.bash_profile) → `%USERPROFILE%\` *(Git Bash)*

<details>
<summary>One-Command Fresh-PC Install (run in PowerShell 7 / pwsh)</summary>

Backs up any existing Windows Terminal `settings.json` and `$PROFILE` (if present), creates `.config` and the PowerShell 7 `$PROFILE` directory, and downloads all 5 config/profile files straight from `raw.githubusercontent.com`:

```powershell
$base = 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/configs/terminal'
$wtDir = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState'
$wtCfg = Join-Path $wtDir 'settings.json'
New-Item -ItemType Directory -Force -Path $wtDir, "$env:USERPROFILE\.config", (Split-Path $PROFILE) | Out-Null
if (Test-Path $wtCfg) { Copy-Item $wtCfg "$wtCfg.bak" -Force }
if (Test-Path $PROFILE) { Copy-Item $PROFILE "$PROFILE.bak" -Force }
Invoke-WebRequest -UseBasicParsing "$base/settings.json" -OutFile $wtCfg
Invoke-WebRequest -UseBasicParsing "$base/starship.toml" -OutFile "$env:USERPROFILE\.config\starship.toml"
Invoke-WebRequest -UseBasicParsing "$base/Microsoft.PowerShell_profile.ps1" -OutFile $PROFILE
Invoke-WebRequest -UseBasicParsing "$base/.bashrc" -OutFile "$env:USERPROFILE\.bashrc"
Invoke-WebRequest -UseBasicParsing "$base/.bash_profile" -OutFile "$env:USERPROFILE\.bash_profile"
```

</details>

<details>
<summary>Troubleshooting: PowerShell blocks profile on startup (ExecutionPolicy)</summary>

If PowerShell 7 refuses to run `$PROFILE` on startup, allow local scripts for your user account once (run inside `pwsh`, not Windows PowerShell 5.1):

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

</details>
