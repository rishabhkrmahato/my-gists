# Project: my-gists

**Goal:** Compact repository of practical Windows, Android/Termux, and Web guides, zero-dependency Python helper scripts, and terminal/editor configs. Consumed directly via GitHub markdown/raw links and local scripts.

**Stack & Build:** Markdown guides, Python 3 stdlib & PowerShell 5.1 scripts (`guides/` + `scripts/`), Windows/Termux CLI & editor setups (`configs/`), SVG cover (`assets/`). No CI/CD or build step.

## Key Files

- `README.md` — Book-style chapter index (`I. Field Guides`, `II. Scripts & Workflows`, `III. Machine Setups`, `Colophon`) with `Entries-7` badge and `assets/banner.svg` cover.
- `assets/banner.svg` — Minimalist AMOLED book-cover SVG (`960x220`) using system font fallbacks.
- `guides/yt-dlp-windows.md` — Native Windows `yt-dlp` + `Gyan.FFmpeg` + `Deno` (`winget`) highest-bitrate non-DRC setup (`-Encoding Ascii` config).
- `guides/whatsapp-media-date-fix.md` — Android Termux + `ExifTool` + `Perl` in-place media timestamp recovery.
- `guides/bookmarks-to-txt-csv.md` & `scripts/bookmarks-to-txt-csv.py` — Zero-dependency Netscape bookmark HTML -> `.txt` & Excel-safe UTF-8 BOM `.csv` converter (handles unquoted spaced paths & microsecond timestamps).
- `guides/imdb-id-clipboard.md` & `scripts/imdb-id-clipboard.py` — Windows `ctypes` clipboard watcher extracting `tt`/`nm` IMDb IDs (supports locale prefixes; skips multi-word text).
- `guides/ai-workflow.md`, `scripts/ctx.ps1` & `scripts/export-diff.ps1` — Dual-Agent AI Workflow guide (`Web Architect` + `Local Builder` / `Antigravity App`, Smart Routing, Escalation Gate, chunked single-file Blueprint template, **Pinned Clipboard Prompts**, and 4 templates) and matching PowerShell 5.1 sibling CLI tools (`-Menu` dashboards, `-Full` audit packing, `-Save`/`-Reveal` to `_diffs\`, `-OutDir` auto-save, unified secret guards + `exportdiff` fail-closed diff blocker, `-Context` respected with `-AI`, and no silent `-AI` `HEAD` fallback).
- `configs/terminal/` — AMOLED Minimal Windows Terminal `settings.json`, `starship.toml`, PowerShell 7 `$PROFILE` (PSReadLine >= 2.2.0 prediction guard), Git Bash `.bashrc`/`.bash_profile`, and `README.md`.
- `configs/vscode/` — AMOLED zero-AI `settings.json`, `extensions.txt`, and `README.md`.
- `.gitattributes` & `.gitignore` — Enforces `LF` on text/shell files (`.bashrc`, `.bash_profile`, `*.sh`), `CRLF` on `*.bat`/`*.cmd`; gitignores `/upcoming!/` for local WIP drafts.

## Env / Secrets (Names Only)

- `CTX_ROOT_DIR` *(optional override for `ctx.ps1` & `export-diff.ps1` repo scan root; defaults to `Documents\GitHub`)*

## Current State & Quirks

- **Badge Sync Quirk:** `README.md` contains explicit comment reminders to manually update the `Entries-X` shields.io badge whenever indexed entries are added or removed.
- **Live `_bin\` Sync:** `scripts/ctx.ps1` and `scripts/export-diff.ps1` are tracked snapshots kept byte-identical with `_bin\` (`ctx.cmd` / `exportdiff.cmd` wrappers pass `%*` via `-NoLogo -NoProfile -ExecutionPolicy Bypass`); `[c]` cleanup is isolated (`*_ctx.md` in `ctx`, `*.diff`/`*_ai.md` in `exportdiff`), and Explorer reveal is strictly on-demand (`-Reveal` / `[e]`).
- **Workflow Guide Sync:** `guides/ai-workflow.md` (`@chief-architect` Template 1, `GEMINI.md` Template 2, Daily Loop, and Pinned Clipboard Prompts) documents text-only default, `ROUTE THIS:` text-only rules, chunked `Part 1 of N` single-file append Blueprints, `ctx <repo> -Full -Save -Reveal`, `-OutDir` auto-save, fail-closed secret blocking, selective Patch checkpointing (`Step 0:` / `exportdiff -Mode unstaged` + final full `exportdiff -AI`), and UTF-8 no-BOM / git safety rules.
- **Script Constraints:** Python scripts avoid third-party `pip` packages (`scripts/imdb-id-clipboard.py` enforces `sys.platform == "win32"`); PowerShell scripts maintain Windows PowerShell 5.1 compatibility.

## Next Up (Queue)

- Graduate or clean up local WIP drafts in `upcoming!/`.
