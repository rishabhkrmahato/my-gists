# Project: my-gists

**Goal:** Compact repository of practical Windows, Android/Termux, and Web guides, zero-dependency Python helper scripts, and terminal/editor configs. Consumed directly via GitHub markdown/raw links and local scripts.

**Stack & Build:** Markdown guides, Python 3 stdlib & PowerShell 5.1 scripts (`guides/` + `scripts/`), Windows/Termux CLI & editor setups (`configs/`). No CI/CD or build step.

## Key Files

- `README.md` — Central index (3 tables: Guides & Setups, Scripts & Workflows, Configs) with `Entries-8` badge.
- `guides/yt-dlp-windows.md` — Native Windows `yt-dlp` + `Gyan.FFmpeg` + `Deno` (`winget`) highest-bitrate non-DRC setup.
- `guides/whatsapp-media-date-fix.md` — Android Termux + `ExifTool` + `Perl` in-place media timestamp recovery.
- `guides/micro-tools.md` — Pocket handbook of native CLI one-liners & lightweight FOSS utilities.
- `guides/bookmarks-to-txt-csv.md` & `scripts/bookmarks-to-txt-csv.py` — Zero-dependency Netscape bookmark HTML -> `.txt` & Excel-safe UTF-8 BOM `.csv` converter.
- `guides/imdb-id-clipboard.md` & `scripts/imdb-id-clipboard.py` — Windows `ctypes` clipboard watcher extracting `tt`/`nm` IMDb IDs.
- `guides/ai-workflow.md`, `scripts/ctx.ps1` & `scripts/export-diff.ps1` — Dual-Agent AI Workflow guide (`Web Architect` + `Local Builder`) and sanitized PowerShell 5.1 context/diff helpers.
- `configs/terminal/` — AMOLED Minimal Windows Terminal `settings.json`, `starship.toml`, PowerShell 7 `$PROFILE`, Git Bash `.bashrc`/`.bash_profile`, and `README.md`.
- `configs/vscode/` — AMOLED zero-AI `settings.json`, `extensions.txt`, and `README.md`.
- `.gitignore` & `upcoming!/` — Gitignores `/upcoming!/` for WIP drafts (`meme_renamer.py` locally).

## Env / Secrets (Names Only)

None

## Current State & Quirks

- **HEAD:** `9af4b79` (`Add LICENSE file with MIT License`); no tags or workflows.
- **Badge Sync Quirk:** `README.md` contains explicit comment reminders to manually update the `Entries-X` shields.io badge whenever indexed entries are added or removed.
- **Manual Snapshot Scripts:** `scripts/ctx.ps1` and `scripts/export-diff.ps1` are sanitized manual backup snapshots of the live `_bin\` runtime scripts on `PATH`.
- **Script Constraints:** Python scripts avoid third-party `pip` packages (`scripts/imdb-id-clipboard.py` enforces `sys.platform == "win32"`); PowerShell scripts maintain Windows PowerShell 5.1 compatibility.

## Next Up (Queue)

- Graduate or clean up WIP items in `upcoming!/`.
