[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-cli-oneliners.md)

# Native Windows CLI One-Liners

Lean, built-in or zero-bloat terminal tricks for Windows 10/11—no GUI bloat or third-party download managers needed.

---

## 1. Direct Terminal Downloader (`curl.exe`)

Windows ships native [curl](https://curl.se/) (`curl.exe`) out of the box (unlike PowerShell's `curl` alias for `Invoke-WebRequest`). Use this one-liner for reliable, resumable, retry-safe downloads:

<!-- inputs: URL="Direct file URL" -->
```powershell
curl.exe -fLJO --progress-bar -C - --retry 5 --retry-all-errors --retry-delay 2 "<URL>"
```

* **`-fLJO`**: Fail cleanly on HTTP errors (`-f`), follow redirects (`-L`), use the server-provided filename (`-J` + `-O`).
* **`-C -`**: Automatically resume partial downloads when supported.

### Optional 12-Line `dl` Function (`$PROFILE`)

Supports `-Resume` and an optional custom `-OutFile` name:

```powershell
function dl {
    param(
        [Parameter(Mandatory, Position = 0)][string]$Url,
        [string]$OutFile,
        [switch]$Resume
    )
    $flags = @('-f', '--progress-bar', '--retry', '5', '--retry-all-errors', '--retry-delay', '2')
    if ($Resume) { $flags += @('-C', '-') }
    if ($OutFile) { $flags += @('-L', '-o', $OutFile) } else { $flags += '-LJO' }
    & curl.exe @flags $Url
}
```

<details>
<summary>How to add dl to your PowerShell $PROFILE</summary>

1. Create/open your profile: `if (!(Test-Path $PROFILE)) { New-Item -ItemType File -Force -Path $PROFILE | Out-Null }; notepad $PROFILE`
2. Paste the `dl` function above, save, and restart your terminal.
3. If PowerShell blocks local scripts on startup, run once: `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`

For the repo's full Windows Terminal / PowerShell profile setup, see [`configs/terminal/README.md`](../configs/terminal/README.md).

</details>

---

## 2. Split & Rejoin Large Files (`7z`)

Requires [7-Zip](https://www.7-zip.org/) (`winget install --id 7zip.7zip -e` via [winget](https://learn.microsoft.com/en-us/windows/package-manager/winget/)) on `PATH` (**close and reopen your terminal** after installing; if `7z` still isn't on `PATH` yet, replace `7z` with `& "C:\Program Files\7-Zip\7z.exe"`).

* **Zero-CPU store split** (100 MB chunks, instant — ideal for already-compressed `.iso`/`.mp4`/`.zip`):
  <!-- inputs: CHUNK="Chunk size|100m", ARCHIVE="Archive name|archive.7z", TARGET="File or folder|bigfile.iso" -->
  ```powershell
  7z a -v<CHUNK> -mx=0 "<ARCHIVE>" "<TARGET>"
  ```
* **Compressed split:** Drop `-mx=0`:
  ```powershell
  7z a -v100m archive.7z "large-folder\"
  ```
* **Rejoin / extract** (keep all `.001`, `.002`, ... parts in the same folder and target `.001`):
  ```powershell
  7z x archive.7z.001
  ```

---

## 3. Check Original Windows Install Date

* **Fast PowerShell one-liner** (queries WMI/CIM directly):
  ```powershell
  (Get-CimInstance Win32_OperatingSystem).InstallDate
  ```
* **Classic CMD / PowerShell fallback:**
  ```powershell
  systeminfo | findstr /B /C:"Original Install Date"
  ```

---

## 4. Count Lines of Code (LOC)

* **Single file (native PowerShell)** — matches GitHub's `lines (loc)` count (total vs non-blank lines):
  <!-- inputs: FILE="File path|.\file.ext" -->
  ```powershell
  $l = [IO.File]::ReadAllLines((Resolve-Path -LiteralPath "<FILE>")); "$($l.Count) lines ($(@($l | Where-Object { $_.Trim() }).Count) loc)"
  ```
* **Full repo / folder ([`scc`](https://github.com/boyter/scc), fast code counter)** — install via `winget install -e --id BenBoyter.scc` (**close and reopen your terminal** afterward):
  <!-- copy: lines -->
  ```powershell
  # Repo summary (skip COCOMO estimate)
  scc . --no-cocomo

  # Per-file breakdown
  scc . --by-file --no-cocomo

  # Single file
  scc file.ext
  ```

---

## 5. Compare Two Folders (1-to-1, Zero-Install)

Read-only folder diffs using already-installed `git` ([Git for Windows](https://git-scm.com/downloads/win)) or Windows-native `robocopy /L`—no dedicated diff tools required.

| Method | Compares | Best For | Empty Dirs |
| --- | --- | --- | --- |
| `git diff --no-index` | True byte-for-byte contents | Code, docs, medium folders | Skipped |
| `robocopy /L` | Size + modified timestamp (not hashed) | Multi-GB media/backup trees | Caught without `/NDL` |

### Byte-for-Byte (`git diff --no-index`)

<!-- inputs: DIR_A="Folder A|C:\FolderA", DIR_B="Folder B|D:\FolderB" -->
```powershell
git --no-pager diff --no-index --name-status --no-renames --no-ext-diff --no-textconv -- "<DIR_A>" "<DIR_B>"
```

* **Labels:** `M` = modified content (catches 1-byte edits even with identical size and timestamp) · `A` = only in Folder B (recurses into B-only subfolders) · `D` = only in Folder A.
* **Exit codes:** `0` = identical (or only empty-folder diffs) · `1` = differences found.
* **Flags:** `--no-renames` disables move guessing · `--no-ext-diff --no-textconv` skips custom diff drivers for raw bytes · `--` stops paths starting with `-` from parsing as flags. Git prints Windows paths quoted with mixed slashes (e.g. `"C:\\...\\FolderA/mod.bin"`).

### Fast Metadata Check (`robocopy /L`, Read-Only)

<!-- inputs: DIR_A="Folder A|C:\FolderA", DIR_B="Folder B|D:\FolderB" -->
```powershell
robocopy "<DIR_A>" "<DIR_B>" /L /E /XJ /NJH /NJS /NDL /NS /NP /R:0 /W:0
```

* **Labels:** `New File` = only in Folder A · `*EXTRA File` = only in Folder B · `Newer` / `Older` = A's timestamp vs. B's · `Changed` = different size, same timestamp.
* **Exit codes (bitmask):** `0` = no file diffs or B-extras (an A-only empty dir also exits `0`) · `1` = A-side file diffs (`New File`, `Newer`, `Older`, `Changed`) · `2` = extras in B (fires even when `/NDL` hides an empty `*EXTRA Dir`) · `3` = `1` + `2` (both) · `8+` = copy/read error.
* **Flags:** `/L` = list only (zero writes) · `/E` = include subdirs & empty dirs · `/XJ` = skip junctions/reparse loops · `/NJH /NJS /NDL /NS /NP` = quiet headers, summary, dir list, sizes, and progress · `/R:0 /W:0` = no retries on locked files.

> [!WARNING]
> - **No trailing `\` inside quotes:** Write `"C:\FolderA"`, not `"C:\FolderA\"` (Tab-completion adds one, escaping the closing quote). For drive roots, double it: `"D:\\"`.
> - **Why `/E /L` over `/MIR /L`:** Both report identical extras, but accidentally omitting `/L` with `/MIR` purges Folder B—`/E` never deletes anything.

<details>
<summary>Robocopy modifiers & GUI / checksum alternatives</summary>

* **Empty folders:** Drop `/NDL` to print empty-folder mismatches (`New Dir` / `*EXTRA Dir`, plus every dir header). Robocopy does not list files inside an `*EXTRA Dir`—swap Folder A and B to inspect inside it.
* **FAT32 / exFAT USB drives:** Add `/FFT` for 2-second timestamp tolerance.
* **GUI diff or multi-GB checksums:** Use [Meld](https://meldmerge.org/) (see Section 6 below), [WinMerge](https://winmerge.org/) (Full Contents mode), or [rclone](https://rclone.org/) (`rclone check --checksum`).

</details>

---

## 6. Visual Git Diffs (`Meld` + `git dt`)

Install [Meld](https://meldmerge.org/) and wire `Meld.exe` directly into `git config` instead of adding Meld's folder to Windows `PATH`—this avoids clashes between Meld's bundled GTK/Python DLLs and other CLI tools.

Run in Windows PowerShell 5.1 (no terminal restart needed since `Meld.exe` is resolved by path):

```powershell
winget install -e --id Meld.Meld

$meldExe = @(
    "$env:LOCALAPPDATA\Programs\Meld\Meld.exe",
    "$env:ProgramFiles\Meld\Meld.exe",
    "${env:ProgramFiles(x86)}\Meld\Meld.exe"
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($meldExe) {
    git config --global diff.tool meld
    git config --global difftool.meld.path ($meldExe -replace '\\', '/')
    git config --global difftool.prompt false
    git config --global alias.dt 'difftool -d --no-symlinks'
} else {
    Write-Warning 'Meld.exe not found; skipping git difftool setup.'
}
```

### Daily Commands

<!-- copy: lines -->
```powershell
# Uncommitted working edits (right pane saves back on Ctrl+S)
git dt

# Staged changes before committing
git dt --staged

# Most recent commit
git dt HEAD~1 HEAD

# Any past commit (grab hash from: git log --oneline -n 10)
git dt abc1234~1 abc1234
```

* **Why `--no-symlinks` is baked into `alias.dt`:** Prevents Git for Windows directory-diff `Function not implemented` errors when running in non-Admin terminals.
* **Safe eyeballing:** Close Meld without saving to leave working files untouched; pressing `Ctrl+S` on the right pane writes back whenever the right side maps to your working tree (including `git dt` and `HEAD` diffs against clean files).

<details>
<summary>Recommended Meld Editor preferences (light mode)</summary>

Open Meld → **Preferences** → **Editor**:

* **Prefer dark theme:** OFF (white canvas)
* **Use syntax highlighting:** ON (`Classic (Meld)`)
* **Show line numbers:** ON
* **Highlight current line:** ON
* **Enable text wrapping:** ON + **Do not split words over two lines:** ON
* **Tab width:** `4` + **Insert spaces instead of tabs:** ON

Leave the other 4 preference tabs at their defaults.

</details>
