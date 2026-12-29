[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/github-auto-backup.md)

# GitHub Folder Auto-Backup (`ghbak`)

A Windows PowerShell 5.1+ backup wrapper around [7-Zip](https://www.7-zip.org/) that snapshots a folder (excluding a top-level `_diffs` folder by default; pass `-IncludeDiffs` for a full 1-to-1 snapshot) into a single Ultra LZMA2 archive (default: `Documents\BAK_Github.7z`) with CRC verification, atomic replacement, single-instance locking, and a zero-Admin headless `GHBak_Daily` Smart Daily scheduler.

Direct script: [`scripts/ghbak.ps1`](../scripts/ghbak.ps1) · Prerequisites: Windows PowerShell 5.1+ (built-in) and [7-Zip](https://www.7-zip.org/) (free open-source archiver: `winget install 7zip.7zip`).

> [!NOTE]
> **Why not right-click → 7-Zip?** Using Explorer's "Add to archive" or running `7z a` against an existing `.7z` silently **updates/merges** instead of replacing it—leaving deleted "zombie" files inside forever and bloating solid LZMA2 archives. `ghbak` always writes a brand-new `<name>.tmp.7z`, runs `7z t` to verify CRC integrity, and swaps it atomically over the old archive only after it passes.

---

## 1. One-Time `_bin\` Setup

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads ghbak.ps1, writes ghbak.cmd, adds PATH)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$url = 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/ghbak.ps1'
New-Item -ItemType Directory -Path $bin -Force | Out-Null
Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile (Join-Path $bin 'ghbak.ps1')
$cmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0ghbak.ps1`" %*`r`nEXIT /B %ERRORLEVEL%`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'ghbak.cmd'), $cmd, $utf8NoBom)

$entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
if ($entries -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $bin) -join ';'), 'User')
}
```

Close and reopen your terminal so Windows loads the updated `PATH`.

</details>

Or manually place [`ghbak.ps1`](../scripts/ghbak.ps1) in `%USERPROFILE%\Documents\GitHub\_bin\` alongside this 3-line `ghbak.cmd` shim (CRLF):

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0ghbak.ps1" %*
EXIT /B %ERRORLEVEL%
```

1. **First manual snapshot:** Run `ghbak` to build the initial `BAK_Github.7z`, verify CRC integrity, and seed `state.json` (for the default target).
2. **Enable Smart Daily:** Run `ghbak -Install` to register the zero-Admin per-user `GHBak_Daily` scheduled task.

---

## 2. CLI Reference

| Flag | Alias | Purpose |
| :--- | :--- | :--- |
| `ghbak` | — | Run a manual Ultra LZMA2 snapshot (excludes top-level `_diffs` by default) with CRC verification and atomic swap (updates `state.json` when targeting defaults). |
| `-Status` | `-s` | Show archive health, temp file warning if present, last `state.json` result, and `GHBak_Daily` task schedule. |
| `-Test` | `-t` | Verify integrity of the existing archive via `7z.exe t`. |
| `-Reveal` | `-r` | Select the archive in File Explorer (standalone or combined with `-Status` / `-Test`; never triggers a rebuild). |
| `-Install` | — | Register the zero-Admin per-user headless `GHBak_Daily` scheduled task (daily at `00:05`, repeating every `-IntervalMin`). |
| `-Uninstall` | — | Remove the `GHBak_Daily` scheduled task if installed. |
| `-Auto` | — | Execute the Smart Daily gate sequence and log activity to `%LOCALAPPDATA%\ghbak\last.log`. |
| `-Force` | — | Allow atomic swap when `7z.exe` returns exit code `1` (non-fatal warning / locked file). |
| `-NoVerify` | — | Skip the `7z.exe t` CRC verification pass before atomic swap. |
| `-IncludeDiffs` | — | Include top-level `_diffs` inside `SourceDir` (excluded by default). |
| `-Threads <N>` | — | Override LZMA2 thread count (`0` default → `2` in `-Auto`, `4` in manual). |
| `-SettleMin <N>` | — | Minimum system uptime in minutes before `-Auto` runs (default: `15`; must be `>= 0`). |
| `-IntervalMin <N>` | — | Task repetition interval in minutes used by `-Install` (default: `30`; range: `1`–`1438`). |
| `-SourceDir <path>` | — | Folder to snapshot (default: `CTX_ROOT_DIR` or `%USERPROFILE%\Documents\GitHub`). |
| `-OutDir <path>` | — | Destination directory for the archive (default: `GHBAK_OUT_DIR` or `%USERPROFILE%\Documents`). |
| `-ArchiveName <fn>` | — | Plain archive filename placed inside `-OutDir` (default: `BAK_Github.7z`; no slashes or leading `-`). |
| `-Help` | `-h` | Display the TrueColor rounded-box cheat sheet (also accepts `--help`, `-help`, `/?`, `-?`, `/h`). |

> [!TIP]
> A single-instance mutex (`Local\GHBak_SingleInstance`) prevents overlapping manual or scheduled runs. Run `Start-ScheduledTask -TaskName 'GHBak_Daily'` after `ghbak -Install` to trigger an immediate background check.

