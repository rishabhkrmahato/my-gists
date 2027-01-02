[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/website-live-preview.md)

# Website Live Preview (`prv`) — PC & Phone

One-command local PC and phone HTTPS/QR live preview for static sites and Cloudflare Pages—with zero firewall prompts. Built for **Windows PowerShell 5.1+ & CMD**, it binds strictly to `127.0.0.1`, auto-detects static sites vs. Cloudflare Pages projects, opens an optional zero-account `cloudflared` Quick Tunnel, renders an offline TrueColor half-block QR code directly in the terminal, and tears down the entire process tree atomically on exit.

Direct script: [`scripts/prv.ps1`](../scripts/prv.ps1) · Prerequisites: Windows 10/11, Python 3, optional `cloudflared` & Wrangler.

---

## Step 1 — Fresh Windows Prerequisites

1. **[Python 3](https://www.python.org/)** *(Static mode server)*:
   ```powershell
   winget install -e --id Python.Python.3.12
   ```
   `prv` probes `python --version` then `py -3 --version` and automatically ignores Windows Store's 0-byte `python.exe` stub.

2. **[cloudflared](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/)** *(Cloudflare Quick Tunnels give free, official, temporary `trycloudflare.com` HTTPS URLs with no account for phone testing; optional if you only pass `-LocalOnly`)*:
   ```powershell
   winget install -e --id Cloudflare.cloudflared
   ```

3. *(Optional)* **[Cloudflare Pages / Wrangler](https://developers.cloudflare.com/pages/functions/local-development/)** local emulator *(via [Node.js](https://nodejs.org/) LTS; global install starts much faster than `npx`)*:
   ```powershell
   winget install -e --id OpenJS.NodeJS.LTS
   ```
   Close and reopen your terminal so `npm` is on `PATH`, then:
   ```powershell
   npm install -g wrangler --allow-scripts=esbuild,workerd
   ```
   `--allow-scripts=esbuild,workerd` is required on modern npm so native Windows binaries unpack properly. Keep using `wrangler pages dev` for existing Pages projects despite the `cf` 1.0 CLI notice.

Close and reopen your terminal after installing so Windows loads the updated `PATH`.

---

## Step 2 — `_bin\` Bootstrap (`prv.ps1` + `prv.cmd`)

<details>
<summary>One-Command _bin\ Bootstrap (PowerShell 5.1+ — downloads prv.ps1, writes prv.cmd, adds PATH)</summary>

```powershell
$bin = Join-Path $env:USERPROFILE 'Documents\GitHub\_bin'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$url = 'https' + '://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/prv.ps1'
New-Item -ItemType Directory -Path $bin -Force | Out-Null
Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile (Join-Path $bin 'prv.ps1')
$cmd = "@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%~dp0prv.ps1`" %*`r`n"
[System.IO.File]::WriteAllText((Join-Path $bin 'prv.cmd'), $cmd, $utf8NoBom)

$entries = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
if ($entries -notcontains $bin) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $bin) -join ';'), 'User')
}
```

Close and reopen your terminal so Windows loads the updated `PATH`, then verify with `prv -h`.

</details>

Or manually place [`prv.ps1`](../scripts/prv.ps1) in `%USERPROFILE%\Documents\GitHub\_bin\` alongside this exact 2-line `prv.cmd` shim for CMD:

```bat
@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0prv.ps1" %*
```

* PowerShell executes `prv.ps1` natively ahead of `prv.cmd`, so `Ctrl+C` is intercepted inside `prv` and never hits CMD's `Terminate batch job (Y/N)?` prompt—no PowerShell profile alias or function is needed (see [`configs/terminal/README.md`](../configs/terminal/README.md) if you want the optional shell setup).
* *(Optional)* Set `CTX_ROOT_DIR` (shared with [`ctx` & `xdf`](./ai-workflow.md)) if your project repos live outside `%USERPROFILE%\Documents\GitHub`.

---

## Step 3 — Modes, Flags & Daily Usage

### Static Mode *(default)*

Runs a hardened inline Python 3 `ThreadingHTTPServer` bound strictly to `127.0.0.1`:
* Strips conditional request headers (`If-Modified-Since`, `If-None-Match`, `If-Unmodified-Since`, `If-Match`) to prevent `304` responses, sends strict browser + Cloudflare Quick Tunnel no-cache headers (`Cache-Control: no-store, no-cache, must-revalidate, max-age=0`, `CDN-Cache-Control: no-store`, `Pragma: no-cache`, `Expires: 0`), and pins explicit MIME types (UTF-8 charset on `.html`, `.htm`, `.md`, `.txt`, `.xml`, `.js`, `.mjs`, `.css`, `.json`, plus `.webmanifest`, `.wasm`, `.svg`, `.woff2`, `.ico`, `.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, `.avif`).
* Serves custom `404.html` when present.
* Resolves extensionless clean-URL `.html` routes (e.g., `/upi` → `upi.html`, matching GitHub Pages and Cloudflare Pages) while preserving trailing-slash `404`s, dotfile/secret blocks, and `os.path.realpath` + `os.path.commonpath` containment.
* Blocks directory listings, dotfiles (except `.well-known`), secret files (`.pem`, `.key`, `.p12`, `.pfx`, `.jks`, `.keystore`, `.kdbx`, `.ppk`, `secret(s).{json,yaml,yml,toml}`, `credentials.json`, `service-account*.json`; non-dotfile templates ending in `.example`/`.sample`/`.template` stay allowed), and symlink/path-traversal escapes (`os.path.realpath` + `os.path.commonpath`).

