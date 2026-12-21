[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-setup-snapshot.md)

# Windows Setup Snapshot & Rebuild

An 80/20 workflow for auditing a working Windows PC without changing a single setting, turning the snapshot into a lean personal rebuild kit (`packages.json` + `FRESH_INSTALL.md`), and keeping it accurate over time without maintaining brittle all-in-one setup scripts.

Direct script: [`scripts/windows-setup-audit.ps1`](../scripts/windows-setup-audit.ps1) *(standalone; not synced to `_bin\`)* · Prerequisites: Windows 10/11, Windows PowerShell 5.1+ (built-in), and [winget](https://learn.microsoft.com/en-us/windows/package-manager/winget/).

---

## Why 80/20 Beats Disk Images & 1-Click Scripts

* **Automate apps with `packages.json`:** A versionless WinGet manifest restores your core software in one pass and always pulls current releases instead of breaking on dead installers or stale hashes.
* **Keep a 1-page checklist for hooks & logins:** Store Startup/SendTo entries, scheduled tasks, dotfiles, registry tweaks, and manual account sign-ins in a readable `FRESH_INSTALL.md` instead of burying fragile side effects inside a monolithic script.
* **Keep fresh-install decluttering:** Unlike full disk images, a clean Windows install + selective rebuild drops accumulated registry cruft, old drivers, and forgotten one-off utilities.

---

## Step 1 — Run the Read-Only Audit

Inspect or save [`windows-setup-audit.ps1`](../scripts/windows-setup-audit.ps1) using the link at the top of this page, or download and run it from PowerShell into `%TEMP%` (no `irm | iex`):

```powershell
curl.exe -fsSL ('https' + '://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/windows-setup-audit.ps1') -o "$env:TEMP\windows-setup-audit.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\windows-setup-audit.ps1"
```

The script only reads system state and writes a UTF-8 (no BOM) text report, then opens File Explorer selecting the file. Missing optional tools (`winget`, `git`, `npm`, `python`, `code`, scheduled-task/firewall cmdlets) are logged cleanly as `(unavailable)`.

### Optional Parameters

| Flag | Default | Purpose |
| :--- | :--- | :--- |
| `-OutPath <path>` | `%TEMP%\pc-audit.txt` | Write the snapshot to a custom file path (creates missing parent folders). |
| `-ExtraDirs <paths>` | `'C:\Tools','C:\PortableApps'` | Comma-separated portable/tool folders to list (top-level entries only). |
| `-NoReveal` | Off | Skip opening File Explorer after writing the report. |
| `-Help`, `-h` | Off | Display the rounded-box command reference and exit. |

Example with custom output and extra folders:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\windows-setup-audit.ps1" -OutPath ".\pc-audit.txt" -ExtraDirs "C:\Tools","D:\Portable" -NoReveal
```

> [!WARNING]
> Although the audit masks secret-like env/git key names (`KEY`, `TOKEN`, `SECRET`, `PASS`, `PWD`, `AUTH`, `CRED`, `COOKIE`, `PAT`, `PRIVATE`, `CERT`), URL credentials, and common token prefixes (`ghp_`, `github_pat_`, `sk-`, `AIza`), **skim `pc-audit.txt` before pasting or uploading it to any cloud AI**.

---

## Step 2 — Generate Your Personal Kit

### Option A: AI Helper Prompt (Recommended)

Attach or paste your reviewed `pc-audit.txt` into any local or web AI with this prompt:

```text
You are helping me turn the attached read-only Windows audit (pc-audit.txt) into a lean, repeatable rebuild kit: a WinGet manifest (packages.json) and a 1-page FRESH_INSTALL.md checklist.

Rules:
1. Strip noise before proposing anything: Visual C++ / .NET / WindowsAppRuntime / WebView2 redistributables, Targeting Packs, hardware drivers, OEM/bloatware apps, and duplicate entries.
2. Ask me first about borderline apps (one-off tools, Store apps, games, legacy utilities, or anything unclear) before locking the final lists. Show a concise Keep / Drop / Ask table.
3. After I confirm, generate TWO artifacts:
   a) packages.json: Valid WinGet v2.0 export format using the official winget-packages.schema.2.0.json schema, Source "winget" (separate note for any Store/msstore or manual/portable apps), and NO "Version" fields (versionless so future installs pull latest releases). Keep PackageIdentifier casing exact from the audit output.
   b) FRESH_INSTALL.md: A crisp, public-safe (no secrets or tokens) rebuild checklist covering OS tweaks, Developer Mode, Explorer hidden/extension settings, fonts, User PATH/env var names only, Startup/SendTo entries, scheduled tasks, firewall rules, portable dirs, dotfiles, PowerToys mappings, global npm/pip CLIs, VS Code extensions, and manual account logins.
4. Any PowerShell snippet inside FRESH_INSTALL.md MUST be stock Windows PowerShell 5.1 compatible:
   - No PowerShell 7-only syntax (no ??, &&, ||, or -Encoding utf8NoBOM).
   - Write text files as UTF-8 without BOM.
   - Always check Test-Path -LiteralPath before calling New-Item -Force on any registry key so existing values are never wiped.
   - To show hidden files in Explorer, set Explorer\Advanced Hidden = 1 (never ShowHidden).
```

### Option B: Manual (No AI Needed)

Export a versionless WinGet manifest directly (omit `--include-versions`) and prune it in VS Code:

```powershell
winget export -o .\packages.json
```

Remove runtime noise, drivers, and apps you would not reinstall on a fresh PC, then keep a short Markdown note next to `packages.json` for your manual tweaks, dotfiles, and portable folders.

---

## Step 3 — Reinstall Day & Maintenance

### Restore Apps in One Pass

On a fresh Windows PC (after Windows Update finishes and `winget` is ready), run:

```powershell
winget import -i .\packages.json --accept-package-agreements --accept-source-agreements --ignore-unavailable
```

Then walk through your `FRESH_INSTALL.md` checklist for tweaks, dotfiles, portable folders, and logins.

### The 3-Event Maintenance Rule

Skip scheduled snapshots and weekly chores. Update `packages.json` or `FRESH_INSTALL.md` **only** when one of three things happens:

1. **Keeper app added or dropped:** Update `packages.json` (or your manual/Store list).
2. **Persistent OS hook changed:** Startup shortcut, `SendTo` entry, scheduled task, `PATH` item, firewall rule, or registry tweak.
3. **New config/dotfile worth keeping:** Terminal profile, editor settings, Git config, PowerToys mappings, or similar.

### Pre-Wipe Drift Diffing

Right before a reinstall or major upgrade, take a fresh silent snapshot and diff it against your last saved audit to catch anything installed since your last kit update:

<!-- copy: lines -->
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\windows-setup-audit.ps1" -OutPath ".\pc-audit-now.txt" -NoReveal
git diff --no-index .\pc-audit-prev.txt .\pc-audit-now.txt
```

---

<details>
<summary>Gotchas & Edge Cases</summary>

* **Versionless `packages.json` vs stale hashes:** Running `winget export --include-versions` pins exact versions that often disappear from the WinGet community repo within weeks, causing installer/hash failures on rebuild day. Keep `packages.json` versionless unless you specifically need to pin a legacy release.
* **PowerShell registry `New-Item -Force` wipe trap:** Calling `New-Item -Path 'HKCU:\...' -Force` on a registry key that **already exists** clears its existing properties/subvalues in PowerShell. Always guard registry key creation with `if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }` before calling `Set-ItemProperty`.
* **`Hidden = 1`, never `ShowHidden`:** Under `HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`, showing hidden files uses DWORD `Hidden = 1` (hide = `2`). `ShowHidden` is a common hallucinated name that does nothing.
* **`winget -e --id` case sensitivity:** Exact package matching (`-e --id`) and `PackageIdentifier` entries in `packages.json` are case-sensitive in several WinGet versions and feeds—always copy the exact casing printed by `winget list` or `winget search`.

</details>
