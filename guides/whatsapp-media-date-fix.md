[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/whatsapp-media-date-fix.md)

# Fix Broken WhatsApp Media Dates on Android (Termux + ExifTool)

Restore original **EXIF / MP4 metadata dates** and filesystem **`Date Modified`** timestamps across thousands of WhatsApp media files directly on Android—**in place, with zero root, zero Developer Options, no USB copy, and no 50-file app paywalls**.

Works for **Standard (Personal) WhatsApp**, **WhatsApp Business**, and legacy `/sdcard/WhatsApp` folders (including `Sent/`, `Private/`, and weekly Voice Notes subfolders). Every command in this guide is formatted as a **single line** so it is easy to copy-paste into [Termux](https://f-droid.org/packages/com.termux/) on a phone.

---

## Why This Happens (Common Scenarios)

Android's Photo Picker and gallery apps sort media by internal **EXIF / QuickTime `Date Taken`** first, and fall back to filesystem **`Date Modified`** when internal metadata is missing. Because WhatsApp strips EXIF tags from standard photos and videos on send/receive, any operation that resets `Date Modified` dumps years of old media straight to the top of your gallery under today's date:

* **Moving between Personal WhatsApp and WhatsApp Business** (`com.whatsapp` ↔ `com.whatsapp.w4b`) — copying media across separate app package folders counts as a fresh file write on Android.
* **Switching to a new phone** — Android-to-Android transfers, iOS-to-Android migrations, Smart Switch, or Google Drive chat restores often stamp restored files with the transfer date.
* **Copying media to/from a Windows PC over USB (MTP)** — MTP file transfers do not preserve Android filesystem timestamps.
* **Restoring from a ZIP archive, cloud drive, or external SSD / SD card** — extracting or copying without timestamp preservation resets every file's `Date Modified`.
* **Reinstalling WhatsApp or migrating storage paths** — moving files from legacy `/sdcard/WhatsApp/Media` to `/sdcard/Android/media/...`.

Fortunately, WhatsApp embeds the original send/receive date straight into standard filenames (e.g., `IMG-20240815-WA0012.jpg`), so timestamps can be rebuilt cleanly from the filenames themselves.

---

## What Can (and Cannot) Be Fixed

| WhatsApp Folder | Filename Pattern | Fix Method | What Gets Restored |
| :--- | :--- | :--- | :--- |
| **Images** (`Sent/`, `Private/`) | `IMG-YYYYMMDD-WAxxxx.jpg` | [ExifTool](https://exiftool.org/) (metadata read/write CLI) | Internal EXIF dates (`AllDates`) + `Date Modified` |
| **Videos** (`Sent/`, `Private/`) | `VID-YYYYMMDD-WAxxxx.mp4` | `ExifTool` | Internal MP4/QuickTime dates + `Date Modified` |
| **Animated GIFs** & **Video Notes** | `VID-YYYYMMDD-WAxxxx.mp4` | `ExifTool` | Internal MP4/QuickTime dates + `Date Modified` |
| **Audio** (`Sent/`, `Private/`) | `AUD-YYYYMMDD-WAxxxx.opus` / `.mp3` / `.m4a` | [Perl](https://www.perl.org/) (`utime`) | Filesystem `Date Modified` (safe for `.opus`/`.mp3`) |
| **Voice Notes** (`YYYYWW/` subfolders) | `PTT-YYYYMMDD-WAxxxx.opus` / `.m4a` | `Perl` (`utime`) | Filesystem `Date Modified` (safe for `.opus`) |
| **Stickers** | `STK-YYYYMMDD-WAxxxx.webp` | `Perl` (`utime`) | Filesystem `Date Modified` (won't break animated WebP) |
| **Documents** *(WhatsApp-named)* | `DOC-YYYYMMDD-WAxxxx.<ext>` | `Perl` (`utime`) | Filesystem `Date Modified` |
| **Documents** *(camera photos/videos)* | `20240814_173753.jpg`, `IMG_20180406_160542.jpg`, etc. | `ExifTool` | Intact EXIF or filename timestamp + `Date Modified` |
| **Documents** *(original-name PDFs/Office)* | `Notes.pdf`, `Report.docx`, etc. | No WA date | No date in filename *(optional PDF `CreateDate` fallback below)* |
| **Statuses / Profile Photos / WallPaper** | Random hashes / contact IDs | Skipped | No date in filename (statuses auto-expire) |

<details>
<summary>Why this exact stack (Termux + ExifTool + Perl)?</summary>

* **Why not PC over USB (MTP)?** `exiftool.exe` cannot write directly to a Windows `This PC\...\Internal shared storage` MTP path, and copying files back over USB resets `Date Modified` to today again.
* **Why strip `WA...` and append `12:00:00`?** Passing `"-AllDates<Filename"` directly on `IMG-20240815-WA0089.jpg` makes ExifTool misread `0089` as `00:89` and fail on any counter ending in `60`–`99`. Hardcoding `12:00:00` (noon) parses cleanly and avoids off-by-one-day timezone shifts (`UTC-11` to `UTC+11`).
* **Why `Perl` instead of `ExifTool` or a Bash `touch` loop for Audio / Stickers / Docs?** ExifTool cannot write internal metadata to `.opus`, `.mp3`, or Office files, and rewriting animated `.webp` stickers can break them. Meanwhile, a Bash `while`/`touch` loop spawns subprocesses per file and can appear frozen over Android storage. `Perl` is already installed alongside `ExifTool`, filters out images/videos up front via `find`, and updates `Date Modified` in ~1 second without modifying file contents.

</details>

---

## 1. Install Termux & ExifTool

> [!IMPORTANT]
> Install **Termux** from [**F-Droid**](https://f-droid.org/packages/com.termux/) or the official [GitHub Releases](https://github.com/termux/termux-app/releases) (or via [Obtainium](https://github.com/ImranR98/Obtainium), Android FOSS release updater). **Do not use the Google Play Store version**—it is outdated and breaks package updates. See [Termux setup](../configs/termux/README.md) for a 1-tap `PASTE` toolbar for long single-line commands.

1. Grant **All files access** to Termux on Android:  
   **Settings → Apps → Special app access → All files access → Termux → Allow**
2. Open **Termux** and link internal storage (tap **Allow** if prompted):

```bash
termux-setup-storage
```

3. Update packages and install `exiftool` *(press **Enter** if prompted about keeping default config files)*:

```bash
pkg update && pkg upgrade -y && pkg install exiftool -y
```

4. Verify `exiftool` is ready (prints a version number):

```bash
exiftool -ver
```

---

## 2. Set Your WhatsApp Media Path (`BASE`)

Copy and run **only the one line** that matches your WhatsApp app:

### Standard (Personal) WhatsApp
```bash
BASE="/sdcard/Android/media/com.whatsapp/WhatsApp/Media"
```

### WhatsApp Business
```bash
BASE="/sdcard/Android/media/com.whatsapp.w4b/WhatsApp Business/Media"
```

### Legacy Pre-Android 11 Folder *(if applicable)*
```bash
BASE="/sdcard/WhatsApp/Media"
```

Confirm the path is right and view your exact subfolder names (e.g., `WhatsApp Images` vs `WhatsApp Business Images`):

```bash
ls -la "$BASE"
```

> [!NOTE]
> `$BASE` lives only in your current Termux shell session. If you close or restart Termux mid-guide, re-run Step 2 above before running Steps 4–6.

---

## 3. Safety Check on 1 Single Photo

Before touching thousands of files, test on one older photo. First list 5 filenames:

```bash
ls "$BASE"/WhatsApp*Images | head -n 5
```

Pick one filename from that output (e.g., `IMG-20240512-WA0003.jpg`), set `<SUBFOLDER>` (`WhatsApp Images` vs `WhatsApp Business Images`) and `<TEST_FILE>`, and run:

<!-- inputs: SUBFOLDER="Images folder|WhatsApp Images", TEST_FILE="Photo filename|IMG-20240512-WA0003.jpg" -->
```bash
exiftool -overwrite_original_in_place '-AllDates<${filename;s/WA.*//} 12:00:00' '-FileModifyDate<${filename;s/WA.*//} 12:00:00' "$BASE/<SUBFOLDER>/<TEST_FILE>"
```

Check that single file in your file manager—its date should flip immediately from today back to the date in its filename.

---

## 4. Fix Photos, Videos, Animated GIFs & Video Notes (`ExifTool`)

*(Reopened Termux? Re-run Step 2 first so `"$BASE"` is set.)*

### Option A — Fix all visual media in one sweep *(Recommended)*

Recursively scans `"$BASE"` (including `Sent/` and `Private/`), matches only `IMG-YYYYMMDD-WA...` and `VID-YYYYMMDD-WA...` files across Images, Videos, Animated GIFs, and Video Notes, writes both internal EXIF/MP4 dates and `Date Modified`, and automatically skips `.nomedia` and unrelated files:

```bash
exiftool -r -overwrite_original_in_place -progress -if '$filename =~ /^(IMG|VID)-20\d{6}-WA\d+/i' '-AllDates<${filename;s/WA.*//} 12:00:00' '-FileModifyDate<${filename;s/WA.*//} 12:00:00' "$BASE"
```

### Option B — Fix individual folders one by one

*(Swap `WhatsApp ...` to `WhatsApp Business ...` if `ls "$BASE"` showed that naming.)*

**Photos only (`WhatsApp Images`):**
```bash
exiftool -r -overwrite_original_in_place -progress -if '$filename =~ /^IMG-20\d{6}-WA\d+/i' '-AllDates<${filename;s/WA.*//} 12:00:00' '-FileModifyDate<${filename;s/WA.*//} 12:00:00' "$BASE/WhatsApp Images"
```

**Videos only (`WhatsApp Video`):**
```bash
exiftool -r -overwrite_original_in_place -progress -if '$filename =~ /^VID-20\d{6}-WA\d+/i' '-AllDates<${filename;s/WA.*//} 12:00:00' '-FileModifyDate<${filename;s/WA.*//} 12:00:00' "$BASE/WhatsApp Video"
```

**Animated GIFs only (`WhatsApp Animated Gifs` — stored as `VID-*.mp4`):**
```bash
exiftool -r -overwrite_original_in_place -progress -if '$filename =~ /^VID-20\d{6}-WA\d+/i' '-AllDates<${filename;s/WA.*//} 12:00:00' '-FileModifyDate<${filename;s/WA.*//} 12:00:00' "$BASE/WhatsApp Animated Gifs"
```

**Video Notes only (`WhatsApp Video Notes` — if present):**
```bash
exiftool -r -overwrite_original_in_place -progress -if '$filename =~ /^VID-20\d{6}-WA\d+/i' '-AllDates<${filename;s/WA.*//} 12:00:00' '-FileModifyDate<${filename;s/WA.*//} 12:00:00' "$BASE/WhatsApp Video Notes"
```

*(Keep your screen awake until ExifTool prints the summary. Occasional warnings on corrupted or non-standard files are normal—ExifTool safely skips anything it cannot write.)*

---

## 5. Fix Audio, Voice Notes, Stickers & `DOC-` Documents (`Perl`)

Updates filesystem `Date Modified` across **Audio (`AUD-`)**, **Voice Notes (`PTT-`, including weekly `YYYYWW/` subfolders)**, **Stickers (`STK-`)**, and **WhatsApp-named Documents (`DOC-`)** in ~1 second without touching file contents:

```bash
find "$BASE" -type f \( -iname "AUD-20*-WA*" -o -iname "PTT-20*-WA*" -o -iname "STK-20*-WA*" -o -iname "DOC-20*-WA*" \) -print0 | perl -0n -MTime::Local -e 'if (m{/(?:AUD|PTT|STK|DOC)-(20\d\d)(0[1-9]|1[0-2])(0[1-9]|[12]\d|3[01])-WA\d+}i) { my $t = eval { timelocal(0,0,12,$3,$2-1,$1) }; utime($t,$t,$_) && $c++ if defined $t; } END { print "Done! Updated ", ($c||0), " files.\n"; }'
```

---

## 6. Optional — Non-WhatsApp-Named Files in `WhatsApp Documents`

*(Swap `WhatsApp Documents` to `WhatsApp Business Documents` if `ls "$BASE"` showed that naming.)*

Photos and videos sent via WhatsApp's **Document** option keep their original filenames (such as `20240814_173753.jpg`, `IMG20220604134618.jpg`, `IMG_20180406_160542.jpg`, or `PXL_...`) and usually retain original EXIF metadata too.

**1. List all remaining non-`DOC-` files in `WhatsApp Documents`:**
```bash
find "$BASE/WhatsApp Documents" -type f ! -name ".nomedia" ! -iname "DOC-20*-WA*" -printf "%P\n" | sort
```

**2. Fix camera-named photos/videos in `WhatsApp Documents` (using filename date + time down to the exact second):**
```bash
exiftool -r -overwrite_original_in_place -ext jpg -ext jpeg -ext png -ext heic -ext mp4 -ext mov -if '$filename !~ /^DOC-20\d{6}-WA/i and $filename =~ /20\d{6}/' '-AllDates<Filename' '-FileModifyDate<Filename' "$BASE/WhatsApp Documents"
```

*(Prefer restoring strictly from intact internal EXIF `DateTimeOriginal` without rewriting image data? Run `exiftool -r -ext jpg -ext jpeg -ext heic '-FileModifyDate<DateTimeOriginal' "$BASE/WhatsApp Documents"` first, then run the filename command above for any leftovers—this is recommended if any camera files have non-timestamp trailing numbers.)*

**3. Optional — Original-name PDFs (e.g., `Invoice.pdf`):**  
These have no WhatsApp receive date in the filename. If you want PDFs to fall back to the date each **PDF itself was originally created** *(creation date ≠ WhatsApp receive date)*, update only `FileModifyDate` without rewriting the PDFs:

```bash
exiftool -r -ext pdf '-FileModifyDate<CreateDate' "$BASE/WhatsApp Documents"
```

---

## 7. Refresh Android's Photo Picker & Cloud Backup

1. **Verify timestamps** in your file manager — older files should now display their original dates instead of today.
2. **Restart your phone** so Android's `MediaStore` re-indexes the updated dates and pushes old media back to its proper chronological spot in the photo picker.
3. **Run one fresh WhatsApp Backup** (**Settings → Chats → Chat backup → Back up**) so your Google Drive backup permanently stores the embedded EXIF/MP4 dates going forward.

---

<details>
<summary>Troubleshooting (stale Photo Picker, permissions, frozen command & 0 files updated)</summary>

* **Photo Picker still shows old files at today's date after rebooting:**  
  Android's `MediaStore` occasionally caches stale timestamps. Force-stop WhatsApp / WhatsApp Business in **App Info**, use a file manager to rename `WhatsApp Images` to `WhatsApp Images_temp`, wait 5 seconds, rename it straight back to `WhatsApp Images`, and reboot once.
* **`Permission denied` accessing `/sdcard/Android/media/...`:**  
  Confirm **Settings → Apps → Special app access → All files access → Termux** is enabled, and make sure you ran `termux-setup-storage`.
* **Termux shows a blank line / seems frozen on a command:**  
  Press `Ctrl + C` to cancel. Always use the `find ... | perl ...` one-liner in Step 5 instead of a Bash `while`/`touch` loop so Termux skips already-fixed images/videos and completes in seconds.
* **`0 image files updated` in ExifTool:**  
  Re-run `ls "$BASE"`—some fresh WhatsApp Business installs name subfolders `WhatsApp Business Images` instead of `WhatsApp Images`. Running Option A in Step 4 directly against `"$BASE"` avoids folder-name mismatches.

</details>

---

## Nerd Corner: Wait—What About "Date Created" & File Originality?

> **Q:** *If I shoot a video on Nov 1 and share it on WhatsApp on Nov 8, WhatsApp stamps `20261108` in the filename. Did running these commands overwrite my original Nov 1 "Date Created"—and does WhatsApp ever preserve file originality?*

Short answer: **No original metadata was harmed**, because WhatsApp already wiped it the moment the file was sent.

* **Normal photo & video sends destroy originality immediately:** Your true original stays untouched in `DCIM/Camera` with its Nov 1 metadata. WhatsApp creates a recompressed copy in `WhatsApp Video/Sent` (and on the receiver's phone), strips all EXIF/QuickTime tags (camera model, GPS, original Date Taken), and names it with the **share date** (`VID-20261108-WAxxxx.mp4`). Even toggling **HD** still recompresses and strips EXIF.
* **Sending as a "Document" is the only lossless loophole:** That transfers the raw file byte-for-byte with its original filename, full quality, and intact EXIF `DateTimeOriginal`—which is why raw camera photos (like `IMG_20180406_160542.jpg`) sometimes show up inside `WhatsApp Documents`.
* **Nothing original got overwritten:** Standard `IMG-`/`VID-` WhatsApp copies had no Nov 1 `Date Created` left to lose. Writing EXIF and `Date Modified` from the filename restores them to the exact day they were exchanged in chat (Nov 8), without ever touching `DCIM/Camera`.
* **Android ignores filesystem "Date Created" anyway:** Android's shared storage (`FUSE`/`sdcardfs`) doesn't reliably preserve file birth time across moves or restores. Galleries and Photo Pickers sort strictly by **internal EXIF/QuickTime `Date Taken`** first, and **`Date Modified`** second.

Now that real EXIF/MP4 dates are baked inside the files themselves, future phone upgrades and restores won't dump years of memories onto a single day again.