---

## 3. How Smart Daily (`-Auto`) Works

`ghbak -Install` registers **`GHBak_Daily`** as a per-user `Interactive` task with `RunLevel Limited` (no Administrator prompt), invoked through `conhost.exe --headless` at Task Scheduler `Priority 7` (`BelowNormal`), starting daily at `00:05` with a 30-minute heartbeat (`-StartWhenAvailable`, `-MultipleInstances IgnoreNew`, allowed on battery). Both the task and `7z.exe` run at `BelowNormal` priority so background checks stay quiet.

1. **Already backed up today:** If `state.json` `lastBackupDate` matches today (`yyyy-MM-dd`) and the destination archive exists, exits `0` immediately **without** wiping `last.log`.
2. **Uptime settle (`15m` default):** Queries `Win32_OperatingSystem.LastBootUpTime`; defers if system uptime is under `-SettleMin` minutes.
3. **`GoogleDriveFS` running check:** Defers when Google Drive for Desktop is running to avoid swap-time sync locks.
4. **Active `.git\index.lock` check:** Scans `SourceDir` (skipping child reparse points) and defers if any repo has an active `index.lock`.
5. **Battery `<25%` discharging check:** Queries `Win32_Battery`; defers when discharging (`BatteryStatus -eq 1`) below `25%` charge.
6. **Preflight & SHA-256 tree fingerprint skip:** Validates `SourceDir`, blocks `OutDir` equal to or inside `SourceDir`, checks free disk space (`max(256 MB, 1.25× existing archive)`), then computes an ordinal-sorted SHA-256 hash of relative paths, file lengths, and UTC write ticks (skipping child reparse points and, unless `-IncludeDiffs` is passed, only a top-level `_diffs` folder inside `SourceDir`—never nested `_diffs` inside repos). If unchanged and the archive exists, records `skipped` for today and exits `0`.
7. **Fresh Ultra LZMA2 + `7z t` + atomic swap:** Builds `<name>.tmp.7z` (`7z a -t7z -m0=lzma2 -mx=9 -ms=on -mmt=2 -ssw -bd` with `-x!<leaf>\_diffs` unless `-IncludeDiffs` is passed, so only top-level `_diffs` inside `SourceDir` is excluded), verifies CRC with `7z t`, then replaces the destination atomically via `File.Replace` (cleaning up `.prev` best-effort) or `File.Move` on first run.

State and run logs live in `%LOCALAPPDATA%\ghbak\`:
* `state.json` — Last backup date, UTC run timestamp, status (`ok` / `skipped` / `deferred` / `error`), reason, SHA-256 fingerprint, raw/archive byte counts, and duration.
* `last.log` — Timestamped trace of the most recent `-Auto` pass that ran past step 1 (including `7z a` / `7z t` output).

---

## 4. Environment Overrides & Traps

* **`CTX_ROOT_DIR`** — Overrides the default `SourceDir` (`%USERPROFILE%\Documents\GitHub`). Shared with `ctx` / `xdf` / `prv` from the [Dual-Agent AI Workflow](./ai-workflow.md) guide.
* **`GHBAK_OUT_DIR`** — Overrides the default `OutDir` (`%USERPROFILE%\Documents`).
* For manual `7z` split/rejoin archive recipes (e.g., splitting a large `BAK_Github.7z` for upload limits), see [Native Windows CLI One-Liners](./windows-cli-oneliners.md).

<details>
<summary>Edge-Case Traps & Design Decisions</summary>

* **Solid LZMA2 thread caps (`2` auto / `4` manual):** `-mx=9 -ms=on` Ultra compression allocates substantially more RAM per thread pair. Leaving `-Threads 0` (auto-cap: `2` for `-Auto`, `4` for manual) avoids unexpected memory spikes; override explicitly with `-Threads <N>` only if you have headroom.
* **`-ssw` open-file snapshotting:** `ghbak` passes `-ssw` so 7-Zip attempts to read files currently open for writing by editors or IDEs. If any file is exclusively locked, `7z.exe` returns exit code `1` and `ghbak` aborts the swap to protect the previous archive—close the lock holder or pass `-Force` if you intentionally accept partial/warning reads.
* **Locked destination preserves `.tmp.7z`:** If an indexer, sync client, or antivirus locks the existing `.7z` during `File.Replace`, the old archive stays intact and the CRC-verified `<name>.tmp.7z` is **preserved** on disk so you can pause the lock holder and rename/move it into place without re-compressing.
* **Top-level `_diffs` excluded by default:** Both the SHA-256 tree fingerprint and `7z` (`-x!<leaf>\_diffs`) skip only a top-level `_diffs` folder inside `SourceDir` (never nested `_diffs` inside repos); pass `-IncludeDiffs` for a full 1-to-1 snapshot of everything inside `SourceDir` (including `.git`, `node_modules`, and build artifacts). Preflight refuses any `OutDir` equal to or nested inside `SourceDir` so the archive can never capture itself.

</details>
