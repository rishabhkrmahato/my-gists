[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-path-toolkit.md)

# Flash Thoughts & Windows PATH Toolkit

A lightweight, zero-dependency Windows `PATH` toolkit combining **Flash Thoughts** (instant CLI & `Ctrl+Alt+F` multi-line thought capture + AI merge bundler) with Windows 11 Explorer & global hotkeys (`Ctrl+Alt+T/N/R`, `Win+~`) and `slug` / `rnd` clipboard micro-CLIs.

Direct scripts: [`flash.ps1`](../scripts/flash.ps1) · [`flash-key.ahk`](../scripts/flash-key.ahk) · [`terminal-and-newfile.ahk`](../scripts/terminal-and-newfile.ahk) · [`rnd-key.ahk`](../scripts/rnd-key.ahk) · [`slug.ps1`](../scripts/slug.ps1) · [`rnd.ps1`](../scripts/rnd.ps1)

Prerequisites: Windows PowerShell 5.1+ (built-in), [AutoHotkey v2](https://www.autohotkey.com/) (Windows automation/hotkey engine; optional for `Ctrl+Alt+F` and Section 2), and [Windows Terminal](https://github.com/microsoft/terminal) (for `Ctrl+Alt+T` / `Win+~`; optional setup in [`configs/terminal/README.md`](../configs/terminal/README.md)).

---

## 1. Flash Thoughts (Flagship)

Capture fleeting ideas in under two seconds from any window or terminal, append them with `[dd-MM-yyyy HH:mm]` timestamps to `Documents\FlashThoughts\flash.txt` (overridable via `FLASH_DIR`), and periodically fold them into a curated `master-ideas.md`.

Scripts: [`scripts/flash.ps1`](../scripts/flash.ps1) & [`scripts/flash-key.ahk`](../scripts/flash-key.ahk)

### Fast-Capture Loop

1. **Anywhere in Windows (`Ctrl+Alt+F`):** [`flash-key.ahk`](../scripts/flash-key.ahk) opens a compact, always-on-top multi-line popup (`Ctrl+Enter` saves, `Esc` cancels, tooltip confirms `[dd-MM-yyyy HH:mm]`).
2. **In any terminal (`flash <idea>`):** [`flash.ps1`](../scripts/flash.ps1) logs single-line thoughts immediately, accepts piped stdin (`"line 1","line 2" | flash`), or reads the clipboard (`flash -p`).
3. **Preserve special shell characters:** Single-argument flags are only matched when passed alone (`flash -o` opens the file, whereas `flash fix -o flag handling` saves verbatim). Use `-n` to force-save literal flag tokens (`flash -n -o`), or use `-i` / `-p` / `Ctrl+Alt+F` for notes containing `( ) % & $`.

### `flash` CLI Reference

| Command | Action |
| :--- | :--- |
| `flash <idea>` | Append a timestamped `[dd-MM-yyyy HH:mm]` entry to `flash.txt` |
| `flash` | Print the last 10 entries from `flash.txt` |
| `flash -i` | Interactive multi-line capture (empty line saves, `Ctrl+C` cancels) |
| `flash -p` | Save current clipboard text (preserves multi-line indentation) |
| `<input> \| flash` | Save PowerShell pipeline or redirected stdin text |
| `flash -o` | Open `flash.txt` ([VS Code](https://code.visualstudio.com/) → [Notepad++](https://notepad-plus-plus.org/) (lightweight Windows editor) → Notepad fallback; [VS Code config](../configs/vscode/README.md)) |
| `flash -m` | Open `master-ideas.md` |
| `flash -ai` | Copy AI merge prompt + `master-ideas.md` + `flash.txt` to clipboard |
| `flash -clear` | Prompt `y/N`, back up `flash.txt` to `flash.bak`, and clear `flash.txt` |
| `flash -n <text>` | Force-save text verbatim (e.g. `flash -n -o`) |
| `flash -h` | Show quick guide |

### Weekly AI Merge Workflow (`-ai`)

1. Bundle `master-ideas.md` + `flash.txt` + merge prompt to clipboard:

   ```powershell
   flash -ai
   ```

2. Paste into your AI chat (optionally appending mobile/extra notes under the bottom header; the prompt asks for a 4-backtick fence so inner code blocks never break).

3. Open `master-ideas.md`, paste the updated list, and save:

   ```powershell
   flash -m
   ```

4. Safely rotate `flash.txt` (backs up to `flash.bak` first):

   ```powershell
   flash -clear
   ```

> [!NOTE]
> Set the `FLASH_DIR` environment variable to point both `flash.ps1` and `flash-key.ahk` at a custom folder (for example, a synced cloud drive folder) instead of `Documents\FlashThoughts`.

---

## 2. Explorer & Global Hotkeys (AHK v2)

Install AutoHotkey v2 with `winget install --id AutoHotkey.AutoHotkey -e` (then close and reopen your terminal). The `Win+~` Quake cold-start guard uses Windows Terminal (`wt.exe`).

Scripts: [`scripts/terminal-and-newfile.ahk`](../scripts/terminal-and-newfile.ahk) & [`scripts/rnd-key.ahk`](../scripts/rnd-key.ahk)

| Shortcut | Scope | Behavior |
| :--- | :--- | :--- |
| **`Ctrl+Alt+T`** | File Explorer & Desktop | Queries the active Windows 11 Explorer tab via `IShellBrowser` COM (or Desktop), opens Windows Terminal (`wt.exe -d`) in that exact directory, and focuses the new window. |
| **`Ctrl+Alt+N`** | File Explorer & Desktop | Prompts for a filename and creates a 0-byte file—supports dotfiles (`.env`), nested paths (`src/app.js`, auto-creating parent folders), and rejects Windows reserved names (`CON`, `PRN`, `AUX`, `NUL`, `COM1–9`, `LPT1–9`) or illegal characters. |
| **`Win+~`** (`#sc029`) | Global (when `WindowsTerminal.exe` is closed) | Cold-start + focus guard: launches Quake Mode (`wt.exe -w _quake`), waits for `CASCADIA_HOSTING_WINDOW_CLASS`, and forces keyboard focus (`WinRestore` / `WinActivate` retry loop). Once `WindowsTerminal.exe` is running, the guard yields to Windows Terminal's native `Win+~` Quake toggle. |
| **`Ctrl+Alt+R`** | Global (any app) | Generates a `yyMMdd_xxxx` lowercase hex token, copies it to the clipboard (with 3x busy retry), and shows a brief tooltip. |

---

## 3. Clipboard Micro-CLIs (`slug` & `rnd`)

Scripts: [`scripts/slug.ps1`](../scripts/slug.ps1) & [`scripts/rnd.ps1`](../scripts/rnd.ps1)

* **`slug`** — Converts command-line arguments, pipeline/stdin text, or current clipboard contents into a clean lowercase URL slug, writes it to stdout, and copies it back to the clipboard (never overwriting the clipboard on empty input):
  * Transliterates non-decomposing Latin characters (`ß` → `ss`, `æ` → `ae`, `œ` → `oe`, `ø` → `o`, `ł` → `l`, `đ`/`ð` → `d`, `þ` → `th`) and strips Unicode FormKD diacritics.
  * Expands symbols cleanly (`&` → `and`, `%` → `percent`, `$` → `dollar`) and drops smart/straight apostrophes before collapsing separators to `-`.
  * Tip: Run bare `slug` (clipboard mode) or `"text & more" | slug` to avoid CMD `%` and `&` parsing quirks.
* **`rnd`** — Generates a sortable `yyMMdd_xxxx` filename token (e.g., `261214_9a3f`), copies it to the clipboard, and prints it to stdout.

---

## 4. One-Time Setup & Auto-Start

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads all 6 scripts, writes .cmd shims & start-hotkeys.ahk, adds PATH)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$base = 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
New-Item -ItemType Directory -Path $bin -Force | Out-Null

foreach ($file in @('flash.ps1', 'slug.ps1', 'rnd.ps1', 'flash-key.ahk', 'rnd-key.ahk', 'terminal-and-newfile.ahk')) {
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile (Join-Path $bin $file)
}
foreach ($cmdName in @('flash', 'slug', 'rnd')) {
    $cmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0$cmdName.ps1`" %*`r`n"
    [System.IO.File]::WriteAllText((Join-Path $bin "$cmdName.cmd"), $cmd, $utf8NoBom)
}

$launcher = @'
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

scripts := ["flash-key.ahk", "rnd-key.ahk", "terminal-and-newfile.ahk"]
for name in scripts {
    full := A_ScriptDir "\" name
    if FileExist(full)
        try Run('"' A_AhkPath '" "' full '"')
}
'@
[System.IO.File]::WriteAllText((Join-Path $bin 'start-hotkeys.ahk'), ($launcher + "`n"), $utf8NoBom)

$entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
if ($entries -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $bin) -join ';'), 'User')
}
```

Close and reopen your terminal so Windows loads `%USERPROFILE%\Documents\GitHub\_bin\` on `PATH`.

</details>

### 1. Put the CLI scripts on `PATH`

If setting up manually, drop [`flash.ps1`](../scripts/flash.ps1), [`slug.ps1`](../scripts/slug.ps1), and [`rnd.ps1`](../scripts/rnd.ps1) into `%USERPROFILE%\Documents\GitHub\_bin\` alongside a 2-line `.cmd` wrapper for each (`flash.cmd`, `slug.cmd`, `rnd.cmd`) so they work identically from PowerShell, CMD, and `Win + R`:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0<name>.ps1" %*
```

