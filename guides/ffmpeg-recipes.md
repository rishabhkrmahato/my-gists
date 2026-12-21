[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/ffmpeg-recipes.md)

# Practical `ffmpeg` Recipes (Windows & Termux)

Copy-paste `ffmpeg` recipes for compressing voice/call recordings, splitting long videos without re-encoding, and generating thumbnail contact sheets.

**Prerequisite:** [`ffmpeg`](https://ffmpeg.org/) on `PATH` (`winget install --id Gyan.FFmpeg -e` via [WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget/) on Windows—**close and reopen your terminal** afterward—or `pkg install ffmpeg -y` in [Termux](https://f-droid.org/packages/com.termux/); see [Termux setup](../configs/termux/README.md)).

> [!TIP]
> `cd` into your media folder before running these commands (or type `ffmpeg ... -i ` and drag-and-drop a file straight into the terminal window).

---

## 1. Speech / Call Recording Compression (Opus 16 kbps Mono)

Shrinks multi-megabyte `.m4a`/`.wav`/`.mp3` call recordings and voice memos down to ~120 KB/minute while keeping speech crisp via Opus's `voip` tuning.

### Single File

<!-- inputs: IN_FILE="Input audio|in.m4a", OUT_FILE="Output Opus|out.opus" -->
```bash
ffmpeg -hide_banner -loglevel error -i "<IN_FILE>" -ac 1 -c:a libopus -b:a 16k -application voip "<OUT_FILE>"
```

### Batch Convert Current Folder → `compressed/`

**Windows PowerShell:**
```powershell
New-Item -ItemType Directory -Path ".\compressed" -Force | Out-Null
Get-ChildItem -File | Where-Object { $_.Extension -match '^\.(m4a|mp3|wav|aac|flac|ogg|amr)$' } | ForEach-Object { ffmpeg -hide_banner -loglevel error -n -i $_.FullName -ac 1 -c:a libopus -b:a 16k -application voip ".\compressed\$($_.BaseName).opus" }
```

**Termux / Bash:**
```bash
mkdir -p ./compressed && shopt -s nullglob nocaseglob && for f in *.m4a *.mp3 *.wav *.aac *.flac *.ogg *.amr; do ffmpeg -hide_banner -loglevel error -n -i "$f" -ac 1 -c:a libopus -b:a 16k -application voip "./compressed/${f%.*}.opus"; done
```

*(Note: `-n` skips files that already exist in `compressed/`.)*

---

## 2. Lossless Video Splitting by Duration

Split a long recording into fixed-length chunks (e.g., 20-minute parts) at near-disk-copy speed with zero quality loss:

<!-- inputs: IN_VIDEO="Input video|input.mp4", DURATION="Segment duration (HH:MM:SS)|00:20:00", OUT_PATTERN="Output pattern|part_%03d.mp4" -->
```bash
ffmpeg -hide_banner -i "<IN_VIDEO>" -c copy -map 0 -f segment -segment_time <DURATION> -reset_timestamps 1 -segment_start_number 1 "<OUT_PATTERN>"
```

* **Keyframe snapping:** Stream copy (`-c copy`) cuts strictly on keyframes, so split points can drift by a few seconds.
* **Need frame-accurate cuts?** Replace `-c copy` with a fast re-encode: `-c:v libx264 -crf 18 -c:a aac -b:a 192k`.

---

## 3. Video Thumbnail Contact Sheet

Generate a quick overview grid — e.g., 1 frame every 30 seconds arranged in a 4×4 sheet:

<!-- inputs: IN_VIDEO="Input video|input.mp4", INTERVAL_SEC="Seconds per frame|30", GRID="Grid (cols x rows)|4x4", OUT_IMAGE="Output image|contact-sheet.jpg" -->
```bash
ffmpeg -hide_banner -i "<IN_VIDEO>" -vf "fps=1/<INTERVAL_SEC>,scale=320:-1,tile=<GRID>" -frames:v 1 "<OUT_IMAGE>"
```

* **Tuning for video length:** For a 2-hour movie (~7200s) in a 5×5 sheet (25 tiles), set `fps=1/288` (`7200 / 25`) and `tile=5x5`.
* **Odd-height / codec warnings:** If a scaled frame triggers an odd-dimension warning, use `scale=320:-2` to force an even height.
