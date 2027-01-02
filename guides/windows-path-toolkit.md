[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-path-toolkit.md)

# Flash Thoughts & Windows PATH Toolkit

A lightweight, zero-dependency Windows `PATH` toolkit combining **Flash Thoughts** (instant CLI & `Ctrl+Alt+F` multi-line thought capture + AI verbatim sorter), Windows 11 Explorer & global/Excel hotkeys (`Ctrl+Alt+T/N/R/A`, `Win+~`), **`gd`** (clean Google Drive for Desktop pause/resume with zero-Admin auto-resume), and **`pwr`** (fast lock, display off, OLED blackout, sleep, shutdown/reboot/abort).

Direct scripts: [`flash.ps1`](../scripts/flash.ps1) · [`flash-key.ahk`](../scripts/flash-key.ahk) · [`terminal-and-newfile.ahk`](../scripts/terminal-and-newfile.ahk) · [`rnd-key.ahk`](../scripts/rnd-key.ahk) · [`excel-autofit.ahk`](../scripts/excel-autofit.ahk) · [`gd.ps1`](../scripts/gd.ps1) · [`pwr.ps1`](../scripts/pwr.ps1)

Prerequisites: Windows PowerShell 5.1+ (built-in), [AutoHotkey v2](https://www.autohotkey.com/) (Windows automation/hotkey engine; optional for `Ctrl+Alt+F` and Section 2), and [Windows Terminal](https://github.com/microsoft/terminal) (for `Ctrl+Alt+T` / `Win+~`; optional setup in [`configs/terminal/README.md`](../configs/terminal/README.md)).

---

## 1. Flash Thoughts (Flagship)

Capture fleeting ideas in under two seconds from any window or terminal, append them with `[dd-MM-yyyy HH:mm]` timestamps to `Documents\FlashThoughts\flash.txt` (overridable via `FLASH_DIR`), and triage them in place inside one file with `flash -ai`.

Scripts: [`scripts/flash.ps1`](../scripts/flash.ps1) & [`scripts/flash-key.ahk`](../scripts/flash-key.ahk)

### Fast-Capture Loop

1. **Anywhere in Windows (`Ctrl+Alt+F`):** [`flash-key.ahk`](../scripts/flash-key.ahk) opens a dark, always-on-top multi-line popup with a muted recent-entry preview, a DPI-safe footer (full-width shortcut hint row above the buttons), `Ctrl+O` quick-open (`flash.txt`, using the same editor order as `flash -o`), `Ctrl+Backspace` word delete, and a proactive amber warning strip if an unsaved `flash.txt` tab is open in VS Code or Notepad++ (**`Ctrl+Enter`** saves & closes and returns focus to your prior window, **`Ctrl+Shift+Enter`** saves & next—saving, clearing the box, refreshing the recent preview, and keeping the popup focused—and `Esc` cancels).
2. **In any terminal (`flash <idea>`):** [`flash.ps1`](../scripts/flash.ps1) logs single-line thoughts immediately, accepts piped stdin (`"line 1","line 2" | flash`), or reads the clipboard (`flash -p`).
3. **Preserve special shell characters:** Single-argument flags are only matched when passed alone (`flash -o` opens the file, whereas `flash fix -o flag handling` saves verbatim). Use `-n` to force-save literal flag tokens (`flash -n -o`), or use `-i` / `-p` / `Ctrl+Alt+F` for notes containing `( ) % & $`.

### `flash` CLI Reference

| Command | Action |
| :--- | :--- |
| `flash <idea>` | Append a timestamped `[dd-MM-yyyy HH:mm]` entry to `flash.txt` |
| `flash` | Print the last 10 entries from `flash.txt` (with section header) |
| `flash -i` | Interactive multi-line capture (empty line saves, `Ctrl+C` cancels) |
| `flash -p` | Save current clipboard text (preserves multi-line indentation) |
| `<input> \| flash` | Save PowerShell pipeline or redirected stdin text |
| `flash -o` | Open `flash.txt` (same as `Ctrl+O`): `FLASH_EDITOR` → Windows' default `.txt` app (skipping Windows Notepad) → [VS Code](https://code.visualstudio.com/) → [Notepad++](https://notepad-plus-plus.org/) (lightweight Windows editor) → Notepad fallback; [VS Code config](../configs/vscode/README.md) |
| `flash -ai` | Copy verbatim sorter bundle (`flash.txt` + prompt) and open `[R] Replace / [C] Clear / [Enter] Exit` loop |
| `flash -raw` | Copy raw `flash.txt` directly to clipboard (non-blocking, zero prompt) |
| `flash -clear` | Prompt `y/N`, back up `flash.txt` to `flash.bak`, and clear `flash.txt` |
| `flash -undo` | Preview line counts and atomically swap `flash.txt` ↔ `flash.bak` (`y/N`) |
| `flash -n <text>` | Force-save text verbatim (e.g. `flash -n -raw`) |
| `flash -h` | Show rounded-box TrueColor quick guide |

### Weekly AI Triage Workflow (`-ai`)

1. Copy the verbatim sorter bundle to your clipboard and start the wait loop:

   ```powershell
   flash -ai
   ```

2. Paste into your AI chat (append any mobile/Keep notes below the bottom heading). The prompt instructs the AI to group lines verbatim under `=== PROJECT / TOPIC ===` headings inside one 4-backtick fence without rewriting or dropping anything.

3. Copy the sorted block from the AI and press **`R`** back in the waiting terminal: `flash -ai` blocks accidental re-pasting of the outgoing bundle, strips only the outer fence, preserves any new thoughts captured via `Ctrl+Alt+F` while waiting, previews line counts (with a `<50%` shrink alert), backs up the previous `flash.txt` to `flash.bak`, and atomically replaces `flash.txt`. (Press **`C`** to back up and clear instead, or **`Enter`/`Esc`** to exit.)

4. Need to roll back the last replace or clear? Atomically swap `flash.txt` and `flash.bak`:

   ```powershell
   flash -undo
   ```

> [!NOTE]
> Set `FLASH_DIR` to point both `flash.ps1` and `flash-key.ahk` at a custom folder (for example, a synced cloud drive folder) instead of `Documents\FlashThoughts`. Optionally set `FLASH_EDITOR` (full path or command on `PATH`) to override the editor used by `flash -o` and `Ctrl+O` before falling back to Windows' default `.txt` app (skipping Windows Notepad).

---

## 2. Explorer & Global Hotkeys (AHK v2)

Install AutoHotkey v2 with `winget install --id AutoHotkey.AutoHotkey -e` (then close and reopen your terminal). The `Win+~` Quake cold-start guard uses Windows Terminal (`wt.exe`).

Scripts: [`scripts/terminal-and-newfile.ahk`](../scripts/terminal-and-newfile.ahk), [`scripts/rnd-key.ahk`](../scripts/rnd-key.ahk), & [`scripts/excel-autofit.ahk`](../scripts/excel-autofit.ahk)

| Shortcut | Scope | Behavior |
| :--- | :--- | :--- |
| **`Ctrl+Alt+T`** | File Explorer & Desktop | Queries the active Windows 11 Explorer tab via `IShellBrowser` COM (or Desktop), opens Windows Terminal (`wt.exe -d`) in that exact directory, and focuses the new window. |
| **`Ctrl+Alt+N`** | File Explorer & Desktop | Prompts for a filename and creates a 0-byte file—supports dotfiles (`.env`), nested paths (`src/app.js`, auto-creating parent folders), and rejects Windows reserved names (`CON`, `PRN`, `AUX`, `NUL`, `COM1–9`, `LPT1–9`) or illegal characters. |
| **`Win+~`** (`#sc029`) | Global (when `WindowsTerminal.exe` is closed) | Cold-start + focus guard: launches Quake Mode (`wt.exe -w _quake`), waits for `CASCADIA_HOSTING_WINDOW_CLASS`, and forces keyboard focus (`WinRestore` / `WinActivate` retry loop). Once `WindowsTerminal.exe` is running, the guard yields to Windows Terminal's native `Win+~` Quake toggle. |
| **`Ctrl+Alt+R`** | Global (any app) | Generates a `yyMMdd_xxxx` lowercase hex token, copies it to the clipboard (with 3x busy retry), and shows a brief tooltip. |
| **`Ctrl+Alt+A`** | Microsoft Excel (`EXCEL.EXE`) | Targets the active Excel window via `EXCEL71` `AccessibleObjectFromWindow` COM (`ComObjActive` fallback, `#DllLoad oleacc`) and AutoFits `UsedRange` columns and rows without losing selection (restores `ScreenUpdating`), with ToolTip guards for cell-edit mode, non-worksheets, and protected sheets. |

> [!NOTE]
> Looking for `slug` or `rnd` text generation? The standalone CLIs were retired in favor of the zero-dep `;;slug` and `;;rnd` triggers in [`guides/windows-text-expander.md`](./windows-text-expander.md) (while `Ctrl+Alt+R` stays active via `rnd-key.ahk`).

**Optional — Reuse Explorer tabs for external opens:** Windows 11 does not natively merge external folder opens or `-Reveal` (`explorer.exe /select,`) calls into existing File Explorer tabs. Install [`w4po/ExplorerTabUtility`](https://github.com/w4po/ExplorerTabUtility) (signed, `winget install --id w4po.ExplorerTabUtility -e`) as the upstream FOSS fix—or, if preserving `/select,` file highlighting inside reused tabs matters, use the community fork [`lazyalex616/ExplorerTabPlus`](https://github.com/lazyalex616/ExplorerTabPlus) (`v2.6.0+`, portable .NET Framework 4.8.1; pin with `AutoUpdate: false`).

---

## 3. Google Drive Pause & Auto-Resume (`gd`)

Pause [Google Drive for Desktop](https://www.google.com/drive/download/) during heavy Git or coding sessions (preventing file locks on active Git repos or [`ghbak`](./github-auto-backup.md) backup archives) and let a zero-Admin Windows Task Scheduler one-shot timer (`GD_AutoResume`, default `2h`) bring it back quietly in the tray (`--startup_mode`) without stealing focus.

Script: [`scripts/gd.ps1`](../scripts/gd.ps1)

| Command | Action |
| :--- | :--- |
| `gd` / `gd status` | Rounded-box card showing process state (version, PIDs, uptime), armed `GD_AutoResume` time, and boot auto-start state |
| `gd off [dur]` | Send graceful `--quit` (15s timeout), then arm `GD_AutoResume` (default `2h`; bare minutes `45`, `Xm`, decimal `1.5h`, `XhYm`, or `0`; max `7d` / `10080m`) |
| `gd off -NoTimer` | Quit Drive and clear any existing `GD_AutoResume` task (stays off until `gd on` or reboot) |
| `gd off -Force` | Force-kill `GoogleDriveFS.exe` if graceful `--quit` exceeds 15s (never touches `msedgewebview2.exe`) |
| `gd on` | Unregister `GD_AutoResume`, launch `GoogleDriveFS.exe --startup_mode` detached, confirm startup (8s), and show status |
| `gd -h` | Rounded-box TrueColor command reference and cheat sheet |

<details>
<summary>How GD_AutoResume, boot auto-start detection & edge cases work</summary>

- **Install lookup:** Checks `HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall\{6BBAE539-2232-434A-A4E5-9A33560C6283}\InstallLocation` first, then scans `%ProgramFiles%\Google\Drive File Stream` for the highest `[version]` subfolder containing `GoogleDriveFS.exe` (falling back to `launch.bat`). Set `GDRIVE_DIR` to override both (skips registry lookup).
- **Zero-Admin headless resume:** `GD_AutoResume` runs `conhost.exe --headless powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "<path>\gd.ps1" -Resume` with `LogonType Interactive` and `RunLevel Limited`, so Google Drive gets a real system-tray icon with zero UAC prompts or console flash.
- **Laptop sleep/wake safety:** Deliberately omits `EndBoundary` and `DeleteExpiredTaskAfter` so `-StartWhenAvailable` resumes Drive cleanly after waking past the scheduled time; `-Resume`, `gd on`, and `gd off -NoTimer` handle task cleanup.
- **Boot auto-start reading:** Inspects `HKCU`/`HKLM`/`WOW6432Node` `...\Run` plus Startup folders *and* Task Manager's `Explorer\StartupApproved\*` binary flag (`0x02`/`0x06` = Enabled, `0x03`/`0x07` = Disabled). Leave Drive auto-start enabled in Drive preferences and use `gd off` before Git/backup sessions.
- **Manual `gd.cmd` shim:** Place `gd.ps1` in `%USERPROFILE%\Documents\GitHub\_bin\` next to a 3-line `gd.cmd` wrapper:
  ```bat
  @echo off
  powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0gd.ps1" %*
  EXIT /B %ERRORLEVEL%
  ```
- **Idempotency & safety:** `gd off` on an already-stopped Drive still updates/clears the timer. If graceful `--quit` times out without `-Force`, `gd off` exits `1` and leaves any existing timer untouched.

</details>

---

## 4. Windows Power Controls (`pwr`)

Fast PowerShell 5.1+ CLI for locking, turning displays off, showing a stay-awake pure-black OLED overlay, sleeping, scheduling/aborting shutdowns or restarts, and cancelling pending timers.

Script: [`scripts/pwr.ps1`](../scripts/pwr.ps1)

| Command | Action |
| :--- | :--- |
| `pwr` / `pwr -h` | Show the rounded-box TrueColor command reference and cheat sheet |
| `pwr lock` (`l`) | Lock the workstation immediately (`LockWorkStation`, no prompt) |
| `pwr screen` (`scr`) | Turn displays off after 450 ms (`WM_SYSCOMMAND` / `SC_MONITORPOWER`; triggers Modern Standby on `S0ix` laptops) |
| `pwr black` (`blk`) | Pure `#000000` OLED stay-awake overlay across all monitors; any key or mouse click/move exits |
| `pwr sleep` (`s`) | Suspend the system to sleep after 300 ms (`PowrProf.dll` `SetSuspendState`) |
| `pwr off` (`sd [-t <sec>] [-f]`) | Shut down PC (`shutdown.exe /s`; optional `-Delay` / `-t` `0..315360000` s, prompts `[y/N]` unless `-Force` / `-f`) |
| `pwr reboot` (`r [-t <sec>] [-f]`) | Restart PC (`shutdown.exe /r`; optional `-Delay` / `-t` `0..315360000` s, prompts `[y/N]` unless `-Force` / `-f`) |
| `pwr abort` (`a`) | Cancel a pending shutdown or restart (`shutdown.exe /a`; handles "none scheduled" cleanly) |

<details>
<summary>OLED blackout mechanics, SetSuspendState vs. rundll32 & manual pwr.cmd shim</summary>

- **OLED blackout mechanics:** Enables Per-Monitor DPI V2 (`SetProcessDpiAwarenessContext(-4)`, falling back to `SetProcessDPIAware`) so borderless `#000000` forms cover each monitor's full bounds accurately across mixed-DPI setups. Calls `SetThreadExecutionState(ES_KEEP_AWAKE)` to keep the system awake, hides the cursor, and restores both execution state (`ES_CONTINUOUS`) and cursor/forms inside `finally`. Applies a 500 ms startup debounce on key/click/move events (so launching via `Enter` won't immediately dismiss it) plus a 24 px screen-space move threshold against sensor jitter. Refuses non-interactive or SSH sessions (`SSH_CONNECTION`/`SSH_TTY`).
- **`SetSuspendState` vs. `rundll32` Hibernate pitfall:** Avoid `rundll32 powrprof.dll,SetSuspendState 0,1,0`—`rundll32` passes an incompatible signature that can trigger **Hibernate** instead of Sleep on machines with hibernation enabled. `pwr sleep` P/Invokes `PowrProf.dll` `SetSuspendState($false, $false, $false)` directly with exact booleans.
- **Manual `pwr.cmd` shim:** Place `pwr.ps1` in `%USERPROFILE%\Documents\GitHub\_bin\` next to a 3-line `pwr.cmd` wrapper:
  ```bat
  @echo off
  powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0pwr.ps1" %*
  EXIT /B %ERRORLEVEL%
  ```

</details>

---

## 5. One-Time Setup & Auto-Start

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads all 7 scripts, writes flash.cmd/gd.cmd/pwr.cmd & start-hotkeys.ahk, adds PATH)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$base = 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
New-Item -ItemType Directory -Path $bin -Force | Out-Null

foreach ($file in @('flash.ps1', 'flash-key.ahk', 'rnd-key.ahk', 'terminal-and-newfile.ahk', 'excel-autofit.ahk', 'gd.ps1', 'pwr.ps1')) {
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile (Join-Path $bin $file)
}
$cmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0flash.ps1`" %*`r`nEXIT /B %ERRORLEVEL%`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'flash.cmd'), $cmd, $utf8NoBom)
$gdCmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0gd.ps1`" %*`r`nEXIT /B %ERRORLEVEL%`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'gd.cmd'), $gdCmd, $utf8NoBom)
$pwrCmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0pwr.ps1`" %*`r`nEXIT /B %ERRORLEVEL%`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'pwr.cmd'), $pwrCmd, $utf8NoBom)

