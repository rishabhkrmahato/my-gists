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
| `-Check` | `-c` | Read-only health check: files, config, Wi-Fi profile, firewall, lid action, endpoints, running PID, and optional OpenSSH/Task status. |
| `-Bg` | `-b` | Start silently in the background via the `Copyparty_Server` Scheduled Task (polls port `:3923` up to ~6s, prints URLs; see Step 7 below). |
| `-Stop` | `-s` | End the `Copyparty_Server` task (if registered) and terminate any remaining `copyparty.exe` worker processes. |
| `-Edit` | `-e` | Open existing `party.conf` in Notepad++ (falls back to `notepad.exe`). |
| `-Update` | `-u` | Safely update `copyparty.exe` (aborts if running; checks `> 1 MB` + PE `MZ` header). |
| `-Pass` | `-p` | Rotate `view:` and `admin:` passwords with masked input (3 tries each, UTF-8 no-BOM). |
| `-Help` | `-h` | Show the TrueColor command reference and active `PARTY_DIR` (also `--help`, `-help`, `/?`, `-?`, `/h`). |

> [!TIP]
> Only one management mode flag (`-Check`, `-Bg`, `-Stop`, `-Edit`, `-Update`, or `-Pass`) can be used per run. Passwords containing `#` or whitespace are rejected because `#` begins inline comments inside `party.conf`.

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

> [!TIP]
> Also set plugged-in idle sleep (**Settings → System → Power & battery → Plugged in → Put my device to sleep**) to **Never** (or several hours). Lid-close `Do Nothing` only stops the lid event—Windows' normal idle timer can still sleep the laptop and drop Wi-Fi later.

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
   * **4K/HDR playback lag fix (Android VLC):** Bump **Settings → Advanced → Network caching value** to **`4000`** ms (4 seconds) to absorb Wi-Fi jitter. If video still stutters or looks washed out, toggle **Hardware Acceleration** between **Full** and **Decoding**—or install **`mpv-android`** from F-Droid for stubborn 10-bit HDR `.mkv` files.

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
   * **Outside-home 5G (`100.x.y.z`):** Encrypted peer-to-peer traffic counted on **both ends** (phone mobile data + home broadband upload/download). If 5G streaming feels noticeably slower than your home upload speed, mobile carrier CGNAT may be forcing traffic through a Tailscale **DERP relay**—run `tailscale status` on Windows to check whether the connection shows `direct` or `relay`.

---

## Step 7 — Optional: 1-Tap Remote Switch (Windows OpenSSH + Task Scheduler + Termux:Widget)

Turn your Copyparty server **ON** or **OFF** from your Android home screen in one tap—at home on Wi-Fi or away on 5G—without leaving Copyparty running 24/7 or installing heavy remote-desktop apps.

**How it works:**
* **SSH = encrypted command line:** Your phone sends a tiny locked start/stop command straight to your PC—no screen sharing, no browser admin panel exposed.
* **Ed25519 key = unguessable key pair:** Your phone holds a private key and your PC holds its matching public lock. Once tested, **password logins are turned OFF**, so nobody can brute-force your Windows password.
* **Manual Scheduled Task = silent wall switch:** A task named `Copyparty_Server` launches Copyparty invisibly in the background with **no auto-start trigger**, so it stays alive even after SSH disconnects (and works locally with `party -Bg` / `party -Stop`).

> [!NOTE]
> Skip Step 7 if you only ever launch `party` manually at your keyboard. Everything in Steps 1–6 keeps working without OpenSSH.

### 7.1 Install & Lock Windows OpenSSH Server (Windows 11 Home / Pro)

Run in **PowerShell as Administrator**. Using native `dism.exe` avoids PowerShell 7 MSIX `Get-WindowsCapability` errors—it may pause mid-progress for several minutes, so let it finish:

```powershell
dism.exe /Online /Add-Capability /CapabilityName:OpenSSH.Server~~~~0.0.1.0
Set-Service -Name sshd -StartupType Automatic
Start-Service sshd

# Restrict default SSH firewall rule strictly to Private networks (your home Wi-Fi)
if (Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue) {
    Set-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -Profile Private -Enabled True
} else {
    New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -DisplayName 'OpenSSH Server (sshd)' -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort 22 -Profile Private
}

# Allow SSH strictly from Tailscale's CGNAT mesh range (100.64.0.0/10)
if (-not (Get-NetFirewallRule -Name 'OpenSSH-Server-Tailscale' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'OpenSSH-Server-Tailscale' -DisplayName 'OpenSSH Server (Tailscale)' -Direction Inbound -Protocol TCP -LocalPort 22 -RemoteAddress '100.64.0.0/10' -Profile Any -Action Allow
}
```

### 7.2 Register the Silent Manual `Copyparty_Server` Task

Run in a **normal (non-Admin) PowerShell** window. Using `conhost.exe --headless` runs Copyparty completely invisibly inside your active Windows logon session—it stays alive with the lid closed or screen locked, lets non-admin `party -Stop` kill the full worker tree cleanly, never auto-starts at boot, never dies on battery or after 72 hours, and refuses to register if `party.conf` is missing (it only requires logging into Windows once after a reboot):

```powershell
$partyDir = if ([string]::IsNullOrWhiteSpace($env:PARTY_DIR)) { 'C:\Tools\copyparty' } else { $env:PARTY_DIR.Trim().Trim('"') }
$exe  = Join-Path $partyDir 'copyparty.exe'
$conf = Join-Path $partyDir 'party.conf'
if (-not (Test-Path -LiteralPath $exe) -or -not (Test-Path -LiteralPath $conf)) {
    throw "Missing $exe or $conf — finish Steps 1–2 first."
}

$action    = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument ('--headless "' + $exe + '" -c "' + $conf + '"') -WorkingDirectory $partyDir
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName 'Copyparty_Server' -Action $action -Principal $principal -Settings $settings -Force
```

Test it locally before touching your phone (use the same terminal):

<!-- copy: lines -->
```powershell
party -Bg
party -Check
party -Stop
```

`party -Check` should show `OpenSSH (sshd): Running` and `Task (Copyparty_Server): Ready`.

### 7.3 Pair Termux with an Ed25519 Key & Disable Passwords

1. **Generate your phone's key in [Termux](../configs/termux/README.md)** (install **Termux** from F-Droid, not Play Store):
   ```bash
   pkg update -y && pkg install -y openssh
   ssh-keygen -t ed25519 -C "termux-phone"
   cat ~/.ssh/id_ed25519.pub
   ```
   Copy the full `ssh-ed25519 ...` output line. *(For 1-tap widget use, press Enter twice for an empty passphrase—and keep a strong Android screen lock enabled.)*

