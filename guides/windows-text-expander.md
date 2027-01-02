[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-text-expander.md)

# Windows Text Expander (AHK v2)

A lean, zero-dependency native [AutoHotkey v2](https://www.autohotkey.com/) `;;` text expander replacing heavy background snippet managers—complete with Win+V-safe clipboard pasting, `$|$` caret placement, native CSPRNG/UUID/slug generators, a dark live cheat-sheet, and a clean gitignored boundary for personal snippets.

Direct scripts: [`text-expand.ahk`](../scripts/text-expand.ahk) · [`text-expand.example.ahk`](../scripts/text-expand.example.ahk)

Prerequisites: AutoHotkey v2 (`winget install --id AutoHotkey.AutoHotkey -e`). For `shell:startup` auto-launch via `start-hotkeys.ahk`, see [`guides/windows-path-toolkit.md`](./windows-path-toolkit.md).

---

## 1. How It Works & Controls

* **Pure `;;` trigger namespace:** Configured with `#Hotstring ? O T` and `#Hotstring EndChars` (`Space`, `Tab`, `Enter`), so the ending delimiter is swallowed cleanly with zero accidental word collisions. Type any trigger followed by `Space`, `Tab`, or `Enter` (`;;?` fires instantly via `:*X:`).
* **Instant dark cheat-sheet (`;;?`):** Parses both `text-expand.ahk` (`Common`) and `text-expand.private.ahk` (`Private`) live—type to filter by trigger, description, or scope; press `Enter` or double-click to copy the trigger and restore focus to the previous window (`Esc` closes).
* **Scoped pause toggle (`LCtrl+LAlt+E`):** Flips a `#HotIf CanExpand()` gate instead of calling `Suspend`, keeping the script responsive and updating the tray icon (green when ON, red when PAUSED) and tooltip.
* **Tray menu:** Toggle `Enabled (LCtrl+LAlt+E)`, open `Cheat Sheet (;;?)` (default double-click action), `Edit Common Snippets`, `Edit Private Snippets`, `Reload`, and `Exit`.
* **Excluded apps:** Expansion is automatically disabled inside `Bitwarden.exe`, `KeePassXC.exe`, `mstsc.exe`, and the cheat-sheet window itself.
* **Win+V-safe paste & caret placement:** `PasteText(...)` writes UTF-16 text via Win32 clipboard APIs tagged with `ExcludeClipboardContentFromMonitorProcessing`, `CanIncludeInClipboardHistory`, and `CanUploadToCloudClipboard` set to `0`, pastes via `^v` (`+{Insert}` in `mintty.exe`), moves the caret back to `$|$` (UTF-16 surrogate-aware), and restores the prior clipboard after 350 ms.

---

## 2. Built-In Generic Snippets

All triggers below live in [`text-expand.ahk`](../scripts/text-expand.ahk).

| Group | Trigger | Output / Behavior |
| :--- | :--- | :--- |
| **Meta** | `;;?` | Open live dark cheat-sheet *(instant, no delimiter needed)* |
| **Dates & Time** | `;;d` | Current date (`dd-MM-yyyy`) |
| | `;;iso` | ISO date (`yyyy-MM-dd`) |
| | `;;t` | Current time, 24h (`HH:mm`) |
| | `;;t12` | Current time, 12h (`hh:mm AM/PM`) |
| | `;;dt` | Date and time (`dd-MM-yyyy HH:mm`) |
| | `;;fdt` | Compact filename timestamp (`yyyyMMdd_HHmm`) |
| **Symbols & Emote** | `;;rs` | Indian Rupee sign (`₹`) |
| | `;;em` / `;;en` | Em dash (`—`) / En dash (`–`) |
| | `;;ar` / `;;lar` | Right arrow (`→`) / Left arrow (`←`) |
| | `;;dar` / `;;uar` | Down arrow (`↓`) / Up arrow (`↑`) |
| | `;;bar` / `;;var` | Bent step-down arrow (`↳`) / Short down pointer (`▾`) |
| | `;;ck` / `;;xx` | Check mark (`✓`) / Cross mark (`✗`) |
| | `;;deg` / `;;pm` | Degree symbol (`°`) / Plus-minus sign (`±`) |
| | `;;glhf` | `❤️ ༼ つ ◕_◕ ༽つ GLHF` *(clipboard-safe paste)* |
| **Markdown & Wraps** | `;;cb` | Fenced code block with caret at language hint |
| | `;;link` | `[](url)` — auto-fills clipboard URL if valid `http(s)://` (≤ 2048 chars), caret inside `[]` |
| | `;;det` | `<details><summary>…</summary></details>` block *(caret inside `<summary>`)* |
| | `;;todo` | Markdown task checkbox (`- [ ] `) |
| | `;;cm` | `<!--  -->` HTML / Markdown comment *(caret centered inside)* |
| **Zero-Dep Generators** | `;;pass` | 20-char `BCryptGenRandom` CSPRNG password *(typed directly, never touches clipboard)* |
| | `;;uuid` | Lowercase UUID v4 via `CoCreateGuid` *(typed directly, never touches clipboard)* |
| | `;;rnd` | Sortable timestamped filename token (`yyMMdd_xxxx`) |
| | `;;slug` | Lowercase URL slug from clipboard (Latin transliteration, FormKD strip, `&`/`%`/`$` expansion, 500-char cap) |
| **Resolved Paths** | `;;dl` | `%USERPROFILE%\Downloads` |
| | `;;docs` / `;;desk` | `Documents` / `Desktop` |
| | `;;gh` | GitHub workspace root *(respects `CTX_ROOT_DIR`, defaults to `Documents\GitHub`)* |
| | `;;bin` | Toolkit directory (`A_ScriptDir`) |

*(Generators use native Windows DLLs—zero Python, PowerShell, or external binaries spawned. For global `Ctrl+Alt+R` `yyMMdd_xxxx` generation, pair with `rnd-key.ahk` in [`windows-path-toolkit.md`](./windows-path-toolkit.md).)*

---

## 3. Personal / PII Boundary (`#Include *i`)

`text-expand.ahk` ends with `#Include *i %A_ScriptDir%\text-expand.private.ahk` so personal values stay completely outside public repos while the script still runs cleanly when no private file exists.

1. **Seed your private file:** Copy [`text-expand.example.ahk`](../scripts/text-expand.example.ahk) to `text-expand.private.ahk` alongside `text-expand.ahk`—or click **Tray → Edit Private Snippets**, which auto-copies the template on first run and opens it in VS Code (Notepad fallback).
2. **Replace placeholders** with your own values, save, and click **Tray → Reload**.
3. **Payload rules:**
   * Keep `text-expand.private.ahk` as an `#Include` payload only—do **not** add `#Requires`, `#Hotstring`, or `#HotIf` inside it.
   * Put `; Description` on the line **directly above** each trigger (never inline on static `::` hotstrings) so `;;?` displays it accurately.
   * Prefix any trigger line with `; ` to disable it cleanly and hide it from `;;?` without deleting it.

---

## 4. One-Time Setup & Troubleshooting

Drop [`text-expand.ahk`](../scripts/text-expand.ahk) and [`text-expand.example.ahk`](../scripts/text-expand.example.ahk) into `%USERPROFILE%\Documents\GitHub\_bin\` and double-click `text-expand.ahk`—or use the one-command bootstrapper below.

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads both .ahk files)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$base = 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts'
New-Item -ItemType Directory -Path $bin -Force | Out-Null

foreach ($file in @('text-expand.ahk', 'text-expand.example.ahk')) {
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile (Join-Path $bin $file)
}
```

Add `"text-expand.ahk"` to the `scripts` allowlist in `start-hotkeys.ahk` (see [`windows-path-toolkit.md`](./windows-path-toolkit.md#2-auto-start-the-ahk-v2-hotkeys-cleanly)):

```autohotkey
scripts := ["flash-key.ahk", "rnd-key.ahk", "terminal-and-newfile.ahk", "excel-autofit.ahk", "text-expand.ahk"]
```

Double-click `start-hotkeys.ahk` (or `text-expand.ahk` directly) to launch immediately. To uninstall, remove `"text-expand.ahk"` from `start-hotkeys.ahk`, click **Tray → Exit**, and delete `text-expand.ahk`, `text-expand.example.ahk`, and `text-expand.private.ahk` (if created).

</details>

<details>
<summary>Troubleshooting: Elevated Admin Windows & Secret-Guard Protection</summary>

* **Elevated (Admin) windows:** Standard AutoHotkey processes cannot intercept keystrokes inside elevated terminals or installers (Windows UIPI). If you need expansions inside Admin apps, launch via `AutoHotkey64_UIA.exe` (installed alongside `AutoHotkey64.exe` under AutoHotkey v2) for optional UI Access.
* **Preventing accidental PII commits:** Add `*.private.ahk` to your `.gitignore` (and global gitignore if desired). If you use [`ctx.ps1` / `xdf.ps1`](./ai-workflow.md), their shared `$script:SecretFileRegex` already blocks `*.private.ahk` while exempting `*.example.ahk` templates.
* **Replacing Espanso:** If migrating from the archived [`archive/espanso/`](../archive/espanso/README.md) YAML packs, note that this script intentionally skips bare-word autocorrect triggers to prevent misfires inside code editors and terminals.

</details>
