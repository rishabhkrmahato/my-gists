[← Back to `my-gists` Index](../README.md)

# Retired Ideas Archive

> **Why this exists:** Every entry below used to live in my old monorepo. The ideas were solid—the custom wrappers were overkill. Kept here for perspective, and my mental sanity :)

---

## PowerShell / Root

| Retired Script | What It Tried to Solve | Replaced By |
| :--- | :--- | :--- |
| `rkm-tools.ps1` / `.EXE` *(1,034 lines)* | Central ASCII-art terminal menu that fetched and ran personal scripts from GitHub on keypress | Direct commands on `PATH`, PowerShell `$PROFILE`, and clean repos (`my-gists`) |

---

## Python (`py/`)

| Retired Script | What It Tried to Solve | Replaced By |
| :--- | :--- | :--- |
| `BEST-YOUTUBE-DOWNLOADER.py` *(647 lines)* | Highest-bitrate YouTube downloads skipping `-drc` ("Stable Volume") audio | Native [`yt-dlp` config](./yt-dlp-windows.md) (`-f "bv+ba[format_id!*=-drc]/bv+ba/b"` + `-S "lang,tbr"`) |
| `media-link-launcher.py` *(124 lines)* | GUI to paste stream URLs and spawn separate VLC / MPC-HC / mpv windows 5s apart | Native media player playlists (not worth maintaining a GUI) |
| `generate-offline-explorer-snapshot.py` *(107 lines)* | Offline-browsable HTML index of an external drive or folder tree | **Snap2HTML** — single searchable HTML file instead of 1,000 nested `index.html` files |
| `split-files-binary.py` & `join-files-binary.py` | Split large files for upload limits and reassemble them *(converted every byte into `'01010101'` strings in RAM)* | `7z a -ttar -v10m out.tar <file>` |
| `split-anything-by-size.py` *(119 lines)* | Split any file or folder into fixed MB parts via 7-Zip + Chocolatey admin wrapper | `7z a -ttar -v2000m out.tar <path>` |
| `split-video-by-mins-lossless.py` *(60 lines)* | Cut a long video into N-minute chunks without re-encoding | `ffmpeg -i in.mp4 -c copy -f segment -segment_time 600 out_%03d.mp4` |
| `file-hide-extract.py` *(165 lines)* | Append a hidden payload onto an image while keeping it viewable | Native `copy /b cover.jpg + secret.zip out.jpg` (no `.len` sidecar; keeps filename & ZIP encryption) |
| `get-first-boot-time.py` *(37 lines)* | Check the original Windows OS install date from the Registry | `systeminfo \| findstr /B /C:"Original Install Date"` |
| `list-file-extensions.py` *(101 lines)* | Scan a folder tree and list every unique file extension | `Get-ChildItem -Recurse -File \| Select-Object -ExpandProperty Extension -Unique \| Sort-Object` |
| `text-encrypt-decrypt.py` *(326 lines)* | Symmetric encryption of short text snippets with clipboard copy and loose `.key` files | Battle-tested tools: `age`, `gpg`, or password-encrypted `7z` |
| `real-time-mouse-co-ord.py` *(92 lines)* | Live `(X, Y)` cursor coordinate overlay with copy hotkey | **PowerToys** / **AutoHotkey Window Spy** / **ShareX** |
| `xml-extract-details.py` *(76 lines)* | Regex-extract specific XML tag values into `.txt` *(fragile on attributes/nesting)* | Built-in `xml.etree.ElementTree` or `xq` if ever needed again |
| `ytmusic-multi-search.py` *(159 lines)* | Paste song titles and open delayed YouTube Music search tabs in Chrome | A 3-line PowerShell `foreach` loop if ever needed again |
| `direct browser incognito launcher.txt` *(0 bytes)* | Open pasted URLs straight into a private/incognito window | Native flags: `msedge --inprivate "<URL>"` or `chrome --incognito "<URL>"` |

---

<!-- Template for future entries (.bat / .ps1 / .sh / misc):
| `script-name.ext` *(N lines)* | Problem it tried to solve | Native command / better FOSS app / no longer needed |
-->