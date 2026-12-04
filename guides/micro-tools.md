[← Back to my-gists Index](../README.md)

# Micro-Tools Handbook

Native CLI one-liners and lightweight FOSS utilities that replace bloated one-off scripts.

## Contents

1. [Files & Archives](#files--archives)
2. [Media & Video](#media--video)
3. [Windows & CLI](#windows--cli)
4. [Security](#security)

---

## Files & Archives

### Split & join large files (7-Zip)
Split any file or folder into fixed-size TAR volumes (10 MB or 2 GB chunks) and extract with 7-Zip to reassemble.
```cmd
7z a -ttar -v10m out.tar <file>
7z a -ttar -v2000m out.tar <path>
```

### Offline drive/folder HTML snapshot
Use **Snap2HTML** to generate a single searchable HTML snapshot of an external drive or folder tree.

### List unique file extensions in a folder tree (PowerShell)
Scan a directory tree recursively and return sorted unique file extensions.
```powershell
Get-ChildItem -Recurse -File | Select-Object -ExpandProperty Extension -Unique | Sort-Object
```

---

## Media & Video

### Split video into lossless chunks (FFmpeg)
Cut a long video into fixed-duration segments (600 seconds = 10 minutes) with zero re-encoding.
```bash
ffmpeg -i in.mp4 -c copy -f segment -segment_time 600 out_%03d.mp4
```

---

## Windows & CLI

### Check original Windows OS install date
Query the initial Windows installation timestamp straight from `systeminfo`.
```cmd
systeminfo | findstr /B /C:"Original Install Date"
```

### Open URL directly in Incognito / InPrivate
Launch a URL straight into a private browser session from the terminal or Run dialog.
```cmd
msedge --inprivate "<URL>"
chrome --incognito "<URL>"
```

### Live cursor `(X, Y)` coordinates
Use **PowerToys**, **AutoHotkey Window Spy**, or **ShareX** for instant on-screen cursor coordinate readouts.

---

## Security

### Quick text or file encryption
Skip fragile custom scripts and use battle-tested encryption via **`age`**, **`gpg`**, or header-encrypted **`7z`** archives.
```cmd
7z a -p -mhe=on secret.7z <file>
```
