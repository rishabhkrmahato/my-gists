[← Back to `my-gists` Index](../../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=one-offs/bookmark-merger/README.md)

# Browser Bookmark Merger & Cleaner (v4.0)

A lightweight, single-file, zero-dependency browser utility ([`bookmark-merger.html`](./bookmark-merger.html)) that cleans, deduplicates, and merges 1 or 2 Netscape bookmark HTML exports into a single standard bookmark file (`output.html`).

> **Direct Download:** Right-click → **Save link as...** on [bookmark-merger.html](https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/one-offs/bookmark-merger/bookmark-merger.html), then double-click the saved file to run locally. Or grab it in PowerShell:
> ```powershell
> Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/rishabhkrmahato/my-gists/main/one-offs/bookmark-merger/bookmark-merger.html" -OutFile "bookmark-merger.html"
> ```

---

## Privacy First

* **100% Client-Side:** Everything runs locally inside your web browser using standard JavaScript (`DOMParser`, `URL`, and `Blob`).
* **Zero Network Requests:** Your bookmarks never leave your computer—no servers, no analytics, and no external scripts.

---

## Features

* **1-or-2 Export Support with Drag-and-Drop:** Clean a single browser export or merge two exports together. Drop `.html`/`.htm` files directly onto either slot or browse manually; empty slots are omitted from the output.
* **Auto-Named Preserved Toolbars:** Automatically detects browser toolbar folders (`Favorites bar` → `bar-edge`, `Bookmarks bar` → `bar-chrome`, fallback `bar-1`/`bar-2`, with automatic `-1`/`-2` disambiguation if both exports match), keeping nested subfolders and bookmarklets intact.
* **Independent Toolbar Controls:** Excluding toolbar links from the main flat pool and sorting inside preserved toolbar folders are controlled by two independent checkboxes (`Exclude toolbar links` on by default; `Sort toolbars` off by default).
* **Flattens & Sorts the Main Pool:** Extracts non-toolbar bookmarks into a flat main list sorted by:
  * **Date Added — Newest First** *(Default)*
  * **Date Added — Oldest First**
  * **Name / Title (A → Z)** *(natural alphabetical sort)*
  * **Name / Title (Z → A)**
  * **Website / Domain (A → Z)** *(grouped by root domain, then by title)*
  * **Original Merge Order** *(File 1 → File 2)*
* **Smart Duplicate Resolution & HTTPS Upgrade:** Compares `ADD_DATE` timestamps to keep either the **oldest copy** *(default)* or **newest copy**, rescues cleaner URLs, custom titles, and favicons (`ICON`), and upgrades `http://` duplicates to `https://` whenever a secure copy exists.
* **Domain-Scoped Tracking & Share Parameter Removal:** Strips global ad/UTM click IDs (`utm_*`, `fbclid`, `gclid`, `msclkid`, `igshid`), X/Twitter `s` & `t`, Google Search omnibox noise, YouTube `si`/`pp`/`feature`, and Spotify `si`—without stripping legitimate `ref`, `si`, `pp`, or `feature` parameters on unrelated sites.
* **Canonical URL Deduplication:** Normalizes `http://` vs `https://`, `www.` vs non-`www.`, trailing slashes, and query parameter ordering during duplicate matching.
* **Built-in Audit Summary & Input Guards:** Shows exact counts before download, invalidates stale results whenever options or files change, and warns if no `<A HREF="...">` bookmarks are found.

---

## How to Use

1. **Export Your Bookmarks:**
   * **Edge:** `edge://favorites` (or `Ctrl + Shift + O`) → **`...`** → **Export favorites**.
   * **Chrome:** `chrome://bookmarks` (or `Ctrl + Shift + O`) → **`⋮`** → **Export bookmarks**.
   * **Firefox / Brave / Other:** Open Bookmark Manager → **Export Bookmarks to HTML**.
2. **Run the Merger:**
   * Open the **downloaded** `bookmark-merger.html` file locally in any modern browser *(clicking [`bookmark-merger.html`](./bookmark-merger.html) on GitHub previews HTML source code, while the live online book provides a **Launch Live Tool** button above)*.
   * Drop 1 or 2 exported `.html` files into the slots.
   * Choose your sort order, duplicate rule, and normalization toggles, then click **Merge & Deduplicate Bookmarks**.
3. **Download & Import:**
   * Review the **Audit Summary** and click **Download output.html**.
   * Import `output.html` back into your browser's bookmark manager.

---

## Configuration Options

| Option | Default | Description |
| :--- | :---: | :--- |
| **Sort Main Folder By** | `Date Added — Newest First` | Orders the flattened main bookmark list (and toolbars if *Sort toolbars* is checked). |
| **When Duplicate URLs Found** | `Keep Oldest Copy` | Retains either the earliest *(default)* or latest `ADD_DATE` timestamp when merging duplicates. |
| **Strip tracking parameters** | `ON` | Removes `utm_*`, click IDs, X/Twitter `s`/`t`, Google search telemetry, YouTube `si`/`pp`/`feature`, and Spotify `si`. |
| **Treat `www.` and non-`www.` as identical** | `ON` | Matches `www.site.com` and `site.com` as the same bookmark. |
| **Treat trailing slashes as identical** | `ON` | Matches `site.com/path/` and `site.com/path`. |
| **Treat `http://` and `https://` as duplicates** | `ON` | Deduplicates insecure and secure variants and upgrades surviving links to `https://`. |
| **Exclude toolbar links from main flat folder** | `ON` | Prevents bookmarks inside preserved toolbar folders from duplicating in the main flat list. |
| **Sort bookmarks inside preserved toolbar folders** | `OFF` | Sorts items inside preserved toolbar folders using the selected sort order. |

---

## Compatibility

The generated `output.html` follows the standard `NETSCAPE-Bookmark-file-1` specification and can be imported into **Google Chrome**, **Microsoft Edge**, **Brave**, **Mozilla Firefox**, **Safari**, and most bookmark managers. Need a plain `.txt` or Excel-safe `.csv` export instead of merged HTML? See [Bookmarks HTML to TXT & CSV](../../guides/bookmarks-to-txt-csv.md).
