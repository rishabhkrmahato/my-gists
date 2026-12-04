<div align="center">

# `my-gists`

**Bite-sized guides, scripts, configs, and bookmarklets that actually work.**  
*Zero bloat · Native tools · Copy, run, done.*

<!--
#####################################################################
#  REMINDER: UPDATE THE "Entries-X" BADGE RIGHT BELOW THIS COMMENT  #
#####################################################################
-->

![Entries](https://img.shields.io/badge/Entries-8-0F172A?style=for-the-badge)
![Platform](https://img.shields.io/badge/Focus-Windows_%7C_Android_%7C_Web-2563EB?style=for-the-badge)
![Philosophy](https://img.shields.io/badge/Stack-FOSS_%26_Native-10B981?style=for-the-badge)

<!-- ^^^ DID YOU BUMP "Entries-X" AT THE TOP OF THIS FILE? ^^^ -->
</div>

---

> A single clean home for things too useful to lose, and too compact for a full repository.  
> Everything here is self-contained, tested on real machines, and written to stay readable months later.

---

## Index

### Guides & Setups

| Entry | What it does | Platform |
| :--- | :--- | :--- |
| [**Best Quality `yt-dlp` Setup**](./guides/yt-dlp-windows.md) | Native highest-bitrate (`tbr`) video + non-DRC, original-language audio config via `winget` & `Deno` | Windows |
| [**Fix WhatsApp Media Dates on Android**](./guides/whatsapp-media-date-fix.md) | Restore EXIF & `Date Modified` timestamps in place via Termux + `ExifTool` & `Perl` (Personal & Business) | Android / Termux |
| [**Micro-Tools Handbook**](./guides/micro-tools.md) | Pocket reference of native CLI one-liners & lightweight FOSS utilities | Windows / CLI |

### Scripts & Workflows

| Entry | What it does | Platform |
| :--- | :--- | :--- |
| [**Bookmarks HTML → TXT & CSV**](./guides/bookmarks-to-txt-csv.md) ([script](./scripts/bookmarks-to-txt-csv.py)) | Zero-dependency Python converter preserving folders & dates, with Excel-safe UTF-8 CSV output | Windows / Python |
| [**IMDb ID Clipboard Watcher**](./guides/imdb-id-clipboard.md) ([script](./scripts/imdb-id-clipboard.py)) | Zero-dependency Windows clipboard monitor that converts copied IMDb links straight into `tt`/`nm` IDs | Windows / Python |
| [**Dual-Agent AI Workflow**](./guides/ai-workflow.md) ([`ctx`](./scripts/ctx.ps1), [`exportdiff`](./scripts/export-diff.ps1)) | Web Architect + Local Builder loop with PowerShell 5.1 context & diff helpers | Windows / PowerShell |

### Configs

| Entry | What it does | Platform |
| :--- | :--- | :--- |
| [**Windows Terminal + Starship + Profiles**](./configs/terminal/) | AMOLED Minimal theme, Starship prompt, PowerShell 7 & Git Bash profiles | Windows / Terminal |
| [**VS Code AMOLED Zero-AI Setup**](./configs/vscode/) | Pure-black GitHub Dark Default, zero AI/telemetry, Markdown preview defaults & extension list | Windows / VS Code |

<!--
### Bookmarklets
| Entry | What it does | Platform |
| :--- | :--- | :--- |
| [**Name**](./bookmarklets/file.md) | One-line pitch | Browser |
-->

---

## Why a Repo Instead of Gists?

* **One local folder** instead of scattered hex-ID clones.
* **Clean links & version history** in one place.
* **Easy to browse**—open any file directly on GitHub or grab the raw copy.

<div align="right">
  <sub>Maintained by <a href="https://github.com/rishabhkrmahato">Dr. Rishabh Kumar Mahato</a></sub>
</div>