*(Replace `<name>` with `flash`, `slug`, or `rnd`.)*

### 2. Auto-start the AHK v2 hotkeys cleanly

Drop [`flash-key.ahk`](../scripts/flash-key.ahk), [`rnd-key.ahk`](../scripts/rnd-key.ahk), and [`terminal-and-newfile.ahk`](../scripts/terminal-and-newfile.ahk) into `%USERPROFILE%\Documents\GitHub\_bin\`, save this tiny allowlist launcher alongside them as `start-hotkeys.ahk`, and place **one shortcut** to `start-hotkeys.ahk` in `shell:startup`:

<details>
<summary>How to add start-hotkeys.ahk to shell:startup</summary>

1. Press `Win + R`, type `shell:startup`, and press **Enter** to open your Windows Startup folder.
2. Right-click inside the folder → **New → Shortcut** (or right-click `start-hotkeys.ahk` → **Create shortcut** and move it into `shell:startup`).
3. Double-click `start-hotkeys.ahk` once right away so hotkeys are active without rebooting.

</details>

```autohotkey
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

scripts := ["flash-key.ahk", "rnd-key.ahk", "terminal-and-newfile.ahk"]
for name in scripts {
    full := A_ScriptDir "\" name
    if FileExist(full)
        try Run('"' A_AhkPath '" "' full '"')
}
```

Each child script runs isolated via `#SingleInstance Force` and exits the launcher immediately. Double-click `start-hotkeys.ahk` (or any individual `.ahk` file) to reload after edits, or stop all running AHK scripts from any terminal:

```bat
taskkill /im AutoHotkey* /f
```
