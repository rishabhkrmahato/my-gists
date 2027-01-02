<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./assets/banner.svg">
  <source media="(prefers-color-scheme: light)" srcset="./assets/banner-light.svg">
  <img alt="my-gists" src="./assets/banner.svg">
</picture>

<br>

<!--
#####################################################################
#  REMINDER: UPDATE THE "Entries-X" BADGE RIGHT BELOW THIS COMMENT  #
#####################################################################
-->

![Entries](https://img.shields.io/badge/Entries-29-18181D?style=for-the-badge)
![Focus](https://img.shields.io/badge/Focus-Windows_%7C_Android_%7C_Web-2B5B84?style=for-the-badge)
![Stack](https://img.shields.io/badge/Stack-FOSS_%26_Native-1F6E50?style=for-the-badge)
[![Read Online](https://img.shields.io/badge/Read_Online-Live_Book-8C6314?style=for-the-badge)](https://drrkm.pages.dev/gists)

<!-- ^^^ DID YOU BUMP "Entries-X" AT THE TOP OF THIS FILE? ^^^ -->

<br>

[**I. Field Guides**](#i-field-guides) &nbsp;·&nbsp;
[**II. Scripts & Workflows**](#ii-scripts--workflows) &nbsp;·&nbsp;
[**III. Machine Setups**](#iii-machine-setups) &nbsp;·&nbsp;
[**IV. One-Offs**](#iv-one-offs) &nbsp;·&nbsp;
[**V. Appendix (Archived)**](#v-appendix-archived) &nbsp;·&nbsp;
[**Colophon**](#colophon)

</div>

---

> [!TIP]
> **Preface** — A single clean home for utilities too useful to lose and too compact for standalone repositories. Every entry here is self-contained, tested on real machines, and written to stay readable months later.

<details>
<summary>Fresh Windows PC — Recommended Setup Order</summary>

1. [**Windows Setup Snapshot & Rebuild**](./guides/windows-setup-snapshot.md) — Capture a read-only audit before wiping, build a versionless WinGet v2.0 `packages.json` + `FRESH_INSTALL.md`, and batch-install core apps in one pass.
2. [**Terminal, Nerd Font, Starship & Shell Profiles**](./configs/terminal/README.md) — Install Windows Terminal, PowerShell 7, Git, `CaskaydiaCove NF`, and Starship, then drop in the 5 config/profile files.
3. [**VS Code AMOLED Zero-AI Setup**](./configs/vscode/README.md) — Install VS Code + extensions first, then apply the pure-black `#000000` `settings.json`.
4. **`_bin\` PATH Toolkit & Hotkeys** — Bootstrap [`ai-workflow.md`](./guides/ai-workflow.md) (`ctx`/`xdf`), [`windows-symlink-maker.md`](./guides/windows-symlink-maker.md) (`sym`), [`windows-folder-snapshotter.md`](./guides/windows-folder-snapshotter.md) (`tre`), [`website-live-preview.md`](./guides/website-live-preview.md) (`prv`), [`home-cloud-copyparty.md`](./guides/home-cloud-copyparty.md) (`party`), [`github-auto-backup.md`](./guides/github-auto-backup.md) (`ghbak`), [`windows-path-toolkit.md`](./guides/windows-path-toolkit.md) (`flash`/`gd`/`pwr` + AHK v2 `shell:startup`), and [`windows-text-expander.md`](./guides/windows-text-expander.md) (`;;` AHK v2 expander).
5. **Native Media & CLI Utilities** — Set up [`yt-dlp-windows.md`](./guides/yt-dlp-windows.md), [`ffmpeg-recipes.md`](./guides/ffmpeg-recipes.md), and [`windows-cli-oneliners.md`](./guides/windows-cli-oneliners.md) (plus optional [`windows-ssh-termux-remote.md`](./guides/windows-ssh-termux-remote.md) for pocket SSH control).

</details>

---

## I. Field Guides

*Step-by-step native playbooks built to survive OS updates and broken defaults.*

<br>

▸ [**Best Quality `yt-dlp` Setup on Windows**](./guides/yt-dlp-windows.md) &nbsp;![Windows](https://img.shields.io/badge/Windows-2B5B84?style=flat-square)  
Native `yt-dlp`, `Gyan.FFmpeg`, and `Deno` via `winget` with a permanent config that grabs original-language, highest-bitrate (`tbr`) video and non-DRC audio without AI auto-dubs.  
<sub>↳ Uses `%APPDATA%\yt-dlp\config.txt` (ASCII) and zero Python dependencies.</sub>

<br>

▸ [**Fix Broken WhatsApp Media Dates on Android**](./guides/whatsapp-media-date-fix.md) &nbsp;![Android · Termux](https://img.shields.io/badge/Android_%C2%B7_Termux-1F6E50?style=flat-square)  
Restore original EXIF/MP4 metadata dates and filesystem `Date Modified` timestamps across thousands of files in place—zero root, zero USB copy, and zero paywalls.  
<sub>↳ Single-line Termux + `ExifTool` + `Perl` commands for Personal WhatsApp, Business, and legacy folders.</sub>

<br>

▸ [**Best Quality `yt-dlp` Setup on Termux**](./guides/yt-dlp-termux.md) &nbsp;![Android · Termux](https://img.shields.io/badge/Android_%C2%B7_Termux-1F6E50?style=flat-square)  
Native Android Termux `yt-dlp`, `FFmpeg`, and `Deno` config that grabs original-language, highest-bitrate (`tbr`) video and non-DRC audio straight to `Downloads`.  
<sub>↳ Uses `~/.config/yt-dlp/config` with `yt-dlp[default]` (`yt-dlp-ejs`) and 32-bit `nodejs-lts` fallback note.</sub>

<br>

▸ [**SoundCloud Audio Downloads with `yt-dlp`**](./guides/soundcloud-yt-dlp.md) &nbsp;![Windows · Termux](https://img.shields.io/badge/Windows_%C2%B7_Termux-1F6E50?style=flat-square)  
Single-command SoundCloud track and playlist grabber with embedded thumbnails and metadata, isolated via `--ignore-config` so global video configs never clash.  
<sub>↳ Includes optional 5-line `sccdl` shell functions for PowerShell `$PROFILE` and Termux `~/.bashrc`.</sub>

<br>

▸ [**Remove PDF Passwords Offline on Android**](./guides/remove-pdf-password-android.md) &nbsp;![Android · Termux](https://img.shields.io/badge/Android_%C2%B7_Termux-1F6E50?style=flat-square)  
Unlock bank statements and encrypted PDFs 100% offline in Termux using native C++ `qpdf`—no web uploaders, ads, or Java `pdftk` breakage.  
<sub>↳ Includes safe single-quote password escaping and Windows `QPDF.QPDF` equivalent.</sub>

<br>

▸ [**Practical `ffmpeg` Recipes**](./guides/ffmpeg-recipes.md) &nbsp;![Windows · Termux](https://img.shields.io/badge/Windows_%C2%B7_Termux-1F6E50?style=flat-square)  
Copy-paste recipes for compressing speech/call recordings to 16 kbps mono Opus, lossless keyframe-aligned video splitting, and thumbnail contact sheets.  
<sub>↳ Covers both PowerShell and Termux/Bash batch one-liners.</sub>

<br>

▸ [**Native Windows CLI One-Liners**](./guides/windows-cli-oneliners.md) &nbsp;![Windows · CLI](https://img.shields.io/badge/Windows_%C2%B7_CLI-2B5B84?style=flat-square) <!-- updated: 2026-12-31 -->  
Zero-bloat terminal tricks using built-in `curl.exe` (plus a 12-line `dl` `$PROFILE` function), `7z` split/rejoin archives, Windows install-date lookup, LOC counting (`PowerShell`/`scc`), 1-to-1 folder comparison (`git diff --no-index`/`robocopy /L`), and visual Git diffs (`Meld` + `git dt`).  
<sub>↳ Pure Windows 10/11 native commands with minimal dependencies.</sub>

<br>

▸ [**Windows SSH Pocket Remote (`Termux:Widget`)**](./guides/windows-ssh-termux-remote.md) &nbsp;![Windows · Termux](https://img.shields.io/badge/Windows_%C2%B7_Termux-1F6E50?style=flat-square) <!-- added: 2026-12-29 -->  
Key-only Windows 10/11 OpenSSH + `Termux:Widget` 6-button remote suite (`PC-Shell` and `1-Party-ON`..`5-Goodnight`) over Wi-Fi LAN with automatic Tailscale 5G fallback and haptic/notification feedback.  
<sub>↳ Shared `~/.local/lib/pc-remote.sh` helper, interactive `PC-Status` card buttons, `PC-Shell`, `PC-Lock`, and `Goodnight` (`shutdown.exe /h`).</sub>

---

## II. Scripts & Workflows

*Zero-dependency automation and repeatable engineering loops.*

<br>

▸ [**Bookmarks HTML → TXT & CSV**](./guides/bookmarks-to-txt-csv.md) &nbsp;![Python · Cross-Platform](https://img.shields.io/badge/Python_%C2%B7_Cross--Platform-8C6314?style=flat-square)  
Convert Netscape bookmark exports from any major browser into a clean `.txt` list and an Excel-safe UTF-8 BOM `.csv` spreadsheet preserving folder paths and dates.  
<sub>↳ Direct script: [`scripts/bookmarks-to-txt-csv.py`](./scripts/bookmarks-to-txt-csv.py) (Python 3 stdlib only; supports drag-and-drop and unquoted paths with spaces).</sub>

<br>

▸ [**IMDb ID Clipboard Watcher**](./guides/imdb-id-clipboard.md) &nbsp;![Windows · Python](https://img.shields.io/badge/Windows_%C2%B7_Python-8C6314?style=flat-square)  
Quiet Windows clipboard monitor using native `ctypes` Win32 calls that swaps copied `imdb.com` title or person URLs straight into clean `tt`/`nm` IDs ready to paste.  
<sub>↳ Direct script: [`scripts/imdb-id-clipboard.py`](./scripts/imdb-id-clipboard.py) (handles localized URLs while leaving multi-word copied text untouched).</sub>

<br>

▸ [**Dual-Agent AI Workflow**](./guides/ai-workflow.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square) <!-- updated: 2026-12-29 -->  
A portable Web Architect + Local Builder loop with helper CLIs for packing repo context and auditing diffs—complete with four collapsible copy-paste templates for fresh setups.  
<sub>↳ Direct scripts: [`scripts/ctx.ps1`](./scripts/ctx.ps1) & [`scripts/xdf.ps1`](./scripts/xdf.ps1) (PowerShell 5.1+, timestamped outputs, provenance headers, `CTX_ROOT_DIR\_diffs`, secret guards, and `-U12` AI diffs).</sub>

<br>

▸ [**Windows Maintenance Toolkit**](./guides/windows-maintenance-scripts.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square)  
Four hardened PowerShell 5.1 maintenance scripts for System Restore checkpoints, filtered Sleep/Wake/BSOD event reports, non-virtual NIC cycling, and guarded UEFI/BIOS reboots.  
<sub>↳ Direct scripts: [`system-restore-point.ps1`](./scripts/system-restore-point.ps1), [`bsod-power-report.ps1`](./scripts/bsod-power-report.ps1), [`network-refresh.ps1`](./scripts/network-refresh.ps1), & [`boot-bios.ps1`](./scripts/boot-bios.ps1).</sub>

<br>

▸ [**Windows Setup Snapshot & Rebuild**](./guides/windows-setup-snapshot.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square) <!-- added: 2026-12-21 -->  
Read-only PowerShell 5.1+ PC audit and 80/20 rebuild playbook with secret redaction, a copy-paste AI prompt for versionless WinGet v2.0 `packages.json` + `FRESH_INSTALL.md`, and a 3-event maintenance rule.  
<sub>↳ Direct script: [`scripts/windows-setup-audit.ps1`](./scripts/windows-setup-audit.ps1) (standalone; not synced to `_bin\`; zero external dependencies).</sub>

<br>

▸ [**Windows Symlink Maker**](./guides/windows-symlink-maker.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square)  
TrueColor PowerShell 5.1+ CLI and Explorer `SendTo` symlink, junction, and hardlink workbench with Win32 `0x2` Developer Mode support, swap-guard, `-Inspect`, `-Scan`, and safe `-Unlink`.  
<sub>↳ Direct script: [`scripts/sym.ps1`](./scripts/sym.ps1) (synced byte-identical with `_bin\`; zero external dependencies).</sub>

<br>

▸ [**Windows Folder Snapshotter**](./guides/windows-folder-snapshotter.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square) <!-- added: 2026-12-15 --> <!-- updated: 2026-12-21 -->  
100% read-only PowerShell 5.1+ folder snapshotter and Explorer `SendTo` tool exporting AI-optimized Markdown, lean AG Dark/Light + Brass Apache-style HTML indexes, Unicode trees, and JSON with cloud-safe reparse handling.  
<sub>↳ Direct script: [`scripts/tre.ps1`](./scripts/tre.ps1) (synced byte-identical with `_bin\`; zero external dependencies).</sub>

<br>

▸ [**Website Live Preview (`prv`) — PC & Phone**](./guides/website-live-preview.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square) <!-- added: 2026-12-19 --> <!-- updated: 2027-01-02 -->  
Zero-firewall `127.0.0.1` + phone HTTPS/QR live preview auto-detecting static sites (hardened Python 3, clean-URL `.html`) vs. Cloudflare Pages (`wrangler pages dev` + smart KV auto-binding), with offline TrueColor QR, non-blocking DoH DNS check, and atomic Job Object teardown.  
<sub>↳ Direct script: [`scripts/prv.ps1`](./scripts/prv.ps1) (synced byte-identical with `_bin\`; uses Python 3, `cloudflared`, and optional `wrangler`).</sub>

<br>

▸ [**Home Cloud with Copyparty (`party`) — LAN & Tailscale**](./guides/home-cloud-copyparty.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square) <!-- added: 2026-12-19 --> <!-- updated: 2026-12-29 -->  
Two-tier Windows home cloud (`view` read-only + hidden `admin` volume) with router/firewall hardening, lid-closed AC mode, Android Chrome/Bitwarden autofill fix, VLC 4K/HDR streaming tweaks, minimal Tailscale 5G access, and optional 1-tap OpenSSH + Termux:Widget remote control.  
<sub>↳ Direct script: [`scripts/party.ps1`](./scripts/party.ps1) (synced byte-identical with `_bin\`; TrueColor UI, `-Check`/`-Bg`/`-Stop`, refuses bare `copyparty.exe`).</sub>

<br>

▸ [**GitHub Folder Auto-Backup (`ghbak`)**](./guides/github-auto-backup.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-5C4B8A?style=flat-square) <!-- added: 2026-12-20 --> <!-- updated: 2026-12-29 -->  
Ultra LZMA2 7-Zip snapshotter (`BAK_Github.7z`, excluding top-level `_diffs` by default; `-IncludeDiffs` for 1-to-1) with CRC verify, atomic swap, single-instance mutex, SHA-256 skip fingerprinting, and a zero-Admin headless `GHBak_Daily` Smart Daily scheduler.  
<sub>↳ Direct script: [`scripts/ghbak.ps1`](./scripts/ghbak.ps1) (synced byte-identical with `_bin\`; requires 7-Zip).</sub>

<br>

▸ [**Flash Thoughts & Windows PATH Toolkit**](./guides/windows-path-toolkit.md) &nbsp;![Windows · PowerShell & AHK](https://img.shields.io/badge/Windows_%C2%B7_PS_%26_AHK-5C4B8A?style=flat-square) <!-- added: 2026-12-15 --> <!-- updated: 2027-01-03 -->  
`flash` single-file thought capture (dark `Ctrl+Alt+F` popup w/ `Ctrl+Shift+Enter` Save & Next, TrueColor CLI, `-ai` verbatim sorter + `-raw`/`-undo`), `gd` Google Drive pause/resume CLI (zero-Admin `GD_AutoResume` timer + `StartupApproved` boot check), `pwr` power controls (incl. `#000000` OLED blackout), and Windows 11 Explorer & global/Excel hotkeys (`Ctrl+Alt+T/N`, `Win+~` Quake cold-start, `Ctrl+Alt+R`, Excel `Ctrl+Alt+A` AutoFit).  
<sub>↳ Direct scripts: [`flash.ps1`](./scripts/flash.ps1), [`flash-key.ahk`](./scripts/flash-key.ahk), [`terminal-and-newfile.ahk`](./scripts/terminal-and-newfile.ahk), [`rnd-key.ahk`](./scripts/rnd-key.ahk), [`excel-autofit.ahk`](./scripts/excel-autofit.ahk), [`gd.ps1`](./scripts/gd.ps1), & [`pwr.ps1`](./scripts/pwr.ps1) (synced byte-identical with `_bin\`).</sub>

<br>

▸ [**Windows Text Expander (AHK v2)**](./guides/windows-text-expander.md) &nbsp;![Windows · AHK v2](https://img.shields.io/badge/Windows_%C2%B7_AHK_v2-5C4B8A?style=flat-square) <!-- added: 2026-12-23 --> <!-- updated: 2027-01-02 -->  
Native AutoHotkey v2 `;;` text expander with `LCtrl+LAlt+E` scoped toggle, Win+V-safe paste + `$|$` caret placement, `;;?` dark cheat-sheet, CSPRNG/UUID/slug/path generators, and `#Include *i` private snippet boundary.  
<sub>↳ Direct scripts: [`text-expand.ahk`](./scripts/text-expand.ahk) & [`text-expand.example.ahk`](./scripts/text-expand.example.ahk) (synced byte-identical with `_bin\`).</sub>

<br>

▸ [**Browser Utilities**](./guides/browser-utilities.md) &nbsp;![Browser · JavaScript](https://img.shields.io/badge/Browser_%C2%B7_JavaScript-8C6314?style=flat-square) <!-- updated: 2026-12-17 -->  
Zero-extension browser helpers: a resilient Netflix Viewing Activity → Simkl CSV exporter (`CONFIG`-driven selector + stall exit), a single-line GitHub Raw URL copier bookmarklet, and a Reddit image/GIF/gallery grabber (desktop DevTools + Android Chrome `!rdl` bookmarklet) generating PowerShell/Termux `curl` commands.  
<sub>↳ Direct scripts: [`scripts/netflix-simkl-exporter.js`](./scripts/netflix-simkl-exporter.js) & [`scripts/reddit-media-grabber.js`](./scripts/reddit-media-grabber.js).</sub>

---

## III. Machine Setups

*Opinionated, low-noise environments ready to drop onto a fresh Windows or Android setup.*

<br>

▸ [**Windows Terminal + Starship + Shell Profiles**](./configs/terminal/README.md) &nbsp;![Windows · Terminal](https://img.shields.io/badge/Windows_%C2%B7_Terminal-3B5E61?style=flat-square)  
AMOLED Minimal Windows Terminal appearance paired with a crisp Starship prompt, PowerShell 7 (`PSReadLine` + `OSC 9;9` pane path inheritance), and Git Bash startup configs.  
<sub>↳ Includes [`settings.json`](./configs/terminal/settings.json), [`starship.toml`](./configs/terminal/starship.toml), [`Microsoft.PowerShell_profile.ps1`](./configs/terminal/Microsoft.PowerShell_profile.ps1), [`.bashrc`](./configs/terminal/.bashrc), and [`.bash_profile`](./configs/terminal/.bash_profile).</sub>

<br>

▸ [**VS Code AMOLED Zero-AI Setup**](./configs/vscode/README.md) &nbsp;![Windows · VS Code](https://img.shields.io/badge/Windows_%C2%B7_VS_Code-3B5E61?style=flat-square)  
Pure-black (`#000000`) GitHub Dark Default theme with AI/chat/telemetry disabled, Markdown preview defaults (keeping Git diffs as text), and a clean extension manifest.  
<sub>↳ Includes [`settings.json`](./configs/vscode/settings.json) and [`extensions.txt`](./configs/vscode/extensions.txt).</sub>

<br>

▸ [**Termux (Android Fresh-Phone Setup)**](./configs/termux/README.md) &nbsp;![Android · Termux](https://img.shields.io/badge/Android_%C2%B7_Termux-1F6E50?style=flat-square) <!-- added: 2026-12-17 --> <!-- updated: 2026-12-29 -->  
Clean F-Droid Termux baseline with a fast India mirror, storage symlink, 1-tap extra-keys `PASTE` + quiet UI (`termux.properties`), optional `Termux:API` Gallery auto-scan, and `Termux:Widget` home-screen shortcuts.  
<sub>↳ Includes [`termux.properties`](./configs/termux/termux.properties).</sub>

---

## IV. One-Offs

*Standalone, single-file browser utilities—download once and run 100% offline.*

<br>

▸ [**Browser Bookmark Merger & Cleaner**](./one-offs/bookmark-merger/README.md) &nbsp;![Web · Single-File](https://img.shields.io/badge/Web_%C2%B7_Single--File-2B5B84?style=flat-square)  
1-or-2 Netscape HTML merger with preserved toolbar folders, domain-scoped tracking removal, HTTPS preference, and deduplication.  
<sub>↳ Direct file: [`bookmark-merger.html`](./one-offs/bookmark-merger/bookmark-merger.html) (zero dependencies, 100% client-side).</sub>

<br>

▸ [**YouTube Playlist Helper Generator**](./one-offs/youtube-playlist-helper/README.md) &nbsp;![Web · Single-File](https://img.shields.io/badge/Web_%C2%B7_Single--File-2B5B84?style=flat-square)  
Converts any YouTube CSV (including headerless and UTF-8 BOM exports) into a standalone mobile-first sequential player with per-playlist progress and return placard.  
<sub>↳ Direct file: [`youtube-playlist-helper.html`](./one-offs/youtube-playlist-helper/youtube-playlist-helper.html) (zero dependencies, 100% client-side).</sub>

---

## V. Appendix (Archived)

*Unmaintained legacy utilities kept for reference only.*

<br>

▸ [**Valorant Perma-Block**](./archive/valorant-permablock/README.md) &nbsp;![Archived · PowerShell](https://img.shields.io/badge/Archived_%C2%B7_PowerShell-4B525E?style=flat-square)  
Hardened PowerShell 5.1 Riot/Valorant/Vanguard hosts + firewall blocker (`# BEGIN RIOTBLOCK` markers, scoped firewall rules, non-destructive reversal) — untested on recent Vanguard builds.  
<sub>↳ Direct scripts: [`valorant-permablock.ps1`](./archive/valorant-permablock/valorant-permablock.ps1) & [`reverse-valorant-permablock.ps1`](./archive/valorant-permablock/reverse-valorant-permablock.ps1).</sub>

<br>

▸ [**Espanso v2 Snippet Pack**](./archive/espanso/README.md) &nbsp;![Archived · YAML](https://img.shields.io/badge/Archived_%C2%B7_YAML-4B525E?style=flat-square)  
Cleaned Espanso v2 `config/` + `match/` packs (Windows Edge clipboard override, typo/contraction fixes, Markdown/CLI helpers, stdlib password generator, and shell lookups).  
<sub>↳ Includes [`config/`](./archive/espanso/config/) (2 files) and [`match/`](./archive/espanso/match/) (18 files).</sub>

<br>

▸ [**Simkl to Trakt Import Helper**](./archive/simkl-to-trakt-import-helper/README.md) &nbsp;![Archived · PowerShell](https://img.shields.io/badge/Archived_%C2%B7_PowerShell-4B525E?style=flat-square)  
Hardened PowerShell 5.1 read-only Simkl AUTH V2 exporter generating incremental Trakt import JSON with DPAPI token storage.  
<sub>↳ Direct script: [`simkl-to-trakt-import-helper.ps1`](./archive/simkl-to-trakt-import-helper/simkl-to-trakt-import-helper.ps1).</sub>

---

## Colophon

**Why a repo instead of GitHub Gists?**
* **One local folder** instead of scattered hex-ID clones.
* **Clean links & version history** in one place.
* **Interactive or raw**—read in the zero-build [Live Book](https://drrkm.pages.dev/gists), browse directly on GitHub, or grab the raw script.

Licensed under the [MIT License](./LICENSE). The personal handwriting font `site/fonts/rishabhkrm.woff2` is All Rights Reserved (see [`site/fonts/FONT-LICENSE.txt`](./site/fonts/FONT-LICENSE.txt)), and `site/vendor/marked.min.js` remains under its original third-party license.

<div align="right">
  <sub>Maintained by <a href="https://github.com/rishabhkrmahato">Dr. Rishabh Kumar Mahato</a></sub>
</div>