2. **Authorize that key on Windows** (**PowerShell as Administrator**):
   <!-- inputs: PUBKEY="Termux id_ed25519.pub line" -->
   ```powershell
   $pubKey = '<PUBKEY>'.Trim()
   if ($pubKey -notmatch '^ssh-ed25519\s+') { throw 'Paste the full ssh-ed25519 public key line.' }
   $authFile = 'C:\ProgramData\ssh\administrators_authorized_keys'
   $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
   [System.IO.File]::WriteAllText($authFile, "$pubKey`n", $utf8NoBom)
   icacls.exe $authFile /reset | Out-Null
   icacls.exe $authFile /inheritance:r /grant '*S-1-5-18:F' /grant '*S-1-5-32-544:F'
   ```
   * **Windows Admin account quirk:** For accounts in the `Administrators` group, Windows OpenSSH **ignores** `%USERPROFILE%\.ssh\authorized_keys` and reads `C:\ProgramData\ssh\administrators_authorized_keys` instead—and silently rejects it if permissions aren't locked exclusively to `SYSTEM` (`*S-1-5-18`) and `Administrators` (`*S-1-5-32-544`). *(Non-Admin accounts use `%USERPROFILE%\.ssh\authorized_keys`. To pair a second phone later, append a newline + key instead of overwriting.)*

3. **Test passwordless login on BOTH networks BEFORE turning passwords off** (run in Termux; this also caches your PC's host fingerprints):
   <!-- inputs: USER="Windows username", LAN_IP="PC LAN IP|192.168.1.50", TS_IP="Tailscale IP|100.x.y.z" -->
   <!-- copy: lines -->
   ```bash
   ssh -o PasswordAuthentication=no <USER>@<LAN_IP> echo OK
   ssh -o PasswordAuthentication=no <USER>@<TS_IP> echo OK
   ```
   Type `yes` to trust each fingerprint on first connect. Wait until **both** lines print `OK`. *(Unsure of your Windows SSH username? Run `whoami` on Windows and use the part after `\`.)*

4. **Disable SSH passwords** (**PowerShell as Administrator** — backs up `sshd_config.bak`, puts directives at the top where OpenSSH's first-match-wins parser reads them globally, validates with `sshd.exe -t`, and only restarts if valid):
   ```powershell
   $cfg = 'C:\ProgramData\ssh\sshd_config'
   $bak = "$cfg.bak"
   $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
   if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $cfg -Destination $bak }
   $lines = [System.IO.File]::ReadAllLines($cfg) | Where-Object {
       $_ -notmatch '^\s*(PubkeyAuthentication|PasswordAuthentication)\s+'
   }
   $updated = @('PubkeyAuthentication yes', 'PasswordAuthentication no', '') + @($lines)
   [System.IO.File]::WriteAllText($cfg, (($updated -join "`n") + "`n"), $utf8NoBom)
   & 'C:\Windows\System32\OpenSSH\sshd.exe' -t
   if ($LASTEXITCODE -ne 0) {
       Copy-Item -LiteralPath $bak -Destination $cfg -Force
       throw 'sshd_config validation failed; restored backup.'
   }
   Restart-Service sshd
   ```
   Keep the Admin PowerShell window open until you re-run one `ssh -o PasswordAuthentication=no ... echo OK` check from Termux to confirm key login still works.

> [!TIP]
> Back up your private key (`~/.ssh/id_ed25519`) **only** inside a password manager (e.g., [Bitwarden](https://bitwarden.com/)). Never commit it to Git repos or leave copies in cloud-synced folders.

### 7.4 Paste-Safe Termux Config & 1-Tap Home Screen Widgets

Paste this single block into **Termux**—no interactive prompts, runs inside a subshell so your shell stays clean, backs up any existing `~/.ssh/config` to `.bak`, writes both host aliases + both widget scripts, and syntax-checks them with `bash -n`:

<!-- inputs: USER="Windows username", LAN_IP="PC LAN IP|192.168.1.50", TS_IP="Tailscale IP|100.x.y.z" -->
```bash
(
  set -e
  USER="<USER>"
  LAN_IP="<LAN_IP>"
  TS_IP="<TS_IP>"

  mkdir -p ~/.ssh ~/.shortcuts/tasks
  [ -f ~/.ssh/config ] && cp ~/.ssh/config ~/.ssh/config.bak

  cat > ~/.ssh/config <<EOF
Host laptop-lan laptop-ts
  User $USER
  IdentityFile ~/.ssh/id_ed25519
  IdentitiesOnly yes
  IgnoreUnknown WarnWeakCrypto
  WarnWeakCrypto no-pq-kex
  ServerAliveInterval 15
  ServerAliveCountMax 2

Host laptop-lan
  HostName $LAN_IP

Host laptop-ts
  HostName $TS_IP
EOF
  chmod 600 ~/.ssh/config

  cat > ~/.shortcuts/tasks/Party-ON <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
notify() {
  command -v termux-toast >/dev/null 2>&1 || return 0
  timeout 2 termux-toast -g bottom "$1" >/dev/null 2>&1 &
}

START_CMD='cmd.exe /c "schtasks.exe /run /tn Copyparty_Server >nul 2>&1 & exit /b 0"'
if ssh -o ConnectTimeout=2 -o BatchMode=yes laptop-lan "$START_CMD" >/dev/null 2>&1; then
  TARGET="http://$(ssh -G laptop-lan | awk '/^hostname /{print $2}'):3923/"
  MODE="LAN"
elif ssh -o ConnectTimeout=5 -o BatchMode=yes laptop-ts "$START_CMD" >/dev/null 2>&1; then
  TARGET="http://$(ssh -G laptop-ts | awk '/^hostname /{print $2}'):3923/"
  MODE="Tailscale"
else
  notify "PC unreachable (check Wi-Fi or Tailscale)"
  exit 1
fi

READY=0
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  CODE="$(curl -s -m 1 -o /dev/null -w '%{http_code}' "$TARGET" 2>/dev/null || true)"
  if [ -n "$CODE" ] && [ "$CODE" != "000" ]; then
    READY=1
    break
  fi
  sleep 0.5
done

if [ "$READY" -eq 1 ]; then
  notify "Copyparty ON ($MODE)"
  termux-open-url "$TARGET"
else
  notify "Started ($MODE), port 3923 not ready yet"
  exit 1
fi
EOF

  cat > ~/.shortcuts/tasks/Party-OFF <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
notify() {
  command -v termux-toast >/dev/null 2>&1 || return 0
  timeout 2 termux-toast -g bottom "$1" >/dev/null 2>&1 &
}

buzz() {
  command -v termux-vibrate >/dev/null 2>&1 || return 0
  timeout 2 termux-vibrate -d 60 >/dev/null 2>&1 &
}

STOP_CMD='cmd.exe /c "schtasks.exe /end /tn Copyparty_Server >nul 2>&1 & taskkill.exe /F /T /IM copyparty.exe >nul 2>&1 & exit /b 0"'
if ssh -o ConnectTimeout=2 -o BatchMode=yes laptop-lan "$STOP_CMD" >/dev/null 2>&1; then
  MODE="LAN"
elif ssh -o ConnectTimeout=5 -o BatchMode=yes laptop-ts "$STOP_CMD" >/dev/null 2>&1; then
  MODE="Tailscale"
else
  notify "PC unreachable (check Wi-Fi or Tailscale)"
  wait
  exit 1
fi
notify "Copyparty OFF ($MODE)"
buzz
wait
EOF

  chmod +x ~/.shortcuts/tasks/Party-ON ~/.shortcuts/tasks/Party-OFF
  bash -n ~/.shortcuts/tasks/Party-ON ~/.shortcuts/tasks/Party-OFF && echo "Syntax OK"
)
```

*(Note: `IgnoreUnknown WarnWeakCrypto` + `WarnWeakCrypto no-pq-kex` quiet post-quantum warnings between newer Termux OpenSSH and Windows' built-in OpenSSH without breaking older clients. `Party-ON` tries home LAN first in 2 seconds and automatically falls back to Tailscale on 5G. Because modern Android often throttles background toasts from `Termux:API`, `Party-OFF` pairs the toast with a short `termux-vibrate` pulse plus `wait` for reliable tactile confirmation.)*

**Wire up the Android 1-tap widget:**
1. Install **Termux:Widget** (and optionally **Termux:API** for toast notifications) from **F-Droid** so signatures match your Termux app—do not mix F-Droid and Play Store builds.
2. In Android **Settings → Apps → Termux** (and **Termux:Widget**), enable **Display over other apps** so `Party-ON` can open your browser from the background shortcut.
3. Long-press your home screen → **Widgets → Termux:Widget** (list or single shortcut), tap refresh, and enjoy 1-tap **Party-ON** / **Party-OFF**.

> [!TIP]
> Want the full 6-widget bed-remote suite (`PC-Shell`, interactive `PC-Status` notification card, `PC-Lock`, `Goodnight` hibernate, and the shared `pc-remote.sh` helper)? Continue to [`windows-ssh-termux-remote.md`](./windows-ssh-termux-remote.md)—Steps 7.1 & 7.3 here already cover its OpenSSH setup.

<details>
<summary>Rollback / Disable Remote Mode (Windows PowerShell as Administrator)</summary>

```powershell
# Remove the silent background task
Unregister-ScheduledTask -TaskName 'Copyparty_Server' -Confirm:$false -ErrorAction SilentlyContinue