$launcher = @'
#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

scripts := ["flash-key.ahk", "rnd-key.ahk", "terminal-and-newfile.ahk", "excel-autofit.ahk"]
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

*(To auto-start the `;;` text expander alongside these, download `text-expand.ahk` / `text-expand.example.ahk` from [`guides/windows-text-expander.md`](./windows-text-expander.md) and append `"text-expand.ahk"` to `scripts` in `start-hotkeys.ahk`.)*

Close and reopen your terminal so Windows loads `%USERPROFILE%\Documents\GitHub\_bin\` on `PATH`.

</details>

### 1. Put the CLI script on `PATH`

If setting up manually, drop [`flash.ps1`](../scripts/flash.ps1) into `%USERPROFILE%\Documents\GitHub\_bin\` alongside a 3-line `flash.cmd` wrapper so it works identically from PowerShell, CMD, and `Win + R`:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0flash.ps1" %*
EXIT /B %ERRORLEVEL%
```

### 2. Auto-start the AHK v2 hotkeys cleanly

Drop [`flash-key.ahk`](../scripts/flash-key.ahk), [`rnd-key.ahk`](../scripts/rnd-key.ahk), [`terminal-and-newfile.ahk`](../scripts/terminal-and-newfile.ahk), and [`excel-autofit.ahk`](../scripts/excel-autofit.ahk) into `%USERPROFILE%\Documents\GitHub\_bin\`, save this tiny allowlist launcher alongside them as `start-hotkeys.ahk`, and place **one shortcut** to `start-hotkeys.ahk` in `shell:startup`:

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

scripts := ["flash-key.ahk", "rnd-key.ahk", "terminal-and-newfile.ahk", "excel-autofit.ahk"]
for name in scripts {
    full := A_ScriptDir "\" name
    if FileExist(full)
        try Run('"' A_AhkPath '" "' full '"')
}
```

*(If you also install [`text-expand.ahk`](./windows-text-expander.md), add `"text-expand.ahk"` to the `scripts` array above.)*

Each child script runs isolated via `#SingleInstance Force` and exits the launcher immediately. Double-click `start-hotkeys.ahk` (or any individual `.ahk` file) to reload after edits, or stop all running AHK scripts from any terminal:

```bat
taskkill /im AutoHotkey* /f
```
