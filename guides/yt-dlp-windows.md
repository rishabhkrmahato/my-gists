[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/yt-dlp-windows.md)

# Best Quality `yt-dlp` on Windows (Highest Bitrate + Non-DRC Audio)

A zero-script, native [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) setup for Windows (Android sibling: [`yt-dlp` on Termux](./yt-dlp-termux.md)). Once configured, simply run `yt-dlp "<URL>"` and it automatically grabs the **original-language, highest-bitrate (`tbr`) video + highest-bitrate non-DRC audio** (skipping YouTube's "Stable Volume" `-drc` compressed tracks and AI auto-dubs) and merges them into `.mp4`.

---

## 1. Install [`yt-dlp`](https://github.com/yt-dlp/yt-dlp), [`FFmpeg`](https://ffmpeg.org/), and [`Deno`](https://deno.com/)

Open **Windows Terminal** (or **PowerShell**) and pick **one** option:

### Option A — Standard Windows via [WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget/) *(recommended, no Python required)*
*(Installs `yt-dlp` with [`yt-dlp-ejs`](https://github.com/yt-dlp/ejs) (YouTube JS challenge solver), `Gyan.FFmpeg` properly exposed on `PATH`, and `Deno`.)*
```powershell
winget install --id yt-dlp.yt-dlp -e
winget install --id Gyan.FFmpeg -e
winget install --id DenoLand.Deno -e
```

### Option B — Python `pip`
*(Requires [**Python 3**](https://www.python.org/) already installed on `PATH`.)*
```powershell
pip install -U "yt-dlp[default]"
winget install --id Gyan.FFmpeg -e
winget install --id DenoLand.Deno -e
```

> [!IMPORTANT]
> **Close and reopen your terminal** after installing so Windows loads the updated `PATH`.

> [!NOTE]
> **Why `Gyan.FFmpeg` and `Deno`?**
> * **`Gyan.FFmpeg`** cleanly registers `ffmpeg` and `ffprobe` on Windows `PATH` so `yt-dlp` always merges video + audio automatically (unlike `yt-dlp.FFmpeg`, which can miss `PATH` links).
> * **`Deno`** pairs with `yt-dlp-ejs` to solve YouTube's JS challenges so full-quality 1080p/4K/HDR and high-bitrate streams aren't withheld.

---

## 2. Create the Permanent Config (`%APPDATA%\yt-dlp\config.txt`)

Run this in PowerShell to create `C:\Users\<You>\AppData\Roaming\yt-dlp\config.txt`:

```powershell
New-Item -ItemType Directory -Path "$env:APPDATA\yt-dlp" -Force | Out-Null
@'
-f "bv+ba[format_id!*=-drc]/bv+ba/b"
-S "lang,tbr"
--merge-output-format mp4
# Uncomment below to always save to Downloads instead of the current folder:
# -P "~/Downloads"
'@ | Set-Content -Path "$env:APPDATA\yt-dlp\config.txt" -Encoding Ascii
```

### What each flag does

| Flag | Purpose |
| :--- | :--- |
| `-f "bv+ba[format_id!*=-drc]/bv+ba/b"` | Picks video-only (`bv`) + best audio excluding any `-drc` format ID (including multi-language variants like `251-drc-0`), with clean fallbacks if none exist. |
| `-S "lang,tbr"` | Keeps the original audio language first (preventing AI auto-dubbed tracks from winning on bitrate), then sorts by highest total bitrate (`tbr`). |
| `--merge-output-format mp4` | Merges streams into `.mp4` via `FFmpeg`. |
| `# -P "~/Downloads"` | Optional. Uncomment to always save to your `Downloads` folder instead of the current directory. |

*(Filename format `Video Title [VideoID].ext` is already `yt-dlp`'s built-in default, so no `-o` flag is needed.)*

To edit this file later: `notepad "$env:APPDATA\yt-dlp\config.txt"`.

> [!TIP]
> **Two quick tweaks if you need them:**
> * **Missing audio in Windows Media Player / Photos / video editors?** Highest `tbr` on YouTube often selects **VP9/AV1 + Opus**. [VLC](https://www.videolan.org/vlc/), [mpv](https://mpv.io/), and browsers play Opus-in-MP4 fine, but stock Windows players often mute Opus inside `.mp4`. Change `mp4` to `mkv` in `config.txt` if you run into this.
> * **Prefer highest resolution over raw bitrate?** Pure `tbr` can occasionally pick a higher-bitrate 1080p stream over a more efficient 1440p/4K AV1 stream. Change `-S "lang,tbr"` to `-S "lang,res,tbr"` to prioritize resolution first.

---

## 3. Verify It Works

1. **Confirm all three binaries are on `PATH`:**
   ```powershell
   where.exe yt-dlp ffmpeg deno
   ```
   Each command should return a valid path with no "Could not find files" errors.

2. **Confirm `config.txt` and `Deno` are detected:**
   ```powershell
   yt-dlp --verbose
   ```
   Check the top lines for `[debug] User config "...\yt-dlp\config.txt"` and `[debug] JS runtimes: deno-...` *(ignore the expected `ERROR: You must provide at least one URL.` at the end)*.

3. **Test stream selection without downloading:**
   <!-- inputs: URL="Video or Playlist URL" -->
   <!-- copy: lines -->
   ```powershell
   yt-dlp --simulate --no-playlist "<URL>"
   yt-dlp -F --no-playlist "<URL>"
   ```
   Cross-check the chosen format IDs (`--simulate`) against the full format table (`-F`) to confirm `-drc` and auto-dubbed tracks were skipped.

---

## 4. Daily Usage & Updates

<!-- inputs: URL="Video or Playlist URL" -->
<!-- copy: lines -->
```powershell
# Download a video or playlist
yt-dlp "<URL>"

# Download only the current video from a &list= link
yt-dlp --no-playlist "<URL>"

# Temporarily bypass config.txt
yt-dlp --ignore-config "<URL>"
```

*(Using `--ignore-config` for audio-only grabs? See [SoundCloud Audio Downloads](./soundcloud-yt-dlp.md).)*

* **Update via `winget`:**
  ```powershell
  winget upgrade --id yt-dlp.yt-dlp -e
  winget upgrade --id Gyan.FFmpeg -e
  winget upgrade --id DenoLand.Deno -e
  ```
* **Update via `pip`:**
  ```powershell
  pip install -U "yt-dlp[default]"
  winget upgrade --id Gyan.FFmpeg -e
  winget upgrade --id DenoLand.Deno -e
  ```

---

<details>
<summary>Troubleshooting (cluttered PC, duplicate PATH entries, conflicting configs & missing winget)</summary>

If `yt-dlp --verbose` shows an outdated version, missing `deno`, ignores `config.txt`, or downloads separate video/audio files:

1. **Downloads two separate files (`ffmpeg is not installed` warning)?**
   Run `winget install --id Gyan.FFmpeg -e`, **close and reopen your terminal**, and confirm `where.exe ffmpeg` prints a valid path.
2. **Duplicate binaries hijacking `PATH`:**
   Run `where.exe yt-dlp ffmpeg deno`. Windows always executes the **first** path listed for each command. If an old copy (from `pip`, [Scoop](https://scoop.sh/) or [Chocolatey](https://chocolatey.org/), or a manual folder) sits above WinGet's link, uninstall or delete the older copy.
3. **Conflicting config files:**
   Inspect the top of `yt-dlp --verbose` for any unexpected `Portable config`, `Home config`, or older `User config` (such as `yt-dlp.conf` or an extensionless `%APPDATA%\yt-dlp\config`) and remove it.
4. **`winget` not recognized on Windows 10?**
   Install or update [**App Installer**](https://apps.microsoft.com/detail/9nblggh4nns1) from the Microsoft Store, reopen your terminal, and rerun Step 1.

</details>