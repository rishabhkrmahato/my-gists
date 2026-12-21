[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/imdb-id-clipboard.md)

# IMDb ID Clipboard Watcher (Windows)

A **zero-dependency** Python utility for bulk [IMDb](https://www.imdb.com/) work. Leave it running in a terminal—whenever you copy any IMDb title or person URL (`imdb.com`, `www.imdb.com`, or `m.imdb.com`), it immediately swaps your clipboard to the clean ID (`tt...` or `nm...`) so you can hit `Ctrl+V` right away.

> **Direct script file:** [`scripts/imdb-id-clipboard.py`](../scripts/imdb-id-clipboard.py)

---

## 1. Prerequisites

Requires **[Python 3](https://www.python.org/downloads/windows/)** on Windows (no `pip install` needed—uses Windows' native clipboard API). Check in PowerShell:

```powershell
py --version
```

If Python is not installed yet, run `python` to open the Microsoft Store installer, use [winget](https://learn.microsoft.com/en-us/windows/package-manager/winget/) (Windows Package Manager: `winget search --id Python.Python.3`), or download the official installer (then close and reopen your terminal). See [Python troubleshooting](./bookmarks-to-txt-csv.md) if `py` isn't recognized.

---

## 2. Download & Run

Download [`scripts/imdb-id-clipboard.py`](../scripts/imdb-id-clipboard.py) or pull it in PowerShell:

```powershell
Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/imdb-id-clipboard.py" -OutFile "imdb-id-clipboard.py"
```

Start watching (choose one mode):

<!-- copy: lines -->
```powershell
# Auto-replace clipboard with the extracted ID
py imdb-id-clipboard.py

# Print IDs to terminal only (leave clipboard untouched)
py imdb-id-clipboard.py --no-copy
```

Press `Ctrl+C` when done.

---

## 3. Example

Copy any IMDb link (such as `imdb.com/title/tt10251286/?ref_=ttep_ep1`), and the terminal logs:

```text
Watching clipboard for IMDb links (auto-copy)... Press Ctrl+C to stop.

[Copied] tt10251286
```

Unrelated copies are ignored silently, and your clipboard is immediately ready to paste `tt10251286`.