[← Back to `my-gists` Index](../../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=one-offs/youtube-playlist-helper/README.md)

# YouTube Playlist Helper Generator

A single-file, zero-dependency generator ([`youtube-playlist-helper.html`](./youtube-playlist-helper.html)) that converts any YouTube CSV export (including headerless and UTF-8 BOM files) into a standalone, mobile-first sequential player page.

> **Direct Download:** Right-click → **Save link as...** on [youtube-playlist-helper.html](https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/one-offs/youtube-playlist-helper/youtube-playlist-helper.html), then double-click the saved file in your browser. Or grab it in PowerShell:
> ```powershell
> Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/one-offs/youtube-playlist-helper/youtube-playlist-helper.html" -OutFile "youtube-playlist-helper.html"
> ```

---

## Privacy First

* **100% Local Processing:** Your CSV is parsed entirely in browser memory—nothing is uploaded to any server.
* **Standalone Output:** The downloaded `<slug>-playlist-helper.html` file works offline/locally and stores only the selected video titles and YouTube URLs. *(When opened online, the return placard optionally loads public `i.ytimg.com` thumbnails for the last/next video.)*

---

## Features

* **Flexible CSV Ingestion:** Strips UTF-8 BOMs automatically, supports quoted/multiline CSV cells, and auto-detects headerless CSV files (synthesizing `Column 1..N` headers when row 1 already contains YouTube links).
* **Broad YouTube URL Support:** Recognizes `youtube.com`, `www.youtube.com`, `m.youtube.com`, `music.youtube.com`, `youtu.be`, and `www.youtu.be`, including `/watch?v=`, `/shorts/`, `/embed/`, and `/live/` paths.
* **Editable Playlist Name & Per-Playlist Progress:** Pre-fills the playlist title from your CSV filename stem, uses it for the page title and `<slug>-playlist-helper.html` download name, and hashes the playlist (`FNV-1a`) into an isolated `localStorage` key so multiple generated playlists never overwrite each other's progress.
* **Mobile-First Sequential Player + Return Placard:**
  * Sticky top bar with live progress bar and tap-to-jump video selector.
  * **Open** launches the current video in a new tab/app and advances progress; **Next** / **Undo last advance** let you step manually.
  * Returning to the player tab after opening a video displays a one-shot **Ready for the next one** placard with thumbnail preview and a persistent **Last opened** pill (preserved across mobile tab discards).
* **AMOLED Dark + Light Mode:** Pure `#000000` AMOLED dark palette with automatic `@media (prefers-color-scheme: light)` support.

---

## How to Use

1. Open the **downloaded** `youtube-playlist-helper.html` file locally in any desktop or mobile browser *(clicking [`youtube-playlist-helper.html`](./youtube-playlist-helper.html) on GitHub previews HTML source code, while the live online book provides a **Launch Live Tool** button above)*.
2. Drop a `.csv` file onto the drop zone (or tap to browse).
3. Adjust the **Playlist name**, **Title column**, and **YouTube URL column** if needed, then click **Generate HTML**.
4. Click **Open page** to test immediately or **Download HTML** to save `<slug>-playlist-helper.html` for your phone or desktop.

<details>
<summary>Sample CSV format</summary>

```csv
Title,URL
Intro to Systems,https://www.youtube.com/watch?v=dQw4w9WgXcQ
Quick Short,https://youtube.com/shorts/abcdefghijk
```

Headerless CSVs (synthesizing `Column 1..N`) and UTF-8 BOM exports (common from Excel) are auto-detected.

</details>
