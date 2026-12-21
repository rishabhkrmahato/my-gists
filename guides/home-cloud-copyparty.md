[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/home-cloud-copyparty.md)

# Home Cloud with Copyparty (`party`) — LAN & Tailscale

Turn a Windows laptop/PC into a zero-subscription, two-tier home file cloud using [Copyparty](https://github.com/9001/copyparty) (single-binary, zero-dependency file server)—accessible over Wi-Fi LAN (0 MB ISP quota) and outside-home 5G via [Tailscale](https://tailscale.com/), paired with the hardened PowerShell 5.1+ [`party`](../scripts/party.ps1) launcher so you never accidentally expose a wide-open server.

Direct script: [`scripts/party.ps1`](../scripts/party.ps1) · Prerequisites: Windows 10/11 (built-in `curl.exe`), optional [Notepad++](https://notepad-plus-plus.org/) (`-Edit` falls back to `notepad.exe`), optional [Tailscale](https://tailscale.com/) (only for outside-home 5G).

> [!CAUTION]
> **Never double-click `copyparty.exe` or run it without `-c party.conf`.** Bare `copyparty.exe` starts an **anonymous, wide-open** file server sharing the current directory. Always launch through `party` (which refuses to start if `party.conf` is missing).

---

## Step 1 — Isolated Install (`C:\Tools\copyparty`)

Keep the binary, config, and SQLite/thumbnail cache isolated in one folder—never inside `Desktop`, `Downloads`, or a synced cloud drive.

```powershell
New-Item -ItemType Directory -Path 'C:\Tools\copyparty\cache' -Force | Out-Null
$url = 'https' + '://github.com/9001/copyparty/releases/latest/download/copyparty.exe'
curl.exe -fL '-#' -o 'C:\Tools\copyparty\copyparty.exe' $url
```

* **Windows SmartScreen:** On the very first launch, SmartScreen may warn about an unrecognized community binary. Click **More info → Run anyway** after verifying it came from the official `9001/copyparty` GitHub release.
* **Custom location:** To keep Copyparty somewhere else, set the `PARTY_DIR` user environment variable (defaults to `C:\Tools\copyparty`).

---

## Step 2 — Locked Two-Tier `party.conf` & `_bin\` Launcher

Create `C:\Tools\copyparty\party.conf` (UTF-8 no-BOM) with placeholder passwords first—you will replace them cleanly via `party -Pass` without leaving them in shell history.

<!-- inputs: YOU="Windows username" -->
```conf
[global]
  p: 3923
  qr
  hist: C:\Tools\copyparty\cache
  no-robots

[accounts]
  view: CHANGE_ME_VIEW
  admin: CHANGE_ME_ADMIN

[/desktop]
  C:\Users\<YOU>\Desktop
  accs:
    r: view
    A: admin

[/documents]
  C:\Users\<YOU>\Documents
  accs:
    r: view
    A: admin

[/downloads]
  C:\Users\<YOU>\Downloads
  accs:
    r: view
    A: admin

[/pictures]
  C:\Users\<YOU>\Pictures
  accs:
    r: view
    A: admin

[/videos]
  C:\Users\<YOU>\Videos
  accs:
    r: view
    A: admin

[/music]
  C:\Users\<YOU>\Music
  accs:
    r: view
    A: admin

[/d-drive]
  D:\
  accs:
    A: admin
```

* **Two-tier isolation:** `view` gets strictly Read-Only (`r:`) access to the 6 user folders. `admin` gets full control (`A:`) plus the hidden admin-only `[/d-drive]` volume (not listed for `view`).
* **Optional `[/d-drive]` volume:** Remove or swap `D:\` to match your own drives (single-drive PCs can drop the whole `[/d-drive]` block).
* **Avoid `.conf.txt`:** Create `party.conf` in Notepad++, VS Code, or PowerShell—classic Windows Notepad can silently save it as `party.conf.txt`. (`party -Edit` opens an existing `party.conf` and errors out if the file does not exist yet.)
* **Clean cache:** `hist: C:\Tools\copyparty\cache` keeps all `.hist` databases and thumbnails out of your personal folders.
* **QR + privacy:** `qr` prints a scannable terminal QR on startup; `no-robots` injects `X-Robots-Tag` / `noindex` headers.

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads party.ps1, writes party.cmd, adds PATH)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$url = 'https' + '://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/party.ps1'
New-Item -ItemType Directory -Path $bin -Force | Out-Null
Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile (Join-Path $bin 'party.ps1')
$cmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0party.ps1`" %*`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'party.cmd'), $cmd, $utf8NoBom)

$entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
if ($entries -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $bin) -join ';'), 'User')
}
```

Close and reopen your terminal so Windows loads the updated `PATH`, then verify with `party -Help`.

</details>

Or manually place [`party.ps1`](../scripts/party.ps1) in `%USERPROFILE%\Documents\GitHub\_bin\` alongside this 2-line `party.cmd` shim (CRLF):

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0party.ps1" %*
```

