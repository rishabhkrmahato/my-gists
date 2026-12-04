[← Back to `my-gists` Index](../../README.md)

# Windows Terminal + Starship + Shell Profiles

AMOLED Minimal Windows Terminal configuration paired with a clean Starship prompt, PowerShell 7 (`PSReadLine` + `OSC 9;9` pane path inheritance + `slug` helper), and Git Bash profiles.

---

## Prerequisites

1. **PowerShell 7:**
   ```powershell
   winget install --id Microsoft.PowerShell -e
   ```
2. **Git for Windows** *(for the Git Bash profile)*:
   ```powershell
   winget install --id Git.Git -e
   ```
3. **Font:** Download **`CascadiaCode.zip`** from [Nerd Fonts Releases](https://github.com/ryanoasis/nerd-fonts/releases) and install **Cascadia Code Nerd Font** (`CaskaydiaCove NF`) so prompt glyphs and icons render properly.
4. **Starship:**
   ```powershell
   winget install --id Starship.Starship -e
   ```

---

## Target Paths (Windows)

Copy each file to its corresponding location:

- `settings.json` → `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`
- `starship.toml` → `%USERPROFILE%\.config\starship.toml`
- `Microsoft.PowerShell_profile.ps1` → `$PROFILE` (PowerShell 7)
- `.bashrc` & `.bash_profile` → `%USERPROFILE%\` (Git Bash)

> [!NOTE]
> **Fresh Windows Install:**
> * Run this in **PowerShell 7 (`pwsh`)** *(not Windows PowerShell 5.1)* to create the config and profile parent directories first if they don't exist yet:
>   ```powershell
>   New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.config", (Split-Path $PROFILE) | Out-Null
>   ```
> * If PowerShell 7 blocks your profile on startup, allow local scripts once:
>   ```powershell
>   Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
>   ```
