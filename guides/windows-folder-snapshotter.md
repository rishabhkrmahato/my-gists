[← Back to `my-gists` Index](../README.md)

# Windows Folder Snapshotter (`tre`)

A 100% read-only Windows PowerShell 5.1+ folder snapshotter and Explorer `SendTo` tool that exports **AI-optimized Markdown**, single-file **AMOLED/Light HTML explorers**, classic **Unicode trees**, and **JSON**—with zero external dependencies.

Direct script: [`scripts/tre.ps1`](../scripts/tre.ps1)

---

## Overview & Safety

* **Strictly read-only:** Never modifies, moves, renames, or reads scanned file contents—only reads directory entries and file metadata (`Name`, `Length`, `LastWriteTime`, `Attributes`).
* **Zero external dependencies:** Pure Windows PowerShell 5.1+ and .NET (`System.IO.DirectoryInfo`) with no `tree.com` quirks, Python, or Node required.
* **Loop-safe reparse handling:** Never recurses into child symlinks or directory junctions (marking them `[link]` to prevent cycles), while still scanning an explicitly targeted reparse-point root directory.
* **Graceful error handling:** Captures `UnauthorizedAccessException`, `PathTooLongException`, and I/O failures per node (`[access denied]`, `[path too long]`, `[error]`) without aborting the rest of the tree.

---

## Quick Setup (`PATH` + `.cmd` Wrapper)