### Cloudflare Pages Mode *(`-CF`, or auto-detected via `functions/` or `wrangler.toml`/`.json`/`.jsonc`)*

Runs local `wrangler pages dev . --ip 127.0.0.1 --port <N>` (falls back to `npx --yes wrangler` if global `wrangler` is missing) via `workerd`/Miniflare:
* **100% local:** Never touches Cloudflare accounts, live secrets, or monthly deploy limits; reads throwaway local secrets from a gitignored `.dev.vars` file if present.
* **Smart KV auto-binding:** When no `wrangler.*` config exists and `-KV` is omitted, scans `functions/` (`.js`/`.ts`/`.mjs`) for `env.<BINDING>.(get|put|delete|list|getWithMetadata)(` calls and passes `--kv=<BINDING>` automatically. Pass `-KV` to override explicitly.
* **Repo hygiene reminder:** Warns at startup if `.gitignore` exists and does not list `.wrangler`.

### Flags & Aliases

| Flag | Alias | Purpose |
| :--- | :--- | :--- |
| `[Target]` | — | Folder path, `.` (default), exact folder name, or unambiguous substring under `RootDir`. |
| `-Port <N>` | `-p` | Local port on `127.0.0.1` (`0` = deterministic per-project port in `20000..29999`, `256`-slot probe to isolate Service Workers/storage across repos; explicit `1..65535`). |
| `-CF` / `-Static` | — | Force Cloudflare Pages or Python 3 static mode (mutually exclusive). |
| `-KV <NAME[,NAME2]>` | — | Explicit Cloudflare KV binding name(s), comma-separated or repeated (`^[A-Za-z_][A-Za-z0-9_]*$`). |
| `-LocalOnly` | `-L` | Skip `cloudflared` Quick Tunnel (`127.0.0.1` only). |
| `-Timeout <mins>` | — | Auto-stop idle public tunnel after N minutes (default: `30`; `0` = off). |
| `-Open` | `-o` | Auto-open the local URL in your default browser once ready. |
| `-Path <route>` | — | Initial route appended to local URL, tunnel URL, and QR code (default: `/`). |
| `-Menu` | `-m` | Interactive numbered project picker over `RootDir`. |
| `-RootDir <dir>` | — | Override scan root (default: `CTX_ROOT_DIR` or `%USERPROFILE%\Documents\GitHub`). |
| `-Help` | `-h` | Show the TrueColor command reference (also accepts `--help`, `-help`, `/?`, `-?`, `/h`). |

### Mobile QR & Quick Tunnel

When `-LocalOnly` is not set, `prv` launches `cloudflared tunnel --no-autoupdate --url http://127.0.0.1:<port>` in parallel with the local server (`20s` startup timeout in Static mode, `35s` in CF Pages mode) and renders an **offline embedded C# (`PrvQr`) TrueColor half-block QR code** with a 1-module white quiet border:
* **Compact root URLs:** Root origins (`http(s)://host[:port][/]`) encode in **Alphanumeric mode** (typically Version 3-L, compact `29×29` modules → 16 QR lines; ~18–20 rows total with URL and hotkeys) for fast scanning in shorter windows.
* **Deep-link subpaths:** URLs with subpaths such as `-Path /admin` switch to case-preserving **Byte mode** (UTF-8, up to 106 bytes / Version 5-L).
* **Short-window tip:** Checks `[Console]::WindowHeight` against `qrLines + 2` and prints a resize tip (`Ctrl+-` or scroll up) when the pane is shorter than the QR block; switches automatically between side-by-side and stacked layouts based on window width.
* **Non-blocking DoH DNS check (`PrvDnsProbe`):** Renders the QR and local `[o]/[e]/[f]` hotkeys immediately, then polls `cloudflare-dns.com` (with `dns.google` fallback on transport error) in the background for up to `60` s without poisoning Windows' local DNS cache, printing a live `✓ Tunnel DNS ready` line once the `trycloudflare.com` hostname resolves.

