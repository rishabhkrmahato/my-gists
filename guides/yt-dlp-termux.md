[← Back to `my-gists` Index](../README.md)

# Best Quality `yt-dlp` on Termux (Highest Bitrate + Non-DRC Audio)

A zero-script, native `yt-dlp` setup for Android using Termux. Once configured, running `yt-dlp "<URL>"` automatically grabs the **original-language, highest-bitrate (`tbr`) video + highest-bitrate non-DRC audio** (skipping YouTube's "Stable Volume" `-drc` compressed tracks and AI auto-dubs), merges them into `.mp4`, and saves straight to your phone's `Downloads` folder.

---

## 1. Prerequisites & Install

> [!IMPORTANT]
> Install **Termux** from [**F-Droid**](https://f-droid.org/packages/com.termux/) or official [GitHub Releases](https://github.com/termux/termux-app/releases). Do not use the Google Play Store build—it is outdated and breaks `pkg` updates.

1. Grant storage access so Termux can write to `~/storage/downloads`:
   ```bash
   termux-setup-storage
   ```
2. Update packages *(press **Enter** if prompted about keeping default config files)* and install Python, FFmpeg, Deno, and `yt-dlp[default]`:
   ```bash
   pkg update && pkg upgrade -y
   pkg install python ffmpeg deno -y
   pip install -U "yt-dlp[default]"
   ```

> [!NOTE]
> `yt-dlp[default]` bundles `yt-dlp-ejs`, and `deno` solves YouTube's JS challenges so full-quality 1080p/4K/HDR and high-bitrate streams aren't withheld. On older 32-bit `arm`/`armv8l` devices where `deno` is unavailable, install `nodejs-lts` (`pkg install nodejs-lts -y`) instead and add `--js-runtimes node` to your config file below.

---

## 2. Create the Permanent Config (`~/.config/yt-dlp/config`)

```bash
mkdir -p ~/.config/yt-dlp && cat <<'EOF' > ~/.config/yt-dlp/config
-f "bv+ba[format_id!*=-drc]/bv+ba/b"
-S "lang,tbr"
--merge-output-format mp4
-P "~/storage/downloads"
EOF
```

### What each flag does

| Flag | Purpose |
| :--- | :--- |
| `-f "bv+ba[format_id!*=-drc]/bv+ba/b"` | Selects best video-only + best audio excluding any `-drc` compressed track, with clean fallbacks. |
| `-S "lang,tbr"` | Keeps the original audio language first (avoiding AI auto-dubs), then picks highest total bitrate (`tbr`). |
| `--merge-output-format mp4` | Merges streams into `.mp4` via `ffmpeg`. |
| `-P "~/storage/downloads"` | Saves finished files directly into Android's `Downloads` folder. |

> [!TIP]
> **Playback tip:** Highest `tbr` on YouTube often picks VP9/AV1 + Opus. Players like VLC, mpv, and Next Player handle Opus-in-MP4 cleanly; if a stock gallery app or editor mutes audio, change `mp4` to `mkv` in `~/.config/yt-dlp/config`.

---

## 3. Verify It Works

1. **Check config path and JS runtime detection:**
   ```bash
   yt-dlp --verbose
   ```
   Look at the top lines for `[debug] User config ".../.config/yt-dlp/config"` and `[debug] JS runtimes: deno-...` *(ignore the expected `ERROR: You must provide at least one URL.` at the end)*.

2. **Test format selection without downloading:**
   <!-- inputs: URL="Video or Playlist URL" -->
   ```bash
   yt-dlp --simulate --no-playlist "<URL>"
   ```

---

## 4. Daily Usage & Updates

<!-- inputs: URL="Video or Playlist URL" -->
<!-- copy: lines -->
```bash
# Download a video or playlist
yt-dlp "<URL>"

# Download only one video from a &list= link
yt-dlp --no-playlist "<URL>"

# Bypass your config temporarily
yt-dlp --ignore-config "<URL>"
```
* **Update `yt-dlp` and Termux packages:**
  ```bash
  pip install -U "yt-dlp[default]" && pkg update && pkg upgrade -y
  ```

---

## 5. Troubleshooting

* **`pkg update` fails with 404 / mirror errors:** Run `termux-change-repo`, pick a different mirror (e.g., Cloudflare or a regional mirror), and rerun `pkg update`.
* **`Permission denied` writing to `~/storage/downloads`:** Re-run `termux-setup-storage` and confirm **Settings → Apps → Termux → Permissions** (and **All files access** if needed) is allowed.
* **Audio missing in Android stock video player:** Switch `--merge-output-format mp4` to `--merge-output-format mkv` or play with VLC / mpv.
