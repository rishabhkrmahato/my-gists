# Project: my-gists

**Goal:** Compact repository of practical Windows, Android/Termux, and Web guides, zero-dependency Python/PowerShell/JS helper scripts, and terminal/editor configs. Consumed directly via GitHub markdown/raw links and local scripts.

**Stack & Build:** Zero-build GitHub Pages static reader (`index.html`, `site/`, `.nojekyll`, vendored `marked.min.js`), Markdown guides, Python 3 stdlib, PowerShell 5.1 & browser `.js` scripts (`guides/` + `scripts/`), Windows/Termux CLI & editor setups (`configs/`), standalone single-file browser utilities (`one-offs/`), archived utilities (`archive/`), SVG cover (`assets/`). No CI/CD or build step.

## Key Files

- `.nojekyll`, `index.html`, `site/theme.css`, `site/style.css`, `site/highlight.js`, `site/app.js`, `site/vendor/marked.min.js`, `site/fonts/rishabhkrm.woff2`, `site/fonts/FONT-LICENSE.txt`, `assets/favicon.svg` — Zero-build GitHub Pages tactile book reader (OS-aware `Obsidian + Brass` dark / `Pure White + Brass` light tokens in `site/theme.css`, `480ms` L→R Feathered Page Sweep transition with `.theme-fading` fallback, zero-dep copy-safe syntax highlighting in `site/highlight.js`, collapsed slide-over chapters drawer (`[`/`/`), dead-centered paper leaf, whisper-quiet toggleable `rAF` TOC (`]`, `localStorage`), lazy `sessionStorage`-cached full-book search (bypassed on `127.0.0.1`/`localhost`/`::1`/`*.trycloudflare.com` preview hosts) with `↑`/`↓`/`Enter`, `NEW`/`UPD` badges, slim quiet scrollbars, same-page hash `popstate` guard, `properties|conf|ini|cfg` code modal, `<!-- inputs: ... -->` / `<!-- copy: lines -->` blocks; `*.min.js` auto-skipped by `ctx.ps1`).

