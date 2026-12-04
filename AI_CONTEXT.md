# Project: my-gists

**Goal:** Compact repository of practical Windows, Android/Termux, and Web guides, zero-dependency Python helper scripts, and terminal/editor configs. Consumed directly via GitHub markdown/raw links and local scripts.

**Stack & Build:** Markdown guides, Python 3 standard-library scripts (`guides/` + `scripts/`), Windows/Termux CLI setups. No CI/CD or build step.

## Key Files

- `README.md` — Central index table with `Entries-X` badge (`Entries-5` currently) and category links.
- `guides/yt-dlp-windows.md` — Native Windows `yt-dlp` + `Gyan.FFmpeg` + `Deno` (`winget`) highest-bitrate non-DRC setup.
- `guides/whatsapp-media-date-fix.md` — Android Termux + `ExifTool` + `Perl` in-place media timestamp recovery.
- `guides/retired-ideas.md` — Archive of deprecated monorepo scripts and native Windows/FOSS replacements.
- `guides/bookmarks-to-txt-csv.md` & `scripts/bookmarks-to-txt-csv.py` — Zero-dependency Netscape bookmark HTML -> `.txt` & Excel-safe UTF-8 BOM `.csv` converter.
- `guides/imdb-id-clipboard.md` & `scripts/imdb-id-clipboard.py` — Windows `ctypes` clipboard watcher extracting `tt`/`nm` IMDb IDs.
- `.gitignore` & `upcoming!/` — Gitignores `/upcoming!/` for WIP drafts (`meme_renamer.py` locally).
- `terminal/` & `vscode/` — Untracked local shell/Windows Terminal/Starship and VS Code config folders currently on disk.

## Env / Secrets (Names Only)

None

## Current State & Quirks

- **HEAD:** `9af4b79` (`Add LICENSE file with MIT License`); no tags or workflows.
- **Badge Sync Quirk:** `README.md` contains explicit comment reminders to manually update the `Entries-X` shields.io badge whenever indexed entries are added or removed.
- **Dirty / Untracked Local State:** `terminal/` and `vscode/` exist locally as untracked directories (not committed or listed in `.gitignore` yet).
- **Script Constraints:** Scripts avoid third-party `pip` packages; `scripts/imdb-id-clipboard.py` enforces `sys.platform == "win32"` (`user32`/`kernel32` clipboard APIs).

## Next Up (Queue)

- Decide whether to finalize/index `terminal/` and `vscode/` configs (and bump `Entries-X` in `README.md`) or gitignore/archive them.
- Graduate or clean up WIP items in `upcoming!/`.
