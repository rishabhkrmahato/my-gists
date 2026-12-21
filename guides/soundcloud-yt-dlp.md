[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/soundcloud-yt-dlp.md)

# SoundCloud Audio Downloads with `yt-dlp` (Windows & Termux)

A zero-wrapper, single-command approach for grabbing SoundCloud tracks, sets, and playlists with embedded cover art and tags—working identically on **Windows PowerShell** and **Android Termux**.

---

## Prerequisites

* [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) installed — see [`yt-dlp` on Windows](./yt-dlp-windows.md) or [`yt-dlp` on Termux](./yt-dlp-termux.md).
* **[`ffmpeg`](https://ffmpeg.org/) on `PATH`** — required for `--embed-thumbnail` and `-x --audio-format m4a`.

---

## Why `--ignore-config` Matters

If you use a global `yt-dlp` config (like the Windows or Termux guides in this repo) that sets `-f "bv+ba..."` or `--merge-output-format mp4`, SoundCloud downloads can fail or try to force an `.mp4` container onto audio-only streams. Passing `--ignore-config` isolates SoundCloud grabs cleanly without editing your main video config.

---

## 1. Core Command (Windows & Termux)

<!-- inputs: SOUNDCLOUD_URL="SoundCloud track or playlist URL" -->
```bash
yt-dlp --ignore-config -f "bestaudio/best" --embed-thumbnail --embed-metadata -o "%(uploader)s - %(title)s.%(ext)s" "<SOUNDCLOUD_URL>"
```

### Useful Additions

* **Force `.m4a` or `.opus` if your player dislikes raw stream containers:**
  <!-- inputs: SOUNDCLOUD_URL="SoundCloud track or playlist URL" -->
  ```bash
  yt-dlp --ignore-config -f "bestaudio/best" -x --audio-format m4a --embed-thumbnail --embed-metadata -o "%(uploader)s - %(title)s.%(ext)s" "<SOUNDCLOUD_URL>"
  ```
* **Save directly to a dedicated Termux Downloads subfolder:** append `-P "~/storage/downloads/SoundCloud"` to the command.

---

## 2. Optional `sccdl` Shell Shortcuts

If you grab tracks often, drop a 5-line function into your shell profile instead of maintaining standalone scripts.

### Windows PowerShell (`$PROFILE`)

```powershell
function sccdl {
    param([Parameter(Mandatory)][string]$Url)
    yt-dlp --ignore-config -f "bestaudio/best" --embed-thumbnail --embed-metadata `
        -o "%(uploader)s - %(title)s.%(ext)s" $Url
}
```

### Android Termux (`~/.bashrc`)

```bash
sccdl() {
    [ -z "$1" ] && { echo "Usage: sccdl <SOUNDCLOUD_URL>"; return 1; }
    yt-dlp --ignore-config -f "bestaudio/best" --embed-thumbnail --embed-metadata \
        -P "~/storage/downloads/SoundCloud" -o "%(uploader)s - %(title)s.%(ext)s" "$1"
}
```

Usage after reloading your shell: `sccdl "<SOUNDCLOUD_URL>"`.

<details>
<summary>First time editing a shell profile? (PowerShell $PROFILE & Termux ~/.bashrc)</summary>

* **Windows PowerShell:** Create/open `$PROFILE` and allow local scripts once if blocked on startup (see [terminal config](../configs/terminal/README.md) for a sample profile):
  <!-- copy: lines -->
  ```powershell
  if (!(Test-Path $PROFILE)) { New-Item -ItemType File -Force -Path $PROFILE | Out-Null }; notepad $PROFILE
  Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
  ```
* **Termux:** Open `~/.bashrc` with `nano ~/.bashrc`, save (`Ctrl+O`, `Enter`, `Ctrl+X`), then reload:
  ```bash
  source ~/.bashrc
  ```

</details>