Now rotate both placeholder passwords using a passphrase from any password manager (e.g., [Bitwarden](https://bitwarden.com/)—lowercase words separated by `-`, no spaces or `#`):

### First Run

<!-- copy: lines -->
```powershell
# 1. Rotate view: and admin: passwords safely (masked, 3 tries, UTF-8 no-BOM)
party -Pass

# 2. Run read-only health check (files, config, Wi-Fi, firewall, lid, URLs, PID)
party -Check

# 3. Launch server (prints LAN + Tailscale URLs, guards duplicates, Ctrl+C stops)
party
```

### Flags & Aliases

| Flag | Alias | Purpose |
| :--- | :--- | :--- |
| *(none)* | — | Launch server with `-c party.conf`, print LAN + Tailscale URLs, and guard against duplicates (`Ctrl+C` stops). |
| `-Check` | `-c` | Read-only health check: files, config, Wi-Fi profile, firewall, lid action, endpoints, and running PID. |
| `-Edit` | `-e` | Open existing `party.conf` in Notepad++ (falls back to `notepad.exe`). |
| `-Update` | `-u` | Safely update `copyparty.exe` (aborts if running; checks `> 1 MB` + PE `MZ` header). |
| `-Pass` | `-p` | Rotate `view:` and `admin:` passwords with masked input (3 tries each, UTF-8 no-BOM). |
| `-Help` | `-h` | Show the TrueColor command reference and active `PARTY_DIR` (also `--help`, `-help`, `/?`, `-?`, `/h`). |

> [!TIP]
> Only one management mode flag (`-Check`, `-Edit`, `-Update`, or `-Pass`) can be used per run. Passwords containing `#` or whitespace are rejected because `#` begins inline comments inside `party.conf`.

---

## Step 3 — Windows Firewall & Router Lock

1. **Verify your Wi-Fi profile is `Private`** (never expose Copyparty on `Public` networks):
   ```powershell
   Get-NetConnectionProfile | Format-Table Name, InterfaceIndex, NetworkCategory
   ```
   If your home Wi-Fi shows `Public`, flip it to `Private` (replace `<INDEX>` with its `InterfaceIndex`):
   ```powershell
   Set-NetConnectionProfile -InterfaceIndex <INDEX> -NetworkCategory Private
   ```

2. **Allow TCP `3923` on `Private` only** (run in an elevated PowerShell window, or tick **Private** only when Windows Defender Firewall prompts on first launch):
   ```powershell
   New-NetFirewallRule -DisplayName 'Copyparty LAN' -Direction Inbound -Protocol TCP -LocalPort 3923 -Profile Private -Action Allow
   ```

3. **Disable router SSID Isolation:** Log into your Wi-Fi router's admin UI (typically `192.168.1.1` or `192.168.0.1`) → **Local Network / WLAN → WLAN Advanced** (naming varies by firmware) and turn **SSID Isolation** (or **AP / Client Isolation**) **OFF**. When enabled, your phone and laptop cannot reach each other even on the same Wi-Fi.
   * If a Chromium browser (Chrome/Edge) blocks your local router's self-signed HTTPS admin page with no Proceed link, click the page background and type `thisisunsafe` to bypass it—use this strictly on your own local router IP.

4. *(Optional router hygiene)* **Upgrade Wi-Fi encryption to `WPA2-PSK-AES`:** Avoid legacy `TKIP` or `WPA/WPA2-TKIP` mixed modes—switch to pure **WPA2-PSK-AES** (or WPA2/WPA3-SAE if all devices support it) for better speed, stability, and security.

5. **Set free DHCP Binding in the router:** Bind your PC's Wi-Fi MAC address to a fixed LAN IP (e.g., `192.168.1.50`) under **DHCP Binding / Address Reservation**. Find your MAC address in PowerShell:
   ```powershell
   Get-NetAdapter | Select-Object Name, MacAddress
   ```
   * **Never** hardcode a static IP inside Windows Wi-Fi adapter settings—doing so causes IP conflicts and breaks internet access on other networks.

---

## Step 4 — Lid-Closed Server Mode (AC Only)

*(Laptops only—desktops skip.)* Let the laptop stay awake with the lid shut **only while plugged in**; on battery it still sleeps normally.

**Enable (Do Nothing on AC):**

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 0
powercfg /setactive SCHEME_CURRENT
```

**Optional Revert (Sleep on AC):**

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1
powercfg /setactive SCHEME_CURRENT
```

> [!WARNING]
> Keep intake/exhaust vents clear on a hard flat surface—never tuck a lid-closed running laptop into a bag or onto bedding.

---

## Step 5 — Android / Phone Daily Workflow

1. **Add to Home screen:** Open `http://192.168.1.50:3923/` in Android Chrome → **⋮ menu → Add to Home screen**.

2. **Fix password manager autofill (e.g., Bitwarden / Chrome) on plain `http://`:** Chrome suppresses password autofill on insecure HTTP origins by default.
   * Open `chrome://flags` → search **`Insecure origins treated as secure`**.
   * Enable it and paste both origins **comma-separated, with no trailing slashes** (substitute your real DHCP LAN IP and Tailscale IP):
     <!-- inputs: LAN_IP="PC LAN IP|192.168.1.50", TAILSCALE_IP="Tailscale IP|100.x.y.z" -->
     ```text
     http://<LAN_IP>:3923,http://<TAILSCALE_IP>:3923
     ```
   * Tap **Relaunch**.
   * In your password manager (e.g., Bitwarden or Chrome Password Manager), store **both** URIs inside the same login entry so autofill works automatically at home and on 5G.

3. **Admin UI cheat sheet:**
   * **`change account:`** (top bar) — Switch between `view` and `admin` sessions.
   * **`control-panel`** — Server stats, connected clients, and quick actions.
   * **`reload cfg`** — Applies edits to `party.conf` (including `party -Pass` password rotations) without killing the process.
   * **Ignore `switch to https`** — Unnecessary on a trusted home LAN or encrypted Tailscale WireGuard tunnel; clicking it only triggers self-signed certificate warnings.

4. **Stream large `.mkv` files in [VLC](https://www.videolan.org/vlc/):** Copy or share the file link from Copyparty → open in **VLC** (Desktop: **Media → Open Network Stream**; Android: **More → New stream** or Share sheet). When VLC prompts for credentials, leave **Username blank** and enter your **View password** (Copyparty resolves password-only HTTP Basic Auth directly).

---

## Step 6 — Outside-Home 5G via Tailscale ("Dumb-Minimal Mode")

1. **Install on both devices:**
   ```powershell
   winget install -e --id Tailscale.Tailscale
   ```
   On Android, install **Tailscale** from the Google Play Store.

2. **Keep it minimal:** Sign in with the same account on both devices and leave **Exit Nodes**, **Subnet Routers**, and **Tailscale DNS** untouched.

3. **Android Quick Settings tile:** Add the Tailscale tile to Quick Settings and toggle it **ON only when accessing files outside home**. Verify `party` prints your `Tailscale: http://100.x.y.z:3923/` URL whenever connected.

4. **[Tailscale Admin Console](https://login.tailscale.com/admin/machines) one-time tweaks:**
   * **Disable key expiry** on the host PC (`Machines → ⋯ → Disable key expiry`) so Tailscale does not force re-login every 180 days.
   * *(Optional)* **Rename** machines if dots or long auto-generated names truncate awkwardly in the mobile UI.

5. **ISP data quota note:**
   * **Home Wi-Fi (`192.168.1.50`):** **0 MB** ISP data used—traffic stays strictly inside your router LAN.
   * **Outside-home 5G (`100.x.y.z`):** Encrypted direct peer-to-peer traffic counted on **both ends** (phone mobile data + home broadband upload/download).

---

<details>
<summary>Traps & Troubleshooting (ERR_ADDRESS_UNREACHABLE, .local, WinError 5, autofill & stale tailnet)</summary>

* **`ERR_ADDRESS_UNREACHABLE` on phone (same Wi-Fi):** Your router almost certainly has **SSID / AP Isolation** turned ON, or Windows flipped the Wi-Fi network profile back to `Public`. Disable isolation in the router, toggle phone Wi-Fi off/on, and re-check `Get-NetConnectionProfile`.
* **`ERR_NAME_NOT_RESOLVED` on `.local` hostnames:** Android and Private DNS (DNS-over-TLS) bypass local mDNS `.local` resolution. Skip `.local` names and bookmark your router-bound LAN IP (`http://192.168.1.50:3923/`) and Tailscale IP (`http://100.x.y.z:3923/`).
* **`WinError 5` (Access Denied) on dual-boot `D:\Users\<OTHER_USER>`:** Windows NTFS ACLs block browsing another OS install's user profile. Open that folder **once** in Windows Explorer, accept the UAC shield prompt so Windows grants your current account access, and refresh Copyparty.
* **Password manager (e.g., Bitwarden / Chrome) stays silent on `http://`:** Confirm both exact `http://IP:3923` origins (no trailing `/`, comma-separated, no spaces) are added in `chrome://flags` → `Insecure origins treated as secure` and Chrome was relaunched, and that both URIs exist in the saved login item.
* **Stale old Tailscale tailnet or ghost devices:** In the Tailscale Admin Console go to **Settings → General → Delete tailnet** to wipe legacy state cleanly, then run `tailscale logout` on Windows and sign in fresh on both devices.

</details>
