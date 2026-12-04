<div align="center">

![my-gists](./assets/banner.svg)

<br>

<!--
#####################################################################
#  REMINDER: UPDATE THE "Entries-X" BADGE RIGHT BELOW THIS COMMENT  #
#####################################################################
-->

![Entries](https://img.shields.io/badge/Entries-7-0F172A?style=for-the-badge)
![Focus](https://img.shields.io/badge/Focus-Windows_%7C_Android_%7C_Web-2563EB?style=for-the-badge)
![Stack](https://img.shields.io/badge/Stack-FOSS_%26_Native-10B981?style=for-the-badge)

<!-- ^^^ DID YOU BUMP "Entries-X" AT THE TOP OF THIS FILE? ^^^ -->

<br>

[**I. Field Guides**](#i-field-guides) &nbsp;·&nbsp;
[**II. Scripts & Workflows**](#ii-scripts--workflows) &nbsp;·&nbsp;
[**III. Machine Setups**](#iii-machine-setups) &nbsp;·&nbsp;
[**Colophon**](#colophon)

</div>

---

> [!TIP]
> **Preface** — A single clean home for utilities too useful to lose and too compact for standalone repositories. Every entry here is self-contained, tested on real machines, and written to stay readable months later.

---

## I. Field Guides

*Step-by-step native playbooks built to survive OS updates and broken defaults.*

<br>

▸ [**Best Quality `yt-dlp` Setup on Windows**](./guides/yt-dlp-windows.md) &nbsp;![Windows](https://img.shields.io/badge/Windows-2563EB?style=flat-square)  
Native `yt-dlp`, `Gyan.FFmpeg`, and `Deno` via `winget` with a permanent config that grabs original-language, highest-bitrate (`tbr`) video and non-DRC audio without AI auto-dubs.  
<sub>↳ Uses `%APPDATA%\yt-dlp\config.txt` (ASCII) and zero Python dependencies.</sub>

<br>

▸ [**Fix Broken WhatsApp Media Dates on Android**](./guides/whatsapp-media-date-fix.md) &nbsp;![Android · Termux](https://img.shields.io/badge/Android_%C2%B7_Termux-10B981?style=flat-square)  
Restore original EXIF/MP4 metadata dates and filesystem `Date Modified` timestamps across thousands of files in place—zero root, zero USB copy, and zero paywalls.  
<sub>↳ Single-line Termux + `ExifTool` + `Perl` commands for Personal WhatsApp, Business, and legacy folders.</sub>

---

## II. Scripts & Workflows

*Zero-dependency automation and repeatable engineering loops.*

<br>

▸ [**Bookmarks HTML → TXT & CSV**](./guides/bookmarks-to-txt-csv.md) &nbsp;![Python · Cross-Platform](https://img.shields.io/badge/Python_%C2%B7_Cross--Platform-D97706?style=flat-square)  
Convert Netscape bookmark exports from any major browser into a clean `.txt` list and an Excel-safe UTF-8 BOM `.csv` spreadsheet preserving folder paths and dates.  
<sub>↳ Direct script: [`scripts/bookmarks-to-txt-csv.py`](./scripts/bookmarks-to-txt-csv.py) (Python 3 stdlib only; supports drag-and-drop and unquoted paths with spaces).</sub>

<br>

▸ [**IMDb ID Clipboard Watcher**](./guides/imdb-id-clipboard.md) &nbsp;![Windows · Python](https://img.shields.io/badge/Windows_%C2%B7_Python-D97706?style=flat-square)  
Quiet Windows clipboard monitor using native `ctypes` Win32 calls that swaps copied `imdb.com` title or person URLs straight into clean `tt`/`nm` IDs ready to paste.  
<sub>↳ Direct script: [`scripts/imdb-id-clipboard.py`](./scripts/imdb-id-clipboard.py) (handles localized URLs while leaving multi-word copied text untouched).</sub>

<br>

▸ [**Dual-Agent AI Workflow**](./guides/ai-workflow.md) &nbsp;![Windows · PowerShell](https://img.shields.io/badge/Windows_%C2%B7_PowerShell-7C3AED?style=flat-square)  
A portable Web Architect + Local Builder loop with helper CLIs for packing repo context and auditing diffs—complete with four collapsible copy-paste templates for fresh setups.  
<sub>↳ Direct scripts: [`scripts/ctx.ps1`](./scripts/ctx.ps1) & [`scripts/export-diff.ps1`](./scripts/export-diff.ps1) (PowerShell 5.1+, secret-file guard, dynamic fences, and full-function AI diffs).</sub>

---

## III. Machine Setups

*Opinionated, low-noise environments ready to drop onto a fresh Windows install.*

<br>

▸ [**Windows Terminal + Starship + Shell Profiles**](./configs/terminal/README.md) &nbsp;![Windows · Terminal](https://img.shields.io/badge/Windows_%C2%B7_Terminal-0891B2?style=flat-square)  
AMOLED Minimal Windows Terminal appearance paired with a crisp Starship prompt, PowerShell 7 (`PSReadLine` + `OSC 9;9` pane path inheritance + `slug` helper), and Git Bash startup configs.  
<sub>↳ Includes [`settings.json`](./configs/terminal/settings.json), [`starship.toml`](./configs/terminal/starship.toml), [`Microsoft.PowerShell_profile.ps1`](./configs/terminal/Microsoft.PowerShell_profile.ps1), [`.bashrc`](./configs/terminal/.bashrc), and [`.bash_profile`](./configs/terminal/.bash_profile).</sub>

<br>

▸ [**VS Code AMOLED Zero-AI Setup**](./configs/vscode/README.md) &nbsp;![Windows · VS Code](https://img.shields.io/badge/Windows_%C2%B7_VS_Code-0891B2?style=flat-square)  
Pure-black (`#000000`) GitHub Dark Default theme with AI/chat/telemetry disabled, Markdown preview defaults (keeping Git diffs as text), and a clean extension manifest.  
<sub>↳ Includes [`settings.json`](./configs/vscode/settings.json) and [`extensions.txt`](./configs/vscode/extensions.txt).</sub>

---

## Colophon

**Why a repo instead of GitHub Gists?**
* **One local folder** instead of scattered hex-ID clones.
* **Clean links & version history** in one place.
* **Easy to browse**—open any guide directly on GitHub or grab the raw script.

Licensed under the [MIT License](./LICENSE).

<div align="right">
  <sub>Maintained by <a href="https://github.com/rishabhkrmahato">Dr. Rishabh Kumar Mahato</a></sub>
</div>
