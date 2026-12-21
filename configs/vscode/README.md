[← Back to `my-gists` Index](../../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=configs/vscode/README.md)

# VS Code AMOLED Zero-AI Setup

Pure-black (`#000000`) AMOLED customization on top of **[GitHub Dark Default](https://marketplace.visualstudio.com/items?itemName=GitHub.github-vscode-theme)** (GitHub Theme extension) + **[Symbols](https://marketplace.visualstudio.com/items?itemName=miguelsolorio.symbols)** (file icon pack) icons, with AI/chat/telemetry disabled and Markdown files opening in preview by default (keeping Git diffs as text).

---

## Prerequisites

1. **[Visual Studio Code](https://code.visualstudio.com/):** Install via [WinGet](https://learn.microsoft.com/windows/package-manager/winget/) (Windows Package Manager), launch VS Code once so `%APPDATA%\Code\User\` is created, then **close and reopen your terminal** so `code` is on `PATH`:
   ```powershell
   winget install --id Microsoft.VisualStudioCode -e
   ```
2. **Fonts:** Install **[Cascadia Code](https://github.com/microsoft/cascadia-code/releases)** (for editor ligatures) and **`CaskaydiaCove NF`** (`CascadiaCode.zip` from [Nerd Fonts Releases](https://github.com/ryanoasis/nerd-fonts/releases) for integrated terminal glyphs—the same Nerd Font used in [Windows Terminal + Starship](../terminal/README.md)).

---

## 1. Install Extensions

Install extensions **first** from [`extensions.txt`](./extensions.txt) so the theme, icon pack, and formatters exist before loading `settings.json`.

**Fresh PC (no repo clone needed, PowerShell):**
```powershell
(Invoke-RestMethod -UseBasicParsing 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/configs/vscode/extensions.txt') -split '\r?\n' | Where-Object { $_ } | ForEach-Object { code --install-extension $_ }
```

**From a local clone (`configs/vscode/`):**
```powershell
Get-Content extensions.txt | ForEach-Object { code --install-extension $_ }
```

---

## 2. Apply `settings.json`

Copy [`settings.json`](./settings.json) to `%APPDATA%\Code\User\settings.json` (**back up any existing `settings.json` first**):

**Fresh PC (no repo clone needed, PowerShell):**
```powershell
New-Item -ItemType Directory -Force -Path "$env:APPDATA\Code\User" | Out-Null
Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/configs/vscode/settings.json' -OutFile "$env:APPDATA\Code\User\settings.json"
```

> [!NOTE]
> **Heads-Up (Opinionated Defaults):**
> * `*.md` files open in rendered **Preview** by default; **double-clicking** inside the preview (or using the tab-bar toggle) switches straight to the raw editor.
> * `settings.json` sets `"explorer.confirmDelete": false` and `"explorer.confirmDragAndDrop": false` for fast file operations, with manual save (`Ctrl+S`) and manual format (`Shift+Alt+F`) instead of auto-save/format-on-save.
> * [`extensions.txt`](./extensions.txt) includes language extensions like Kotlin and Python—trim any lines you don't need if installing from a local copy.
