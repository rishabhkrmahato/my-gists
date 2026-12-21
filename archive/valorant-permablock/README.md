[← Back to `my-gists` Index](../../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=archive/valorant-permablock/README.md)

# Valorant & Riot Client Perma-Block (PowerShell 5.1)

> [!WARNING]
> **`[Archived / Unmaintained]`** — Provided for reference only and untested on recent Riot Vanguard / Riot Client builds. Use at your own risk; do not run on systems where you still need Riot Games titles or Vanguard online.

Hardened PowerShell 5.1 replacement for the legacy `.bat` blocker toolkit.

---

## Files

* [`valorant-permablock.ps1`](./valorant-permablock.ps1) — Requires Administrator. Adds Riot/Valorant domains to Windows `hosts` wrapped inside `# BEGIN RIOTBLOCK` / `# END RIOTBLOCK` markers (keeping `hosts` writable), creates scoped Windows Firewall outbound/inbound block rules (`Block_VALORANT_*`, `Block_RiotClientServices*`, `Block_RiotVanguard_*`), and registers a scheduled task running a generated `cleanup-downloads.ps1` with the invoking user's real `Downloads` path baked in.
* [`reverse-valorant-permablock.ps1`](./reverse-valorant-permablock.ps1) — Requires Administrator. Clears any read-only attribute on `hosts`, strips only the `# BEGIN RIOTBLOCK`..`# END RIOTBLOCK` block and known Riot domains (preserving all other `hosts` entries), removes only the exact Riot/Valorant/Vanguard firewall rules, and cleans up the scheduled task.

---

## Download & Prerequisites

<details>
<summary>Download both PowerShell scripts (PowerShell 5.1+)</summary>

```powershell
$base = 'https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/archive/valorant-permablock'
Invoke-WebRequest -UseBasicParsing -Uri "$base/valorant-permablock.ps1" -OutFile 'valorant-permablock.ps1'
Invoke-WebRequest -UseBasicParsing -Uri "$base/reverse-valorant-permablock.ps1" -OutFile 'reverse-valorant-permablock.ps1'
```

</details>

<details>
<summary>How to open PowerShell as Administrator</summary>

Press `Win + X` → **Terminal (Admin)** (or press `Win`, type `PowerShell`, right-click **Windows PowerShell**, and click **Run as administrator**).

</details>

---

## Usage (Admin PowerShell)

Run from the folder containing the downloaded `.ps1` files:

### Apply block
```powershell
powershell -ExecutionPolicy Bypass -File .\valorant-permablock.ps1
```

### Reverse block *(preserves unrelated `hosts` entries and firewall rules)*
```powershell
powershell -ExecutionPolicy Bypass -File .\reverse-valorant-permablock.ps1
```
