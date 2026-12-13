# Project: my-gists

**Goal:** Compact repository of practical Windows, Android/Termux, and Web guides, zero-dependency Python/PowerShell/JS helper scripts, and terminal/editor configs. Consumed directly via GitHub markdown/raw links and local scripts.

**Stack & Build:** Markdown guides, Python 3 stdlib, PowerShell 5.1 & browser `.js` scripts (`guides/` + `scripts/`), Windows/Termux CLI & editor setups (`configs/`), archived utilities (`archive/`), SVG cover (`assets/`). No CI/CD or build step.

## Key Files

- `README.md` — Book-style chapter index (`I. Field Guides`, `II. Scripts & Workflows`, `III. Machine Setups`, `IV. Appendix (Archived)`, `Colophon`) with `Entries-15` badge and `assets/banner.svg` cover.
- `assets/banner.svg` — Minimalist AMOLED book-cover SVG (`960x220`) using system font fallbacks.
- `guides/yt-dlp-windows.md` & `guides/yt-dlp-termux.md` — Native Windows (`winget`) & Android Termux `yt-dlp` + `FFmpeg` + `Deno` highest-bitrate non-DRC setups.
- `guides/whatsapp-media-date-fix.md` — Android Termux + `ExifTool` + `Perl` in-place media timestamp recovery.
- `guides/soundcloud-yt-dlp.md`, `guides/remove-pdf-password-android.md`, `guides/ffmpeg-recipes.md`, `guides/windows-cli-oneliners.md` — Cross-platform SoundCloud `--ignore-config` grabs, offline Termux/Windows `qpdf` PDF unlocking, `ffmpeg` call compression/splitting/contact sheets, and native Windows `curl.exe`/`7z`/install-date CLI recipes.
- `guides/bookmarks-to-txt-csv.md` & `scripts/bookmarks-to-txt-csv.py` — Zero-dependency Netscape bookmark HTML -> `.txt` & Excel-safe UTF-8 BOM `.csv` converter.
- `guides/imdb-id-clipboard.md` & `scripts/imdb-id-clipboard.py` — Windows `ctypes` clipboard watcher extracting `tt`/`nm` IMDb IDs.
- `guides/ai-workflow.md`, `scripts/ctx.ps1` & `scripts/export-diff.ps1` — Dual-Agent AI Workflow guide and matching PowerShell 5.1 sibling CLI tools (`-Menu`, `-Full`, `-Save`/`-Reveal`, `-OutDir`, secret guards).
- `guides/windows-maintenance-scripts.md` & `scripts/{system-restore-point,bsod-power-report,network-refresh,boot-bios}.ps1` — Hardened PowerShell 5.1 maintenance scripts (System Restore with 24h throttle handling, split `1074` power/BSOD report, non-virtual adapter cycling, `YES`-guarded UEFI/BIOS reboot).
- `guides/browser-utilities.md` & `scripts/netflix-simkl-exporter.js` — `CONFIG`-centralized Netflix Viewing Activity -> UTF-8 BOM CSV exporter and GitHub Raw URL copier bookmarklet.
- `archive/valorant-permablock/` (`README.md`, `valorant-permablock.ps1`, `reverse-valorant-permablock.ps1`) — `[Archived / Unmaintained]` PS 5.1 blocker with `# BEGIN RIOTBLOCK` markers, scoped firewall rules, and non-destructive reversal.
- `configs/terminal/` & `configs/vscode/` — AMOLED Minimal Windows Terminal, Starship, PS 7/Git Bash profiles, and zero-AI VS Code configs.
- `.gitattributes` & `.gitignore` — Enforces `LF` on text/shell files, `CRLF` on `*.bat`/`*.cmd`; gitignores `/upcoming!/` for local WIP drafts.

## Env / Secrets (Names Only)

- `CTX_ROOT_DIR` *(optional override for `ctx.ps1` & `export-diff.ps1` repo scan root; defaults to `Documents\GitHub`)*

## Current State & Quirks

- **Badge Sync Quirk:** `README.md` contains explicit comment reminders to manually update the `Entries-X` shields.io badge whenever indexed entries are added or removed (`Entries-15`).
- **Live `_bin\` Sync:** `scripts/ctx.ps1` and `scripts/export-diff.ps1` are tracked snapshots kept byte-identical with `_bin\` (`ctx.cmd` / `exportdiff.cmd` wrappers).
- **Script Constraints:** Python scripts avoid third-party `pip` packages; PowerShell scripts maintain strict Windows PowerShell 5.1 compatibility, UTF-8 no-BOM, and LF line endings.

## Next Up (Queue)

- Track 2: `one-offs/` + `archive/espanso/` + `archive/simkl-to-trakt-import-helper/` (and graduate/clean up local WIP drafts in `upcoming!/`).