- `README.md` — Book-style chapter index (`I. Field Guides` .. `V. Appendix (Archived)`, `Colophon`) with `Entries-29` + `Read Online` (`drrkm.pages.dev/gists`) slate/steel/emerald/brass shields.io badges and `assets/banner.svg` cover.
- `assets/banner.svg` & `assets/banner-light.svg` — Dark (Obsidian + Brass) & light (Pure White + Brass) bookplate SVGs (`960x220`) with stitched spine, brass rules, and zero-drift pure-CSS typing animation (`textLength` + `clipPath`, Camo-safe), wired via dual-theme `<picture>` in `README.md` and live theme sync in `site/app.js`.
- `guides/yt-dlp-windows.md` & `guides/yt-dlp-termux.md` — Native Windows (`winget`) & Android Termux `yt-dlp` + `FFmpeg` + `Deno` highest-bitrate non-DRC setups.
- `guides/whatsapp-media-date-fix.md` — Android Termux + `ExifTool` + `Perl` in-place media timestamp recovery.
- `guides/soundcloud-yt-dlp.md`, `guides/remove-pdf-password-android.md`, `guides/ffmpeg-recipes.md`, `guides/windows-cli-oneliners.md` — Cross-platform SoundCloud `--ignore-config` grabs, offline Termux/Windows `qpdf` PDF unlocking, `ffmpeg` call compression/splitting/contact sheets, and native Windows `curl.exe`/`7z`/install-date/LOC (`scc`)/folder-diff (`git diff --no-index`, `robocopy /L`) CLI recipes.
- `guides/windows-ssh-termux-remote.md` — Key-only Windows 10/11 OpenSSH + `Termux:Widget` 6-button pocket remote (`PC-Shell`, `1-Party-ON`..`5-Goodnight` on `~/.local/lib/pc-remote.sh`), `Remote_Lock`/`Remote_Hibernate` tasks, interactive `PC-Status` card, LAN→Tailscale fallback, and 6 real-world pitfalls.
- `guides/bookmarks-to-txt-csv.md` & `scripts/bookmarks-to-txt-csv.py` — Zero-dependency Netscape bookmark HTML -> `.txt` & Excel-safe UTF-8 BOM `.csv` converter.
- `guides/imdb-id-clipboard.md` & `scripts/imdb-id-clipboard.py` — Windows `ctypes` clipboard watcher extracting `tt`/`nm` IMDb IDs.
- `guides/ai-workflow.md`, `scripts/ctx.ps1` & `scripts/xdf.ps1` — Dual-Agent AI Workflow guide and matching PowerShell 5.1 sibling CLI tools (`-Menu`, `-Full`, `-Save`/`-Here`/`-OutDir` defaulting to `CTX_ROOT_DIR\_diffs`, timestamped `yyMMdd_HHmmss_*` outputs, provenance headers, `-Here` self-skip, secret guards, `EXIT /B %ERRORLEVEL%` `.cmd` shims).
- `guides/windows-maintenance-scripts.md` & `scripts/{system-restore-point,bsod-power-report,network-refresh,boot-bios}.ps1` — Hardened PowerShell 5.1 maintenance scripts (System Restore with 24h throttle handling, split `1074` power/BSOD report, non-virtual adapter cycling, `YES`-guarded UEFI/BIOS reboot).
- `guides/windows-setup-snapshot.md` & `scripts/windows-setup-audit.ps1` — Standalone read-only PowerShell 5.1+ PC audit (not in `_bin\` sync) with secret redaction, paired with an 80/20 WinGet v2.0 `packages.json` + `FRESH_INSTALL.md` rebuild guide and AI helper prompt.
- `guides/windows-symlink-maker.md` & `scripts/sym.ps1` — PowerShell 5.1+ TrueColor CLI & Explorer `SendTo` symlink, junction, and hardlink workbench (`CreateSymbolicLinkW` `0x2` Dev Mode, swap-guard, `-Inspect`, `-Scan`, safe `-Unlink`).
- `guides/windows-folder-snapshotter.md` & `scripts/tre.ps1` — 100% read-only PowerShell 5.1+ & Explorer `SendTo` folder snapshotter (AI Markdown, lean AG Dark/Light + Brass Apache-style HTML index, classic Unicode tree, JSON; cloud-safe reparse handling, Universal/Dev/All ignore presets, `-Fold`, 1 MB clipboard guard).
- `guides/website-live-preview.md` & `scripts/prv.ps1` — Zero-firewall `127.0.0.1` (deterministic per-project `20000..29999` port) + `cloudflared` HTTPS/QR live preview (hardened `304`-free Python 3 static mode w/ `no-store`/`CDN-Cache-Control`, local `wrangler pages dev` CF Pages mode with smart KV auto-binding, offline C# TrueColor QR, Win32 Job Object teardown).
- `guides/home-cloud-copyparty.md` & `scripts/party.ps1` — Locked two-tier Copyparty home-cloud playbook (LAN + Tailscale, router/firewall/DHCP binding, lid-closed AC + idle-sleep mode, Chrome/Bitwarden HTTP flag, VLC 4K/HDR lag fix, optional OpenSSH + Task Scheduler + Termux:Widget 1-tap remote workflow) paired with TrueColor PS 5.1 `party` launcher (`-Check`/`-c` w/ SSH/Task status, `-Bg`/`-b`, `-Stop`/`-s`, `-Edit`, `-Update` w/ PE `MZ` check, 3-try masked `-Pass`).
- `guides/github-auto-backup.md` & `scripts/ghbak.ps1` — Ultra LZMA2 7-Zip backup (`BAK_Github.7z`, excludes top-level `_diffs` by default; `-IncludeDiffs` for 1-to-1), CRC verify, atomic swap, single-instance mutex, SHA-256 tree fingerprint skip, and zero-Admin headless `GHBak_Daily` Smart Daily scheduler.
- `guides/windows-path-toolkit.md`, `scripts/flash.ps1`, `scripts/gd.ps1` & `scripts/{flash-key,rnd-key,terminal-and-newfile}.ahk` — TrueColor single-file (`flash.txt`) Flash Thoughts capture (dark `Ctrl+Alt+F` popup w/ `Ctrl+Shift+Enter` Save & Next, DPI-safe footer, preview & VS Code dirty-tab guard, `-ai` verbatim sorter `[R]/[C]` loop, `-raw`, `-undo`), `gd` Google Drive pause/resume CLI (registry-first resolver, `StartupApproved` boot check, zero-Admin headless `GD_AutoResume` timer), and Windows 11 Explorer & global hotkeys (`Ctrl+Alt+T/N/R`, `Win+~` Quake cold-start).
- `guides/windows-text-expander.md` & `scripts/{text-expand,text-expand.example}.ahk` — Native AHK v2 `;;` text expander (scoped `LCtrl+LAlt+E` toggle, Win+V-safe paste + `$|$` caret, `;;?` dark cheat-sheet, CSPRNG/UUID/slug/path generators, `#Include *i` redacted template).
- `guides/browser-utilities.md`, `scripts/netflix-simkl-exporter.js` & `scripts/reddit-media-grabber.js` — `CONFIG`-centralized Netflix Viewing Activity -> UTF-8 BOM CSV exporter, GitHub Raw URL copier bookmarklet, and Reddit shadow-piercing image/GIF/gallery grabber (desktop DevTools + Android Chrome `!rdl` bookmarklet) generating PS 5.1/Bash/Termux `curl` commands.
- `one-offs/bookmark-merger/` (`bookmark-merger.html`, `README.md`) — Zero-dependency v4.0 1-or-2 Netscape HTML bookmark merger with drag-and-drop, independent toolbar sorting, domain-scoped tracking cleanup, and HTTPS upgrade.
- `one-offs/youtube-playlist-helper/` (`youtube-playlist-helper.html`, `README.md`) — Single-file CSV → standalone mobile-first YouTube sequential player generator with BOM/headerless CSV support, per-playlist FNV-1a `localStorage` namespacing, and one-shot return placard.
- `archive/valorant-permablock/` (`README.md`, `valorant-permablock.ps1`, `reverse-valorant-permablock.ps1`) — `[Archived / Unmaintained]` PS 5.1 blocker with `# BEGIN RIOTBLOCK` markers, scoped firewall rules, and non-destructive reversal.
- `archive/espanso/` (`README.md`, `config/` 2 files, `match/` 18 files) — `[Archived / Unmaintained]` cleaned Espanso v2 Windows snippet & Edge clipboard pack.
- `archive/simkl-to-trakt-import-helper/` (`README.md`, `simkl-to-trakt-import-helper.ps1`) — `[Archived / Unmaintained]` hardened PS 5.1 read-only Simkl AUTH V2 → incremental Trakt JSON exporter.
- `configs/terminal/`, `configs/vscode/` & `configs/termux/` — AMOLED Minimal Windows Terminal, Starship, PS 7/Git Bash profiles, zero-AI VS Code configs, and F-Droid Android Termux baseline (`termux.properties` 1-tap `PASTE` + quiet UI, optional `Termux:API` / `Termux:Widget`).
- `.gitattributes` & `.gitignore` — Enforces `LF` on text/shell files, `CRLF` on `*.bat`/`*.cmd`; gitignores `/upcoming!/` for local WIP drafts.

## Env / Secrets (Names Only)

- `CTX_ROOT_DIR` *(optional override for `ctx.ps1`, `xdf.ps1`, `prv.ps1`, `ghbak.ps1`, & `text-expand.ahk` repo scan/source root; defaults to `Documents\GitHub`)*
- `FLASH_DIR` *(optional storage directory override for `flash.ps1` & `flash-key.ahk`; defaults to `Documents\FlashThoughts`)*
- `TRE_OUT_DIR` *(optional save directory override for `tre.ps1`; defaults to `%USERPROFILE%\Downloads`)*
- `PARTY_DIR` *(optional Copyparty install directory override for `party.ps1`; defaults to `C:\Tools\copyparty`)*
- `GHBAK_OUT_DIR` *(optional archive output directory override for `ghbak.ps1`; defaults to `%USERPROFILE%\Documents`)*
- `GDRIVE_DIR` *(optional Google Drive for Desktop install dir/exe override for `gd.ps1`; skips registry lookup)*

## Current State & Quirks

- **Context Packing Warning (NO `-Full`):** Do NOT run `ctx my-gists -Full` (compendium exceeds 24k+ LOC across `archive/`, `one-offs/`, `scripts/`).
  - **Core:** `README.md`, `index.html`, `.nojekyll`, `.gitattributes`, `site/`, `assets/` → `ctx my-gists README.md index.html .nojekyll .gitattributes site/ assets/`
  - **Content Payload:** `guides/`, `scripts/`, `configs/`, `one-offs/`, `archive/` — pack by subsystem:
    - Guide + Script: `ctx my-gists guides/<name>.md scripts/<name>.*`
    - One-Off Tool: `ctx my-gists one-offs/<tool>/`
- **Badge Sync Quirk:** `README.md` contains explicit comment reminders to manually update the `Entries-X` shields.io badge whenever indexed entries are added or removed (`Entries-29`).
- **Live `_bin\` Sync:** `scripts/{ctx,xdf,sym,tre,prv,party,ghbak,gd,flash}.ps1` and `scripts/{flash-key,rnd-key,terminal-and-newfile,text-expand,text-expand.example}.ahk` (`ctx.ps1`, `xdf.ps1`, `sym.ps1`, `tre.ps1`, `prv.ps1`, `party.ps1`, `ghbak.ps1`, `gd.ps1`, `flash.ps1`, `flash-key.ahk`, `rnd-key.ahk`, `terminal-and-newfile.ahk`, `text-expand.ahk`, `text-expand.example.ahk`) are tracked snapshots kept byte-identical with `_bin\` via `_bin\_sync.ps1`.
- **Script Constraints:** Python scripts avoid third-party `pip` packages; PowerShell scripts maintain strict Windows PowerShell 5.1 compatibility, UTF-8 no-BOM, and LF line endings. Standalone PowerShell scripts (outside `_bin\` sync) still share `_bin`'s TrueColor visual DNA (`$script:Pal` + no-VT `C` helper, `[char]0x...` rounded boxes/glyphs, `-h`/`-Help`, explicit `$script:ExitCode`) without requiring heavy menus or flag sprawl.
- **Doc Standard (Field-Manual Principles):** Self-contained field manual for future-self on a fresh PC/phone and curious visitors—direct, public-safe (no unexplained personal hardware/router/plan leaks), zero basic-OS spoon-feeding, and no filler boilerplate. Follow progressive disclosure (top script/prereq links → runnable steps → edge cases/troubleshooting in `<details>`) while respecting each entry's natural shape (recipes, toolkits, configs, one-offs—never force one template).
  - **Dynamic Inputs (`<!-- inputs: ... -->`):** Judge by reader friction, not placeholder repetition. Add an input bar whenever a reader substitutes real values (URLs, paths, filenames, passwords, durations, flags, IPs) into a copy-paste command—especially on mobile/Termux or dense CLI recipes. Skip for zero-arg commands or trivial static examples. Keep surrounding prose natural for raw GitHub (`locked.pdf`, not `<IN_PDF>`).
  - **Command Grouping & `<!-- copy: lines -->`:** Merge back-to-back runnable commands into one block; split blocks (or use `<!-- copy: lines -->`) only at real pauses (permission prompts, terminal restarts, or independent pick-one commands).
  - **Links Without Textbook Clutter:** Link external tools on first mention and cross-link sibling `my-gists` guides/configs where genuinely useful. Add a brief descriptor only for niche/unfamiliar tools (e.g., `qpdf`, `ExifTool`, `Obtainium`); never over-explain obvious staples (`Python`, `WinGet`, `curl`).
  - **Breadcrumbs & Live Book Link:** Start every indexed `.md` on line 1 with `[← Back to \`my-gists\` Index](<rel>/README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=<repo-relative-path>)` (`../` for `guides/`, `../../` for depth-2 `README.md` entries). `site/app.js` auto-strips this line in both the reader and search index.
  - **CLI Bootstrappers:** Target `%USERPROFILE%\Documents\GitHub\_bin\` (Windows PowerShell 5.1, UTF-8 no-BOM, LF).
- **Maintenance Playbook (Zero-Drift Rule):**
  - Edit/add only `.md` files (never duplicate content into `index.html` or `site/`).
  - Site-only visual/UX tweaks edit `index.html` / `site/` without touching any `.md` files.
  - Add new entries to `README.md` (`▸ [**Title**](path)` + optional `<!-- added: YYYY-MM-DD -->` for 21-day `NEW`, or `<!-- updated: YYYY-MM-DD -->` for 14-day `UPD`) and bump `Entries-X`; bump/add `<!-- updated: YYYY-MM-DD -->` whenever an existing guide gets a meaningful update.
  - **Pre-Commit Parity Check:** (1) `Entries-X` matches exact `▸ [**` count, (2) all indexed `.md` files exist with no orphan unindexed entries, (3) every indexed `.md` line 1 matches the exact paired breadcrumb + `?p=<exact-path>`, (4) modified entries have their `README.md` blurb checked and `<!-- updated: YYYY-MM-DD -->` bumped.
  - `one-offs/<slug>/` entries should name their standalone tool `<slug>.html` (`updateOneOffBar()` falls back to the first `one-offs/<slug>/*.html` link in that entry's `README.md`).
  - Use `<!-- inputs: KEY="Label|default" -->` and `<!-- copy: lines -->` above fenced code blocks where useful.
  - Commit & push — both GitHub Markdown and the live GitHub Pages reader update together.

## Next Up (Queue)

- None queued.

## Licensing & Headers
- **License & Carve-Outs:** MIT (`LICENSE` at root); `site/fonts/rishabhkrm.woff2` is **All Rights Reserved** (`site/fonts/FONT-LICENSE.txt`, excluded from MIT) and `site/vendor/marked.min.js` keeps its original third-party license.
- **Headers:** First-party `.js`/`.css`/`.html`/`.ps1`/`.py`/`.ahk` files (incl. 14 `_bin`-synced scripts) carry the 7-bit ASCII 2-line `SPDX-License-Identifier: MIT` + `Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists` header (skip `site/vendor/`, `configs/`, `archive/espanso/`).
