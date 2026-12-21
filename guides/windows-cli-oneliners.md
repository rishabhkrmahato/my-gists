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
