# Project: my-gists

**Goal:** Compact repository of practical Windows, Android/Termux, and Web guides, zero-dependency Python/PowerShell/JS helper scripts, and terminal/editor configs. Consumed directly via GitHub markdown/raw links and local scripts.

**Stack & Build:** Zero-build GitHub Pages static reader (`index.html`, `site/`, `.nojekyll`, vendored `marked.min.js`), Markdown guides, Python 3 stdlib, PowerShell 5.1 & browser `.js` scripts (`guides/` + `scripts/`), Windows/Termux CLI & editor setups (`configs/`), standalone single-file browser utilities (`one-offs/`), archived utilities (`archive/`), SVG cover (`assets/`). No CI/CD or build step.

## Key Files

- `.nojekyll`, `index.html`, `site/theme.css`, `site/style.css`, `site/highlight.js`, `site/app.js`, `site/vendor/marked.min.js`, `site/fonts/rishabhkrm.woff2`, `site/fonts/FONT-LICENSE.txt`, `assets/favicon.svg` — Zero-build GitHub Pages tactile book reader (OS-aware `Obsidian + Brass` dark / `Pure White + Brass` light tokens in `site/theme.css`, `480ms` L→R Feathered Page Sweep transition with `.theme-fading` fallback, zero-dep copy-safe syntax highlighting in `site/highlight.js`, collapsed slide-over chapters drawer (`[`/`/`), dead-centered paper leaf, whisper-quiet toggleable `rAF` TOC (`]`, `localStorage`), lazy `sessionStorage`-cached full-book search (bypassed on `127.0.0.1`/`localhost`/`::1`/`*.trycloudflare.com` preview hosts) with `↑`/`↓`/`Enter`, `NEW`/`UPD` badges, slim quiet scrollbars, same-page hash `popstate` guard, `properties|conf|ini|cfg` code modal, `<!-- inputs: ... -->` / `<!-- copy: lines -->` blocks; `*.min.js` auto-skipped by `ctx.ps1`).
- `README.md`, `assets/banner.svg` & `assets/banner-light.svg` — Book-style chapter index (`I. Field Guides` .. `V. Appendix (Archived)`, `Colophon`) with `Entries-29` + `Read Online` (`drrkm.pages.dev/gists`) shields.io badges and dual-theme `960x220` Obsidian/Pure White + Brass bookplate SVGs (stitched spine, pure-CSS typing animation, Camo-safe, `<picture>` in `README.md`, live theme sync in `site/app.js`).
- `guides/` & `scripts/` — 29 indexed entries documented in `README.md` (16 `_bin`-synced scripts listed below, plus standalone PS 5.1 maintenance/audit utilities, zero-dep Python 3 stdlib converters, browser JS helpers, and Windows/Termux/Android field guides covering timestamped `ctx`/`xdf`, `ghbak` `_diffs` exclusion, `flash` `Ctrl+Shift+Enter` Save & Next + `gd` pause/resume + `pwr` power/OLED blackout + Excel `Ctrl+Alt+A` AutoFit, `party`, `prv`, `sym`, `tre`, and OpenSSH/Termux remote).
- `configs/`, `one-offs/` & `archive/` — `configs/` (`terminal/`, `vscode/`, `termux/` AMOLED/zero-AI/F-Droid baselines), `one-offs/` (`bookmark-merger/`, `youtube-playlist-helper/` single-file browser utilities), and `archive/` (`valorant-permablock/`, `espanso/`, `simkl-to-trakt-import-helper/` `[Archived / Unmaintained]` legacy utilities).
- `.gitattributes`, `.gitignore` & `LICENSE` — Enforces `LF` on text/shell/`.ps1`/`.ahk` files, `CRLF` on `*.bat`/`*.cmd`; gitignores `/upcoming!/` for local WIP drafts; canonical MIT `LICENSE` at root.

## Env / Secrets (Names Only)

- `CTX_ROOT_DIR` *(optional override for `ctx.ps1`, `xdf.ps1`, `prv.ps1`, `ghbak.ps1`, & `text-expand.ahk` repo scan/source root; defaults to `Documents\GitHub`)*
- `FLASH_DIR` *(optional storage directory override for `flash.ps1` & `flash-key.ahk`; defaults to `Documents\FlashThoughts`)*
- `FLASH_EDITOR` *(optional editor path or `PATH` command override for `flash.ps1` `-o` & `flash-key.ahk` `Ctrl+O`; overrides Windows default `.txt` app)*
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
- **Live `_bin\` Sync:** `scripts/{ctx,xdf,sym,tre,prv,party,ghbak,gd,pwr,flash}.ps1` and `scripts/{flash-key,rnd-key,terminal-and-newfile,excel-autofit,text-expand,text-expand.example}.ahk` (`ctx.ps1`, `xdf.ps1`, `sym.ps1`, `tre.ps1`, `prv.ps1`, `party.ps1`, `ghbak.ps1`, `gd.ps1`, `pwr.ps1`, `flash.ps1`, `flash-key.ahk`, `rnd-key.ahk`, `terminal-and-newfile.ahk`, `excel-autofit.ahk`, `text-expand.ahk`, `text-expand.example.ahk`) are tracked snapshots kept byte-identical with `_bin\` via `_bin\_sync.ps1`.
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
- **Headers:** Every new standalone first-party source/script file (any language supporting comments, incl. the 16 `_bin`-synced scripts) carries the 7-bit ASCII 2-line `SPDX-License-Identifier: MIT` + `Copyright (c) <current year> Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists` header (`<current year>` of file creation; never bump existing years; skip `site/vendor/`, `configs/`, `archive/espanso/`, and inline `.md` snippets).
