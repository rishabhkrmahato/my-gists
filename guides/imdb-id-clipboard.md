[← Back to `my-gists` Index](../README.md)

# IMDb ID Clipboard Watcher (Windows)

A **zero-dependency** Python utility for bulk IMDb work. Leave it running in a terminal—whenever you copy any IMDb title or person URL (`imdb.com`, `www.imdb.com`, or `m.imdb.com`), it immediately swaps your clipboard to the clean ID (`tt...` or `nm...`) so you can hit `Ctrl+V` right away.

> **Direct script file:** [`scripts/imdb-id-clipboard.py`](../scripts/imdb-id-clipboard.py)

---

## 1. Run It

Requires Python 3 on Windows (no `pip install` needed—uses Windows' native clipboard API).

Download [`scripts/imdb-id-clipboard.py`](../scripts/imdb-id-clipboard.py) or pull it in PowerShell:

```powershell
Invoke-WebRequest -Uri "https://www.google.com/search?q=https://raw.githubusercontent.com/rishabhkrmahato/my-gists/refs/heads/main/scripts/imdb-id-clipboard.py" -OutFile "imdb-id-clipboard.py"
```

Start watching:

```powershell
# Auto-replace clipboard with the extracted ID
py imdb-id-clipboard.py

# Print IDs to terminal only (leave clipboard untouched)
py imdb-id-clipboard.py --no-copy
```

Press `Ctrl+C` when done.

---

## 2. Example

Copy any IMDb link (such as `imdb.com/title/tt10251286/?ref_=ttep_ep1`), and the terminal logs:

```text
Watching clipboard for IMDb links (auto-copy)... Press Ctrl+C to stop.

[Copied] tt10251286
```

Unrelated copies are ignored silently, and your clipboard is immediately ready to paste `tt10251286`.