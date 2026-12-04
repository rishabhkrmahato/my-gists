[← Back to my-gists Index](../../README.md)

# VS Code AMOLED Zero-AI Setup

Pure-black (`#000000`) AMOLED customization on top of **GitHub Dark Default** + **Symbols** icons, with AI/chat/telemetry disabled and Markdown files opening in preview by default (keeping Git diffs as text).

---

## Target Path (Windows)

- `settings.json` → `%APPDATA%\Code\User\settings.json`

---

## Install Extensions

Run in PowerShell from `configs/vscode/`:

```powershell
Get-Content extensions.txt | ForEach-Object { code --install-extension $_ }
```
