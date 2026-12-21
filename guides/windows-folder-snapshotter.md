[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-folder-snapshotter.md)

# Windows Folder Snapshotter (`tre`)

A 100% read-only Windows PowerShell 5.1+ folder snapshotter and Explorer `SendTo` tool that exports **AI-optimized Markdown**, lean single-file **AG Dark/Light + Brass Apache-style HTML indexes**, classic **Unicode trees**, and **JSON**—with zero external dependencies.

Direct script: [`scripts/tre.ps1`](../scripts/tre.ps1)

Prerequisites: Windows PowerShell 5.1+ (built-in; zero external dependencies).

---

## Overview & Safety

* **Strictly read-only:** Never modifies, moves, renames, or reads scanned file contents—only reads directory entries and file metadata (`Name`, `Length`, `LastWriteTime`, `Attributes`).
* **Zero external dependencies:** Pure Windows PowerShell 5.1+ and .NET (`System.IO.DirectoryInfo`) with no `tree.com` quirks, Python, or Node required.
* **Loop-safe reparse handling:** Inspects Win32 reparse tags so OneDrive/Google Drive cloud placeholders scan normally, while real child symlinks and directory junctions are tagged `[link]` and never recursed (explicitly targeted reparse-point roots are still scanned).
* **Graceful error handling:** Captures `UnauthorizedAccessException`, `PathTooLongException`, and I/O failures per node (`[access denied]`, `[path too long]`, `[error]`) without aborting the rest of the tree.

---

## Quick Setup (`PATH` + `.cmd` Wrapper)

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads tre.ps1, writes tre.cmd, adds PATH)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
New-Item -ItemType Directory -Path $bin -Force | Out-Null
Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/tre.ps1' -OutFile (Join-Path $bin 'tre.ps1')
$cmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0tre.ps1`" %*`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'tre.cmd'), $cmd, $utf8NoBom)

$entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
if ($entries -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $bin) -join ';'), 'User')
}
```

Close and reopen your terminal so Windows loads the updated `PATH`.

</details>

1. Or manually place [`tre.ps1`](../scripts/tre.ps1) in `%USERPROFILE%\Documents\GitHub\_bin\` alongside a 2-line `tre.cmd` shim so it runs identically from PowerShell, CMD, and `Win + R`:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tre.ps1" %*
```

2. *(Optional)* Set `TRE_OUT_DIR` to override the default save directory (`%USERPROFILE%\Downloads`) used by `-Save`, `-Html`, `-Open`, `-Reveal`, and >1 MB clipboard auto-saves.

3. *(Optional)* Register Explorer right-click **SendTo** (`Snapshot Tree (tre)`):

```powershell
tre -InstallSendTo
```

On Windows 11, **Shift + Right-click** (or **Right-click → Show more options**) on any folder → **Send to → Snapshot Tree (tre)** opens a 4-choice prompt (`[1]` AI Markdown → Clipboard, `[2]` Interactive HTML → Save & Open, `[3]` Classic Tree → Clipboard, `[4]` Full Interactive Menu). Run `tre -UninstallSendTo` to remove `Snapshot Tree (tre).lnk`. *(Pairs well with [`sym`](./windows-symlink-maker.md), which also uses `_bin\` and Explorer `SendTo`.)*

---

## Output Formats

| Flag | Format | Behavior |
| :--- | :--- | :--- |
| `-Md` *(default)* | AI-optimized Markdown | 2-space indented hierarchy with compact header stats (`Folders`, `Files`, `Size`, `Ignored`) and dynamic backtick fencing so inner backticks never break the block. Copies UTF-8 to clipboard unless `-NoClip` or `-Print`. *(For packing file contents + `AI_CONTEXT.md`, use [`ctx`](./ai-workflow.md).)* |
| `-Html` | Single-file HTML index | Lean offline AG Dark/Light + Brass Apache `Index of /` table auto-saved and opened in your default browser (suppress with `-NoOpen`). Features an OS-aware theme toggle, clickable breadcrumbs/`../`, monospace `[DIR]`/`[IGN]`/`[LNK]`/`[LIM]`/`[ERR]`/`[   ]` prefixes, clickable `▲`/`▼` sorting on `Name`/`Last modified`/`Size`, and an instant global filter capped at `500` matches. |
| `-Tree` | Classic Unicode tree | Box-drawing (`├──`, `└──`, `│`) directory tree with summary stats; copies to clipboard unless `-NoClip` or `-Print`. |
| `-Json` | Compact JSON | Serialized `meta` + nested `root` tree + `topExtensions` histogram; copies to clipboard unless `-NoClip` or `-Print`. |

---

## Ignore Presets & Filters

* **Universal Safe *(default)*:** Skips OS noise files (`Thumbs.db`, `desktop.ini`, `.DS_Store`) and standard tooling/cache dirs (`$RECYCLE.BIN`, `System Volume Information`, `.git`, `node_modules`, `.venv`, `__pycache__`, `.gradle`, `.idea`, `.vs`, `.next`, `.nuxt`, `.turbo`, `.cache`, `.pytest_cache`, `.mypy_cache`, `.wrangler`, `.ruff_cache`, `.astro`) without blind-ignoring normal words like `build` or `dist`.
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
* **Path expansion & atomic writes:** Expands leading `~` to `%USERPROFILE%` in target paths, `-Out`, `TRE_OUT_DIR`, and `-Menu`, and writes saved files atomically as UTF-8 without BOM (LF).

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

<!-- copy: lines -->
```powershell
# Snapshot current directory as AI-optimized Markdown -> clipboard
tre

# Dev preset with folded single-child chains and recursive sizes
tre D:\Repo -Dev -Fold -S

# Generate single-file AG Dark/Light + Brass HTML index and open in browser
tre . -Html

# Filtered pure-stdout classic tree for piping or redirection
tre . -I "*.ps1,*.cmd" -Tree -Print

# Register Explorer right-click SendTo menu item
tre -InstallSendTo
```

---

<details>
<summary>Common Traps & Edge Cases</summary>

1. **Quote comma-separated `-I` / `-X` patterns:** When calling `tre` through `tre.cmd` from PowerShell, wrap comma-separated lists in quotes (`tre . -I "*.ps1,*.cmd" -Tree -Print`) so `cmd.exe` does not split the list or mangle wildcards. `tre` strips stray outer quotes automatically.
2. **Avoid trailing backslashes inside quoted paths:** `tre "C:\My Dir\" -Dev` escapes the closing quote under Windows `CommandLineToArgvW` parsing and swallows the following flag. Omit the trailing backslash (`tre "C:\My Dir" -Dev`) unless targeting a drive root (`C:\`).
3. **Cloud placeholders vs. real symlinks/junctions:** OneDrive and Google Drive folders set `FILE_ATTRIBUTE_REPARSE_POINT` just like symlinks. `tre` checks the Win32 reparse tag (`FindFirstFileW` `dwReserved0`) so cloud placeholders scan normally, while real symlinks, junctions, and WSL links are tagged `[link]` (`[LNK]` in HTML) and never recursed into.

</details>
