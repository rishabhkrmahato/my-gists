[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/bookmarks-to-txt-csv.md)

# Browser Bookmarks HTML to `.txt` & `.csv` on Windows

A **zero-dependency** [Python 3](https://www.python.org/downloads/windows/) script that converts exported browser bookmarks (`bookmarks.html`) into a clean `.txt` list and an Excel-ready `.csv` spreadsheet—preserving **folder paths** and **date added**.

Works with **Chrome, Edge, Firefox, Brave, Vivaldi, Opera, and Safari** (any Netscape Bookmark HTML export).

> **Direct script file:** [`scripts/bookmarks-to-txt-csv.py`](../scripts/bookmarks-to-txt-csv.py)  
> **Need to merge/dedupe exports first?** Use the browser-based [Bookmark Merger](../one-offs/bookmark-merger/README.md).

---

## 1. Check Python on Windows

Open **Windows Terminal** (or **PowerShell**) and check if Python 3 is installed:

```powershell
py --version
```

If Python is not installed yet:
* **Fastest:** Run `python` in PowerShell to open the official Microsoft Store Python 3 installer, **or**
* **Via [winget](https://learn.microsoft.com/en-us/windows/package-manager/winget/) / official installer:** Run `winget search --id Python.Python.3` and install the exact latest ID shown (for example, `winget install --id Python.Python.3.13 -e`—replace `3.x` with the real version ID), or download the official installer, then close and reopen your terminal.

*(No `pip install` needed — the script uses Python's built-in standard library only. On macOS/Linux, run `python3 bookmarks-to-txt-csv.py ...`.)*

---

## 2. Export Your Bookmarks as HTML

* **Chrome / Edge / Brave:** Open Bookmarks Manager (`Ctrl+Shift+O`) → `⋮` / `...` menu → **Export bookmarks**.
* **Firefox:** Open Library (`Ctrl+Shift+O`) → **Import and Backup** → **Export Bookmarks to HTML...**.

---

## 3. Download & Run the Script

Download [`scripts/bookmarks-to-txt-csv.py`](../scripts/bookmarks-to-txt-csv.py) (click **Raw** → `Ctrl+S`), or pull it directly in PowerShell:

```powershell
Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/scripts/bookmarks-to-txt-csv.py" -OutFile "bookmarks-to-txt-csv.py"
```

### Option A — Pass the file directly
<!-- inputs: HTML_PATH="Path to bookmarks.html|C:\Users\You\Downloads\bookmarks.html" -->
```powershell
py bookmarks-to-txt-csv.py "<HTML_PATH>"
```

### Option B — Interactive prompt (supports drag & drop)
```powershell
py bookmarks-to-txt-csv.py
```
When prompted, drag and drop your exported `.html` file straight into the terminal window and press **Enter**.

---

## 4. Output Files

Both files are saved right next to your input `.html` file using the same base name:

| Output | Format | Notes |
| :--- | :--- | :--- |
| `<name>.txt` | `[Folder / Subfolder] Title - <URL>` | One bookmark per line; easy to search with `Ctrl+F` or `Select-String`. |
| `<name>.csv` | `Folder, Title, URL, Date Added` | Saved as `UTF-8-SIG` (with BOM) so Microsoft Excel opens Unicode & emojis without garbled characters. |

---

<details>
<summary>Troubleshooting</summary>

* **`py` is not recognized:** Try `python bookmarks-to-txt-csv.py` instead, or reopen your terminal after installing Python.
* **`PermissionError` when saving:** Close the existing `.csv` file in Excel before rerunning the script.
* **Windows Store opens instead of Python:** Go to **Settings → Apps → Advanced app settings → App execution aliases** and disable the `python.exe` / `python3.exe` Microsoft Store aliases if you installed Python via `winget` or python.org.

</details>