1. Place [`tre.ps1`](../scripts/tre.ps1) in a `PATH` folder (e.g., `%USERPROFILE%\Documents\GitHub\_bin\`) alongside a 2-line `tre.cmd` shim so it runs identically from PowerShell, CMD, and `Win + R`:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tre.ps1" %*
```

*(Raw script path if grabbing directly: `raw.githubusercontent.com/rishabhkrmahato/my-gists/refs/heads/main/scripts/tre.ps1` — prepend `https://`.)*

2. *(Optional)* Set `TRE_OUT_DIR` to override the default save directory (`%USERPROFILE%\Downloads`) used by `-Save`, `-Html`, `-Open`, `-Reveal`, and >1 MB clipboard auto-saves.

3. *(Optional)* Register Explorer right-click **SendTo** (`Snapshot Tree (tre)`):

```powershell
tre -InstallSendTo
```

Right-clicking any folder → **Send to → Snapshot Tree (tre)** opens a 4-choice prompt (`[1]` AI Markdown → Clipboard, `[2]` Interactive HTML → Save & Open, `[3]` Classic Tree → Clipboard, `[4]` Full Interactive Menu). Run `tre -UninstallSendTo` to remove `Snapshot Tree (tre).lnk`.

---

## Output Formats

| Flag | Format | Behavior |
| :--- | :--- | :--- |
| `-Md` *(default)* | AI-optimized Markdown | 2-space indented hierarchy with compact header stats (`Folders`, `Files`, `Size`, `Ignored`) and dynamic backtick fencing so inner backticks never break the block. Copies UTF-8 to clipboard unless `-NoClip` or `-Print`. |
| `-Html` | Single-file HTML explorer | Offline AMOLED/Light single-file explorer auto-saved and opened in your default browser (suppress with `-NoOpen`). Includes lazy DOM rendering, debounced search (`140 ms`) with highlighting, clickable top-12 extension chips, depth slider, `> 3000`-node Expand All guard, and one-click **Copy as Markdown** & **Copy Path**. |
| `-Tree` | Classic Unicode tree | Box-drawing (`├──`, `└──`, `│`) directory tree with summary stats; copies to clipboard unless `-NoClip` or `-Print`. |
| `-Json` | Compact JSON | Serialized `meta` + nested `root` tree + `topExtensions` histogram; copies to clipboard unless `-NoClip` or `-Print`. |

---

## Ignore Presets & Filters

* **Universal Safe *(default)*:** Skips OS noise files (`Thumbs.db`, `desktop.ini`, `.DS_Store`) and standard tooling/cache dirs (`$RECYCLE.BIN`, `System Volume Information`, `.git`, `node_modules`, `.venv`, `__pycache__`, `.gradle`, `.idea`, `.vs`, `.next`, `.nuxt`, `.turbo`, `.cache`, `.pytest_cache`, `.mypy_cache`) without blind-ignoring normal words like `build` or `dist`.
* **`-Dev`:** Adds common build/output folders (`dist`, `build`, `out`, `target`, `obj`, `coverage`, `venv`, `vendor`, `.svelte-kit`, `.dart_tool`, `.parcel-cache`, `.angular`, `.tox`).
* **`-All`:** Disables all built-in file and folder ignores (still never recurses into child symlinks/junctions).

| Flag | Alias | Purpose |
| :--- | :--- | :--- |
| `-Depth <N>` | `-L` | Maximum directory depth to traverse (`0` = unlimited). |
| `-OnlyDirs` | `-D` | Show directories only while still rolling up folder file counts and sizes. |
| `-Exclude <p>` | `-X` | Wildcard pattern(s) to exclude by name or relative path (comma-separated). |
| `-Include <p>` | `-I` | Wildcard pattern(s) for files to include; prunes empty branches. |
| `-Fold` | — | Collapse single-child directory chains (`a/b/c`). |
| `-NoHidden` | — | Exclude files and directories with the `Hidden` attribute. |
| `-HideIgnored` | — | Omit ignored folders completely instead of showing `[ignored]` placeholders. |

---

## Output, Privacy & Shell Integration

* **Privacy path masking:** Replaces `%USERPROFILE%` with `~` in headers and JSON metadata by default; pass `-FullPath` to keep the unmasked path.
* **1 MB clipboard guard:** Clipboard copies for `-Md`, `-Tree`, and `-Json` skip payloads over `1 MB` (`1048576` bytes) and automatically save the snapshot to disk instead.

| Flag | Alias | Purpose |
| :--- | :--- | :--- |
| `-Sizes` | `-S` | Show file and recursive folder sizes inline. |
| `-Dates` | — | Show last-modified dates (`dd-MM-yyyy`) inline. |
| `-FullPath` | — | Keep full path instead of masking `USERPROFILE` to `~`. |
| `-Cap <N>` | — | Max tree entries before truncation (default: `25000`; `0` = unlimited). |
| `-Save` | — | Save output file to `TRE_OUT_DIR` or `%USERPROFILE%\Downloads`. |
| `-Out <path>` | `-O` | Explicit output file path or destination directory (implies `-Save`). |
| `-Open` / `-NoOpen` | — | Save and open output in editor/browser, or suppress HTML auto-open. |
| `-Reveal` | — | Save and select output file in File Explorer (implies `-Save`). |
| `-Print` | — | Emit raw payload directly to stdout with zero banners or ANSI codes (errors go to stderr; piping-safe). |
| `-NoClip` | — | Skip copying `-Md`, `-Tree`, or `-Json` output to the Windows clipboard. |
| `-Menu` | `-M` | Open the interactive TrueColor TUI snapshot configurator. |
| `-InstallSendTo` / `-UninstallSendTo` | — | Add or remove `Snapshot Tree (tre).lnk` in Windows `SendTo`. |
| `-SendTo` | — | Explorer SendTo 4-choice snapshot prompt. |
| `-Help` | `-h` | Display the TrueColor CLI reference and cheat sheet (also `--help`, `/?`). |

---

## Practical Examples

```powershell
# Snapshot current directory as AI-optimized Markdown -> clipboard
tre

# Dev preset with folded single-child chains and recursive sizes
tre D:\Repo -Dev -Fold -S

# Generate single-file AMOLED/Light HTML explorer and open in browser
tre . -Html

# Filtered pure-stdout classic tree for piping or redirection
tre . -I *.ps1,*.cmd -Tree -Print

# Register Explorer right-click SendTo menu item
tre -InstallSendTo
```