# Stop and disable OpenSSH Server
Stop-Service sshd -ErrorAction SilentlyContinue
Set-Service sshd -StartupType Disabled -ErrorAction SilentlyContinue

# Wipe authorized phone keys
if (Test-Path -LiteralPath 'C:\ProgramData\ssh\administrators_authorized_keys') {
    Clear-Content -LiteralPath 'C:\ProgramData\ssh\administrators_authorized_keys'
}

# Optional: remove the Tailscale SSH firewall rule & restore default sshd_config
Remove-NetFirewallRule -Name 'OpenSSH-Server-Tailscale' -ErrorAction SilentlyContinue
if (Test-Path -LiteralPath 'C:\ProgramData\ssh\sshd_config.bak') {
    Copy-Item -LiteralPath 'C:\ProgramData\ssh\sshd_config.bak' -Destination 'C:\ProgramData\ssh\sshd_config' -Force
}
```

Manual `party` (foreground) and Steps 1–6 remain intact.

</details>

---

<details>
<summary>Traps & Troubleshooting (ERR_ADDRESS_UNREACHABLE, .local, WinError 5, autofill, VLC HDR & stale tailnet)</summary>

* **`ERR_ADDRESS_UNREACHABLE` on phone (same Wi-Fi):** Your router almost certainly has **SSID / AP Isolation** turned ON, or Windows flipped the Wi-Fi network profile back to `Public`. Disable isolation in the router, toggle phone Wi-Fi off/on, and re-check `Get-NetConnectionProfile`.
* **`ERR_NAME_NOT_RESOLVED` on `.local` hostnames:** Android and Private DNS (DNS-over-TLS) bypass local mDNS `.local` resolution. Skip `.local` names and bookmark your router-bound LAN IP (`http://192.168.1.50:3923/`) and Tailscale IP (`http://100.x.y.z:3923/`).
* **`WinError 5` (Access Denied) on dual-boot `D:\Users\<OTHER_USER>`:** Windows NTFS ACLs block browsing another OS install's user profile. Open that folder **once** in Windows Explorer, accept the UAC shield prompt so Windows grants your current account access, and refresh Copyparty.
* **Password manager (e.g., Bitwarden / Chrome) stays silent on `http://`:** Confirm both exact `http://IP:3923` origins (no trailing `/`, comma-separated, no spaces) are added in `chrome://flags` → `Insecure origins treated as secure` and Chrome was relaunched, and that both URIs exist in the saved login item.
* **VLC Android lags/stutters on 4K or 10-bit HDR `.mkv` streams:** Raise **Settings → Advanced → Network caching value** to `4000` ms, toggle **Hardware Acceleration** between **Full** and **Decoding**, or try **`mpv-android`** from F-Droid. On mobile 5G, run `tailscale status` on Windows to check if carrier CGNAT forced a `relay` (DERP) instead of `direct`.
* **Stale old Tailscale tailnet or ghost devices:** In the Tailscale Admin Console go to **Settings → General → Delete tailnet** to wipe legacy state cleanly, then run `tailscale logout` on Windows and sign in fresh on both devices.

</details>
