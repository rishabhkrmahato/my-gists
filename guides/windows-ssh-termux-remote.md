[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/windows-ssh-termux-remote.md)

# Windows SSH Pocket Remote (`Termux:Widget`)

Control a Windows 10/11 PC from your Android home screen using key-only OpenSSH and a 6-button [Termux:Widget](https://f-droid.org/en/packages/com.termux.widget/) suite (`PC-Shell` plus silent `1-Party-ON`..`5-Goodnight` tasks on a shared `~/.local/lib/pc-remote.sh` helper). Commands travel over home Wi-Fi LAN (0 MB ISP quota) and fall back automatically to [Tailscale](https://tailscale.com/) on 5G—zero remote-desktop bloat and zero open router ports.

Prerequisites: Windows 10/11, F-Droid [Termux](../configs/termux/README.md) + [Termux:API](https://f-droid.org/en/packages/com.termux.api/) + [Termux:Widget](https://f-droid.org/en/packages/com.termux.widget/) (all from the same F-Droid signing source), optional [Tailscale](https://tailscale.com/) for 5G access, and optional [Copyparty](./home-cloud-copyparty.md) for the `1-Party-ON`/`2-Party-OFF` buttons.

## What You Get — 4 Real Rules of Windows SSH

- **Session 0 backstage:** SSH commands have full CLI access to your scripts and tools, but zero desktop GUI popups—screen lock and hibernate must trigger `Interactive` Scheduled Tasks.
- **Silent Admin token:** Accounts in Windows `Administrators` run elevated over SSH with no UAC prompt. Keep a strong Android screen lock enabled and store your private key only in a password manager (e.g., [Bitwarden](https://bitwarden.com/)).
- **Disconnect kills foreground jobs:** Closing or dropping an SSH session kills anything running directly inside it; use Scheduled Tasks for long background processes.
- **Hibernate is a one-way door:** Once the PC suspends or hibernates, SSH cannot wake it back up (you need physical power or Wake-on-LAN outside this guide).

---

## Step 1 — Windows OpenSSH Server (Key-Only + Scoped Firewall)

> [!TIP]
> Already finished Step 7.1 & 7.3 in [`home-cloud-copyparty.md`](./home-cloud-copyparty.md)? Skip straight to **Step 2**.

1. **Install & restrict OpenSSH Server** (**PowerShell as Administrator**). Using native `dism.exe` avoids PowerShell 7 MSIX `Get-WindowsCapability` errors—it may pause mid-progress for several minutes, so let it finish:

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

2. **Generate your phone's Ed25519 key in [Termux](../configs/termux/README.md):**

   ```bash
   pkg update -y && pkg install -y openssh
   ssh-keygen -t ed25519 -C "termux-phone"
   cat ~/.ssh/id_ed25519.pub
   ```

   Copy the full `ssh-ed25519 ...` output line. *(For 1-tap widget use, press Enter twice for an empty passphrase—and keep a strong Android screen lock enabled.)*

3. **Authorize that key on Windows** (**PowerShell as Administrator**):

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

4. **Test passwordless login on BOTH networks BEFORE turning passwords off** (run in Termux; this also caches your PC's host fingerprints):

   <!-- inputs: USER="Windows username", LAN_IP="PC LAN IP|192.168.1.50", TS_IP="Tailscale IP|100.x.y.z" -->
   <!-- copy: lines -->
   ```bash
   ssh -o PasswordAuthentication=no <USER>@<LAN_IP> echo OK
   ssh -o PasswordAuthentication=no <USER>@<TS_IP> echo OK
   ```

   Type `yes` to trust each fingerprint on first connect. Wait until **both** lines print `OK`. *(Unsure of your Windows SSH username? Run `whoami` on Windows and use the part after `\`.)*

5. **Disable SSH passwords** (**PowerShell as Administrator** — backs up `sshd_config.bak`, puts directives at the top where OpenSSH's first-match-wins parser reads them globally, validates with `sshd.exe -t`, and only restarts if valid):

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

---

## Step 2 — Register Silent Windows Tasks (`Remote_Lock` & `Remote_Hibernate`)

Run in a **normal (non-Admin) PowerShell** window. On Modern Standby (`S0`) laptops, legacy Sleep is unreliable and wakes up overnight—native `shutdown.exe /h` with a ~2-second headless delay (`ping.exe -n 3 127.0.0.1 >nul`) gives 0% overnight battery drain, zero 3 AM wakeups, and lets the SSH command exit cleanly before power-off:

```powershell
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew

$lockAction = New-ScheduledTaskAction -Execute 'rundll32.exe' -Argument 'user32.dll,LockWorkStation'
Register-ScheduledTask -TaskName 'Remote_Lock' -Action $lockAction -Principal $principal -Settings $settings -Force | Out-Null

$hibAction = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument '--headless cmd.exe /c "ping.exe -n 3 127.0.0.1 >nul & shutdown.exe /h"'
Register-ScheduledTask -TaskName 'Remote_Hibernate' -Action $hibAction -Principal $principal -Settings $settings -Force | Out-Null

Get-ScheduledTask -TaskName 'Remote_Lock', 'Remote_Hibernate' | Select-Object TaskName, State
```

Both tasks should print `Ready`. Verify them locally before touching your phone (save any open work before testing hibernate):

<!-- copy: lines -->
```powershell
schtasks /run /tn Remote_Lock
schtasks /run /tn Remote_Hibernate
```

---

## Step 3 — Termux SSH Config (`laptop-lan` & `laptop-ts`)

*(Skip this step if you already created `laptop-lan` and `laptop-ts` via Step 7.4 in [`home-cloud-copyparty.md`](./home-cloud-copyparty.md).)*

Paste this subshell block into **Termux**—it backs up any existing `~/.ssh/config` to `.bak`, writes both host aliases, and locks permissions to `600`:

<!-- inputs: USER="Windows username", LAN_IP="PC LAN IP|192.168.1.50", TS_IP="Tailscale IP|100.x.y.z" -->
```bash
(
  set -e
  USER="<USER>"
  LAN_IP="<LAN_IP>"
  TS_IP="<TS_IP>"

  mkdir -p ~/.ssh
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
  echo "SSH config updated"
)
```

*(`IgnoreUnknown WarnWeakCrypto` + `WarnWeakCrypto no-pq-kex` quiet post-quantum warnings between newer Termux OpenSSH and Windows' built-in OpenSSH without breaking older clients.)*

---

## Step 4 — Shared Helper & 6-Widget Suite

Numeric prefixes keep **Termux:Widget** sorted cleanly—`1-Party-ON` sits directly above `2-Party-OFF`, daily checks sit in the middle, and `5-Goodnight` stays quarantined at the bottom away from accidental taps:

| Widget | Folder | Mode | Action |
| :--- | :--- | :--- | :--- |
| `PC-Shell` | `~/.shortcuts/` | Interactive | Opens Windows PowerShell (`powershell.exe -NoLogo`) directly with LAN→Tailscale fallback |
| `1-Party-ON` | `~/.shortcuts/tasks/` | Silent | Starts `Copyparty_Server`, waits for port `:3923`, and opens it in your browser |
| `2-Party-OFF` | `~/.shortcuts/tasks/` | Silent | Ends `Copyparty_Server` and kills any remaining `copyparty.exe` worker |
| `3-PC-Status` | `~/.shortcuts/tasks/` | Silent | Posts a 2-line notification card (`Bat · RAM · Up` / `Party · C: free`) with inline **Refresh**, **Party ON/OFF**, and **Lock** buttons |
| `4-PC-Lock` | `~/.shortcuts/tasks/` | Silent | Triggers `Remote_Lock` inside your active desktop session |
| `5-Goodnight` | `~/.shortcuts/tasks/` | Silent | Stops Copyparty if present (ignores missing task/process), then triggers `Remote_Hibernate` |

**Haptics:** `40ms` info · `60ms` ok · `60ms·60ms` goodnight · `200ms` + notification error

Paste this single subshell installer into **Termux** to create `~/.local/lib/pc-remote.sh`, all 6 executable scripts, and run `bash -n` syntax validation:

```bash
(
  set -e
  mkdir -p ~/.local/lib ~/.shortcuts ~/.shortcuts/tasks

  cat > ~/.local/lib/pc-remote.sh <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
# Shared helpers for Termux:Widget Windows SSH remote scripts

pc_host_ip() {
  ssh -G "$1" 2>/dev/null | awk '/^hostname /{print $2; exit}'
}

pc_buzz() {
  command -v termux-vibrate >/dev/null 2>&1 || return 0
  timeout 3 termux-vibrate -d "${1:-60}" >/dev/null 2>&1 || true
}

pc_notify() {
  command -v termux-notification >/dev/null 2>&1 || return 0
  timeout 4 termux-notification --alert-once "$@" >/dev/null 2>&1 || true
}

# Sets PC_MODE ("LAN" | "Tailscale" | "") and returns SSH exit code.
# Only retries laptop-ts when laptop-lan fails with exit code 255 (unreachable).
pc_ssh() {
  local cmd="$1" rc
  PC_MODE="LAN"
  ssh -n -o ConnectTimeout=2 -o BatchMode=yes laptop-lan "$cmd" 2>/dev/null
  rc=$?
  if [ "$rc" -eq 255 ]; then
    PC_MODE="Tailscale"
    ssh -n -o ConnectTimeout=5 -o BatchMode=yes laptop-ts "$cmd" 2>/dev/null
    rc=$?
  fi
  if [ "$rc" -eq 255 ]; then
    PC_MODE=""
  fi
  return "$rc"
}
EOF

  cat > ~/.shortcuts/tasks/1-Party-ON <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
. "$HOME/.local/lib/pc-remote.sh"

START_CMD='cmd.exe /c "schtasks.exe /run /tn Copyparty_Server >nul 2>&1 & exit /b 0"'
pc_ssh "$START_CMD" >/dev/null
RC=$?
if [ "$RC" -eq 255 ]; then
  pc_buzz 200
  pc_notify --id pc-party --title "Party ON failed" --content "PC unreachable (check Wi-Fi or Tailscale)"
  exit 1
elif [ "$RC" -ne 0 ]; then
  pc_buzz 200
  pc_notify --id pc-party --title "Party ON failed ($PC_MODE)" --content "Remote start command returned exit $RC"
  exit 1
fi

if [ "$PC_MODE" = "LAN" ]; then
  TARGET="http://$(pc_host_ip laptop-lan):3923/"
else
  TARGET="http://$(pc_host_ip laptop-ts):3923/"
fi

READY=0
for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
  CODE="$(curl -s -m 1 -o /dev/null -w '%{http_code}' "$TARGET" 2>/dev/null || true)"
  if [ -n "$CODE" ] && [ "$CODE" != "000" ]; then
    READY=1
    break
  fi
  sleep 0.5
done

if [ "$READY" -eq 1 ]; then
  pc_buzz 60
  termux-open-url "$TARGET" >/dev/null 2>&1 || true
else
  pc_buzz 200
  pc_notify --id pc-party --title "Copyparty not ready ($PC_MODE)" --content "Task triggered, port 3923 did not respond"
  exit 1
fi
EOF

  cat > ~/.shortcuts/tasks/2-Party-OFF <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
. "$HOME/.local/lib/pc-remote.sh"

STOP_CMD='cmd.exe /c "schtasks.exe /end /tn Copyparty_Server >nul 2>&1 & taskkill.exe /F /T /IM copyparty.exe >nul 2>&1 & exit /b 0"'
pc_ssh "$STOP_CMD" >/dev/null
RC=$?
if [ "$RC" -eq 255 ]; then
  pc_buzz 200
  pc_notify --id pc-party --title "Party OFF failed" --content "PC unreachable (check Wi-Fi or Tailscale)"
  exit 1
elif [ "$RC" -ne 0 ]; then
  pc_buzz 200
  pc_notify --id pc-party --title "Party OFF failed ($PC_MODE)" --content "Remote stop command returned exit $RC"
  exit 1
fi
pc_buzz 60
EOF

  cat > ~/.shortcuts/tasks/3-PC-Status <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
. "$HOME/.local/lib/pc-remote.sh"

T="$HOME/.shortcuts/tasks"
IFS= read -r PS_CMD <<'PS'
$os=Get-CimInstance Win32_OperatingSystem;$b=Get-CimInstance Win32_Battery|Select-Object -First 1;$bat=if($b){$ac=if($b.BatteryStatus -eq 1){'Bat'}else{'AC'};''+$b.EstimatedChargeRemaining+[char]37+' ('+$ac+')'}else{'AC'};$ram=[math]::Round((($os.TotalVisibleMemorySize-$os.FreePhysicalMemory)/$os.TotalVisibleMemorySize)*100);$up=(Get-Date)-$os.LastBootUpTime;$u=if($up.Days -gt 0){''+$up.Days+'d '+$up.Hours+'h'}else{''+$up.Hours+'h '+$up.Minutes+'m'};$c=[math]::Round((Get-PSDrive C).Free/1GB,1);$p=if(Get-Process copyparty -EA 0){'ON'}else{'OFF'};Write-Output ($bat+'|'+$ram+[char]37+'|'+$u+'|'+$p+'|'+$c+'GB')
PS

TMP_OUT="$(mktemp)"
trap 'rm -f "$TMP_OUT"' EXIT
pc_ssh "powershell.exe -NoProfile -NonInteractive -Command \"$PS_CMD\"" >"$TMP_OUT"
RC=$?
OUT="$(tr -d '\r' < "$TMP_OUT")"
OUT="${OUT##*$'\n'}"

if [ "$RC" -eq 255 ]; then
  pc_buzz 200
  pc_notify --id pc-status \
    --title "PC offline / unreachable" \
    --content "Check Wi-Fi, Tailscale, or power state" \
    --button1 "Retry" --button1-action "$T/3-PC-Status"
  exit 1
elif [ "$RC" -ne 0 ] || [ -z "$OUT" ]; then
  pc_buzz 200
  pc_notify --id pc-status \
    --title "PC Status failed ($PC_MODE)" \
    --content "PowerShell query returned exit $RC" \
    --button1 "Retry" --button1-action "$T/3-PC-Status"
  exit 1
fi

IFS='|' read -r BAT RAM UP PARTY FREE <<< "$OUT"
if [ -z "$FREE" ]; then
  pc_buzz 200
  pc_notify --id pc-status \
    --title "PC Status parse error ($PC_MODE)" \
    --content "Unexpected output: $OUT" \
    --button1 "Retry" --button1-action "$T/3-PC-Status"
  exit 1
fi

BTNS=(--button1 "Refresh" --button1-action "$T/3-PC-Status")
if [ "$PARTY" = "ON" ] && [ -x "$T/2-Party-OFF" ]; then
  BTNS+=(--button2 "Party OFF" --button2-action "$T/2-Party-OFF && $T/3-PC-Status" --button3 "Lock" --button3-action "$T/4-PC-Lock")
elif [ -x "$T/1-Party-ON" ]; then
  BTNS+=(--button2 "Party ON" --button2-action "$T/1-Party-ON" --button3 "Lock" --button3-action "$T/4-PC-Lock")
else
  BTNS+=(--button2 "Lock" --button2-action "$T/4-PC-Lock")
fi

pc_buzz 40
pc_notify --id pc-status \
  --title "PC Online ($PC_MODE)" \
  --content "$(printf 'Bat %s · RAM %s · Up %s\nParty %s · C: %s free' "$BAT" "$RAM" "$UP" "$PARTY" "$FREE")" \
  "${BTNS[@]}"
EOF

  cat > ~/.shortcuts/tasks/4-PC-Lock <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
. "$HOME/.local/lib/pc-remote.sh"

pc_ssh 'schtasks.exe /run /tn Remote_Lock' >/dev/null
RC=$?
if [ "$RC" -eq 0 ]; then
  pc_buzz 60
elif [ "$RC" -eq 255 ]; then
  pc_buzz 200
  pc_notify --id pc-lock --title "PC Lock failed" --content "PC unreachable (check Wi-Fi or Tailscale)"
  exit 1
else
  pc_buzz 200
  pc_notify --id pc-lock --title "PC Lock failed ($PC_MODE)" --content "Remote_Lock task returned exit $RC"
  exit 1
fi
EOF

  cat > ~/.shortcuts/tasks/5-Goodnight <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
. "$HOME/.local/lib/pc-remote.sh"

GOODNIGHT_CMD='cmd.exe /c "schtasks.exe /end /tn Copyparty_Server >nul 2>&1 & taskkill.exe /F /T /IM copyparty.exe >nul 2>&1 & schtasks.exe /run /tn Remote_Hibernate"'
pc_ssh "$GOODNIGHT_CMD" >/dev/null
RC=$?
if [ "$RC" -eq 0 ]; then
  pc_buzz 60
  sleep 0.12
  pc_buzz 60
elif [ "$RC" -eq 255 ]; then
  pc_buzz 200
  pc_notify --id pc-goodnight --title "Goodnight failed" --content "PC unreachable (check Wi-Fi or Tailscale)"
  exit 1
else
  pc_buzz 200
  pc_notify --id pc-goodnight --title "Goodnight failed ($PC_MODE)" --content "Remote_Hibernate task returned exit $RC"
  exit 1
fi
EOF

  cat > ~/.shortcuts/PC-Shell <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
echo "Connecting to PC (LAN)..."
T0=$(date +%s)
ssh -o ConnectTimeout=2 -o BatchMode=yes -t laptop-lan "powershell.exe -NoLogo"
RC=$?
ELAPSED=$(( $(date +%s) - T0 ))

if [ "$RC" -eq 255 ] && [ "$ELAPSED" -le 4 ]; then
  echo "LAN unreachable — trying Tailscale..."
  T0=$(date +%s)
  ssh -o ConnectTimeout=5 -o BatchMode=yes -t laptop-ts "powershell.exe -NoLogo"
  RC=$?
  ELAPSED=$(( $(date +%s) - T0 ))
fi

if [ "$RC" -ne 0 ]; then
  echo
  if [ "$RC" -eq 255 ] && [ "$ELAPSED" -le 7 ]; then
    echo "PC unreachable (check Wi-Fi or Tailscale)."
  else
    echo "Session ended or disconnected (exit $RC)."
  fi
  echo "Press any key to close..."
  read -r -n 1 -s
fi
exit "$RC"
EOF

  chmod +x ~/.local/lib/pc-remote.sh ~/.shortcuts/PC-Shell \
    ~/.shortcuts/tasks/1-Party-ON ~/.shortcuts/tasks/2-Party-OFF \
    ~/.shortcuts/tasks/3-PC-Status ~/.shortcuts/tasks/4-PC-Lock \
    ~/.shortcuts/tasks/5-Goodnight

  bash -n ~/.local/lib/pc-remote.sh ~/.shortcuts/PC-Shell \
    ~/.shortcuts/tasks/1-Party-ON ~/.shortcuts/tasks/2-Party-OFF \
    ~/.shortcuts/tasks/3-PC-Status ~/.shortcuts/tasks/4-PC-Lock \
    ~/.shortcuts/tasks/5-Goodnight && echo "Syntax OK"
)
```

* **Without Copyparty:** Remove the two server widgets—`5-Goodnight` still works cleanly without them:
  ```bash
  rm -f ~/.shortcuts/tasks/1-Party-ON ~/.shortcuts/tasks/2-Party-OFF
  ```
* **Upgrading from older unnumbered `Party-ON`/`Party-OFF`:** Test `1-Party-ON` and `2-Party-OFF` first, then remove the legacy scripts:
  ```bash
  rm -f ~/.shortcuts/tasks/Party-ON ~/.shortcuts/tasks/Party-OFF
  ```

---

## Step 5 — Android Permissions & Home-Screen Box

1. Install **Termux**, **Termux:API**, and **Termux:Widget** from the **exact same F-Droid source** (never mix with Google Play Store or GitHub Releases APKs—mismatched signatures break plugin binding). Also install the CLI bridge once in Termux if you have not already:
   ```bash
   pkg install -y termux-api
   ```
2. Enable three Android permissions:
   * **Display over other apps** ON for **Termux** & **Termux:Widget** (required so `1-Party-ON` can open your browser from the background).
   * **App battery usage → Unrestricted** on **Termux** and its plugins.
   * **Notifications ON** for **Termux:API** (required for `3-PC-Status` cards and error alerts).
3. Long-press your home screen → **Widgets → Termux:Widget** (list widget), tap **refresh**, and test in safe order: **`PC-Shell` → `3-PC-Status` (+ inline buttons) → `4-PC-Lock` → `5-Goodnight` last**.

---

<details>
<summary>Rollback / Cleanup (Windows Tasks & Termux Widgets)</summary>

**Remove the Windows tasks (normal or Admin PowerShell):**

```powershell
Unregister-ScheduledTask -TaskName 'Remote_Lock', 'Remote_Hibernate' -Confirm:$false -ErrorAction SilentlyContinue
```

**Remove the Termux helper & 6 widgets:**

```bash
rm -f ~/.local/lib/pc-remote.sh ~/.shortcuts/PC-Shell ~/.shortcuts/tasks/[1-5]-*
```

To stop and disable `sshd`, wipe `administrators_authorized_keys`, and restore `sshd_config.bak`, see the **Rollback / Disable Remote Mode** block at the end of Step 7 in [`home-cloud-copyparty.md`](./home-cloud-copyparty.md).

</details>

<details>
<summary>Traps & Lessons Learned (6 Real-World Pitfalls)</summary>

* **PowerShell 7.7+ MSIX `Access is denied.` over OpenSSH:** WinGet's `Microsoft.PowerShell` 7.7+ installs as a Store/MSIX `WindowsApps` stub, which Session 0 `sshd` blocks with `Access is denied.`. `PC-Shell` calls `powershell.exe -NoLogo` directly—zero errors, faster mobile startup, no broken Nerd Font boxes, and full access to `_bin` and CLI tools.
* **Win32-OpenSSH + `cmd.exe` multi-quote auto-close:** Nested double quotes in a remote `cmd.exe` command (such as `if exist "..." ("...")`) break Windows quote parsing and immediately slam the Termux window shut (`Connection closed`). Keep interactive shell commands quote-free (`powershell.exe -NoLogo`).
* **Modern Standby (`S0`) vs. Classic `S3` (`powercfg /a`):** On S0-only laptops, `rundll32 powrprof.dll` and WinForms `Suspend` promote to Hibernate anyway. Native `shutdown.exe /h` with a ~2-second `ping.exe` delay gives 0% overnight battery drain, zero 3 AM Modern Standby wakeups, and lets SSH exit cleanly before power-off.
* **Session 0 isolation (`LockWorkStation` silently does nothing):** `sshd` runs with no desktop session, so calling `rundll32 user32.dll,LockWorkStation` directly over SSH exits quietly without locking anything. `Remote_Lock` requires `LogonType Interactive` and an active logged-in desktop.
* **SSH exit `255` vs. remote command error & mid-session disconnect guard:** Only exit code `255` means SSH could not reach the host. `pc_ssh` skips Tailscale fallback on non-255 Windows errors so real command failures aren't masked, and `PC-Shell` checks `ELAPSED <= 4` before falling back so a dropped 20-minute session doesn't blindly retry Tailscale.
* **Android background `termux-toast` drops:** Modern Android throttles background toasts from `Termux:API`. All 6 widgets use `termux-vibrate` + `termux-notification --alert-once` instead—if `3-PC-Status` buzzes with no card appearing, verify Android **Notifications** are ON for **Termux:API**.

</details>
