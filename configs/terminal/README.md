[← Back to my-gists Index](../../README.md)

# Windows Terminal + Starship + Shell Profiles

AMOLED Minimal Windows Terminal configuration paired with a clean Starship prompt, PowerShell 7 (`PSReadLine` + `OSC 9;9` pane path inheritance + `slug` helper), and Git Bash profiles.

---

## Prerequisites

1. **Font:** Install **Cascadia Code Nerd Font** (`CaskaydiaCove NF`) so prompt glyphs and icons render properly.
2. **Starship:** Install via `winget` in PowerShell:
   ```powershell
   winget install Starship.Starship
   ```

---

## Target Paths (Windows)

Copy each file to its corresponding location:

- `settings.json` → `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`
- `starship.toml` → `%USERPROFILE%\.config\starship.toml`
- `Microsoft.PowerShell_profile.ps1` → `$PROFILE` (PowerShell 7)
- `.bashrc` & `.bash_profile` → `%USERPROFILE%\` (Git Bash)
