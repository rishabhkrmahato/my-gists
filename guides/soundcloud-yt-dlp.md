[← Back to `my-gists` Index](../README.md)

# SoundCloud Audio Downloads with `yt-dlp` (Windows & Termux)

A zero-wrapper, single-command approach for grabbing SoundCloud tracks, sets, and playlists with embedded cover art and tags—working identically on **Windows PowerShell** and **Android Termux**.

---

## Why `--ignore-config` Matters

If you use a global `yt-dlp` config (like the Windows or Termux guides in this repo) that sets `-f "bv+ba..."` or `--merge-output-format mp4`, SoundCloud downloads can fail or try to force an `.mp4` container onto audio-only streams. Passing `--ignore-config` isolates SoundCloud grabs cleanly without editing your main video config.

---

## 1. Core Command (Windows & Termux)

```bash
yt-dlp --ignore-config -f "bestaudio/best" --embed-thumbnail --embed-metadata -o "%(uploader)s - %(title)s.%(ext)s" "<SOUNDCLOUD_URL>"
```

### Useful Additions

* **Force `.m4a` or `.opus` if your player dislikes raw stream containers:**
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
