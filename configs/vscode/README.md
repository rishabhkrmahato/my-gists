[← Back to `my-gists` Index](../../README.md)

# VS Code AMOLED Zero-AI Setup

Pure-black (`#000000`) AMOLED customization on top of **GitHub Dark Default** + **Symbols** icons, with AI/chat/telemetry disabled and Markdown files opening in preview by default (keeping Git diffs as text).

---

## Prerequisites

- Install **`Cascadia Code`** and **`CaskaydiaCove NF`** (from [Nerd Fonts Releases](https://github.com/ryanoasis/nerd-fonts/releases)) so editor ligatures and terminal glyphs render cleanly.

---

## 1. Install Extensions

Install extensions **first** so the theme, icon pack, and formatters exist before loading `settings.json`. Run in PowerShell from `configs/vscode/`:

```powershell
Get-Content extensions.txt | ForEach-Object { code --install-extension $_ }
```

---

## 2. Copy `settings.json`

Copy `settings.json` to:

- `%APPDATA%\Code\User\settings.json`

> [!NOTE]
> **Heads-Up (Opinionated Defaults):**
> * `settings.json` sets `"explorer.confirmDelete": false` and `"explorer.confirmDragAndDrop": false` for fast file operations, with manual save (`Ctrl+S`) and manual format (`Shift+Alt+F`) instead of auto-save/format-on-save.
> * `extensions.txt` includes language extensions like Kotlin and Python—feel free to trim any lines you don't need before running Step 1.