### Common CLI Recipes

<!-- copy: lines -->
```powershell
# Auto-detect mode + Quick Tunnel + QR (or open picker when inside RootDir)
prv

# Open interactive project picker over RootDir
prv -m

# Serve a repo locally only and open the default browser
prv my-site -LocalOnly -o

# Deep-link local URL, tunnel URL, and QR to /admin
prv my-app -Path /admin

# Force Cloudflare Pages dev with explicit KV binding(s)
prv my-app -CF -KV DATA

# Pin a specific port and disable idle tunnel auto-shutdown
prv my-site -p 3000 -Timeout 0
```

---

## Step 4 — Live Hotkeys & Built-in Safety

* **Live hotkeys:** `[o]` Default browser · `[e]` Microsoft Edge · `[f]` Firefox · `[c]` Copy active URL (tunnel if active, else local) · `[l]` Toggle live server logs (`ON`/`OFF`) · `[q]` or `Ctrl+C` Clean shutdown.
* **`RootDir` auto-menu guard:** Running bare `prv` inside `RootDir` automatically opens `-Menu` instead of serving all projects; explicitly targeting `RootDir` is refused.
* **Blocked sensitive roots:** Refuses drive roots (`C:\`, etc.), `%USERPROFILE%`, `Desktop`, `Documents`, `Downloads` (including redirected Windows special folders), `SystemRoot`/`WINDIR`, `ProgramFiles`, and `ProgramFiles(x86)`.
* **Per-project port isolation & busy-port heads-up:** When auto-picking (`-Port 0`), hashes the normalized project path (SHA-256) into a deterministic `127.0.0.1` port in `20000..29999` so separate repos never share Service Workers or browser storage; if that port is occupied, probes up to `256` consecutive ports and prints a notice (check for an open tab).
* **Idle tunnel auto-shutdown:** Automatically stops public tunnels after `30` minutes with no server requests or hotkey presses (`-Timeout 0` disables it).
* **Atomic teardown:** Assigns server and `cloudflared` child processes to a Win32 Job Object (`JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`), terminating the entire process tree (including `wrangler`/`workerd`/`node` children) on `[q]`, `Ctrl+C`, timeout, or terminal close—with `taskkill.exe /PID <id> /T /F` as fallback.

---

<details>
<summary>Traps & Notes (Python Store stub, npm scripts, .dev.vars & Quake Mode QR sizing)</summary>

* **Windows Store `python.exe` stub:** Windows ships a 0-byte Store alias on `PATH` that prints no Python version. `prv` probes `--version` and skips it automatically—install real Python via `winget install -e --id Python.Python.3.12` (or disable the alias under **Settings → Apps → Advanced app settings → App execution aliases**).
* **`--allow-scripts=esbuild,workerd` & `cf` 1.0 notice:** Modern npm blocks post-install lifecycle scripts by default, which breaks `wrangler`'s native Windows binaries unless `--allow-scripts=esbuild,workerd` is passed. If Wrangler prints a `cf` 1.0 CLI notice, keep using `wrangler pages dev` for existing Pages projects.
* **`.dev.vars` & `.wrangler` hygiene:** Keep local throwaway bindings/secrets in a gitignored `.dev.vars` file and include `.wrangler` in `.gitignore`. `prv`'s static HTTP server blocks all dotfiles except `.well-known` (while [`ctx.ps1`/`xdf.ps1`](./ai-workflow.md) block real `.dev.vars` and exempt `.dev.vars.example`).
* **Quake Mode QR sizing:** Windows Terminal's drop-down **Quake Mode** (`Win+~`) opens at 50% screen height by default—see [`configs/terminal/README.md`](../configs/terminal/README.md), where `font.size: 14` + `cellHeight: "1.2"` is tuned so `prv`'s 18–20 row QR + hotkeys fit without manual `Ctrl+-` zooming.
* **Stale Service Worker on a shared `-Port`:** Explicit `-Port <N>` reuses the same browser origin across repos, so a previously registered `sw.js` can serve cached files from another project. Open DevTools → **Application → Service Workers** → **Unregister** (and **Storage → Clear site data**) to reset that origin, or omit `-Port` to use isolated per-project ports (`20000..29999`).

</details>
