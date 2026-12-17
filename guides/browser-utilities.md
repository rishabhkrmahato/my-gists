[← Back to `my-gists` Index](../README.md)

# Browser Utilities

Lightweight, zero-extension browser helpers: a DevTools console exporter for Netflix watch history, a one-click GitHub Raw URL bookmarklet, and a Reddit gallery/image/GIF download command generator.

---

## 1. Netflix → Simkl Viewing Activity Exporter

Exports your watched Netflix titles into a deduplicated, UTF-8 BOM CSV (`netflix-ratings-seen.csv`) ready for Simkl's CSV importer.

### Steps

1. Open your **Netflix Viewing Activity** page in your browser (`netflix.com/viewingactivity` — select the profile you want to export).
2. Press `F12` (or `Ctrl + Shift + J`) to open the **DevTools Console**. *(Modern Chrome/Edge blocks first-time console pastes—if warned, type `allow pasting` and press **Enter** first.)*
3. Open [`scripts/netflix-simkl-exporter.js`](../scripts/netflix-simkl-exporter.js), click **Copy raw file** (top-right on GitHub), paste it into the Console, and press **Enter**.
4. Wait while the script scrolls and clicks **Show More** until all entries load—`netflix-ratings-seen.csv` downloads automatically.
5. Import the downloaded CSV on Simkl: [https://simkl.com/apps/import/csv/](https://simkl.com/apps/import/csv/).

> [!TIP]
> **If Netflix changes its page markup:** Right-click any title row on Viewing Activity → **Inspect**, copy its updated CSS selector, and update `CONFIG.titleSelector` at the top of `netflix-simkl-exporter.js`.

---

## 2. Copy GitHub Raw URL Bookmarklet

When viewing any file on GitHub (`/blob/...`), clicking this bookmarklet converts the page URL to `raw.githubusercontent.com` (stripping `?query` and `#hash`), copies it to your clipboard, and flashes a 2-second dark toast.

### Setup

Create a new browser bookmark and paste this single line into its **URL** field:

<details>
<summary>How to add a bookmarklet in Chrome / Edge / Brave</summary>

1. Press `Ctrl + Shift + B` to show the **Bookmarks Bar**.
2. Right-click the Bookmarks Bar → **Add page...** (or **Add bookmark...**).
3. Set **Name** to `GitHub Raw`, paste the single line below into **URL**, and click **Save**.

</details>

```javascript
javascript:(()=>{const toast=m=>{const d=document.createElement('div');d.textContent=m;Object.assign(d.style,{position:'fixed',bottom:'20px',right:'20px',zIndex:999999,background:'#0f172a',color:'#f8fafc',padding:'10px 14px',borderRadius:'8px',font:'13px/1.4 system-ui,sans-serif',boxShadow:'0 6px 20px rgba(0,0,0,.4)'});document.body.appendChild(d);setTimeout(()=>d.remove(),2000);};if(location.hostname!=='github.com'||!location.pathname.includes('/blob/')){toast('Open a GitHub /blob/ file page first');return;}const raw='https:'+'//raw.githubusercontent.com'+location.pathname.replace(/^(\/[^/]+\/[^/]+)\/blob\//,'$1/');(navigator.clipboard?navigator.clipboard.writeText(raw):Promise.reject()).then(()=>toast('Copied raw URL')).catch(()=>{prompt('Copy raw URL:',raw);});})();
```

---

## 3. Reddit Media Grabber

Extracts full-resolution image and GIF URLs from the active Reddit post (piercing Shadow DOM galleries and preferring `i.redd.it` originals with `preview.redd.it` fallbacks), generates a single-line PowerShell 5.1 (or Bash/Termux) `curl.exe` / `curl` download command, and copies it to your clipboard.

### Option A — 1-Time Edge DevTools Snippet (Recommended)

Save [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js) once as a Snippet so you can run it on any post in four keystrokes:

1. Press `F12` in Edge (or Chrome) → open **Sources** → **Snippets** *(click `>>` in the left navigator if Snippets is hidden)*.
2. Click **+ New snippet**, name it `reddit-dl`, paste [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js), and press `Ctrl + S` to save.
3. Open any Reddit image, GIF, or gallery post (`www.reddit.com/r/.../comments/...`).
4. Run `F12` → `Ctrl + P` → type `!reddit-dl` → press `Enter`, then paste (`Ctrl + V` → `Enter`) into Windows Terminal / PowerShell 5.1. Files save into `%USERPROFILE%\Downloads\Reddit\<slug>_<postId>` and open automatically in Explorer.

### Option B — One-Off Console Paste

1. Open any Reddit post and press `F12` (or `Ctrl + Shift + J`) to open the **DevTools Console**. *(Modern Edge/Chrome blocks first-time console pastes—if warned, type `allow pasting` and press **Enter** first.)*
2. Open [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js), click **Copy raw file**, paste it into the Console, and press **Enter**.
3. Paste the copied command into PowerShell 5.1 (or Git Bash/Termux if configured).

<details>
<summary>Notes: Large lazy-loaded galleries, v.redd.it videos, and Bash/Termux mode</summary>

- **Lazy-loaded galleries:** Reddit's `<gallery-carousel>` only loads nearby slides into the DOM. If the Console warns about unloaded slides, click **Next** through the carousel until all slides appear, then re-run `!reddit-dl`.
- **`v.redd.it` video exclusion:** Reddit-hosted video streams (`v.redd.it` / `<shreddit-player>`) are skipped with a Console notice—use [`yt-dlp-windows.md`](./yt-dlp-windows.md) or [`yt-dlp-termux.md`](./yt-dlp-termux.md) for Reddit videos with audio.
- **Git Bash / Android Termux (`CONFIG.shell`):** Change `shell: 'powershell'` to `shell: 'bash'` at the top of [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js) (or in your `reddit-dl` snippet). Files save to `~/Downloads/Reddit/<slug>_<postId>` (`CONFIG.bashOutDir`).
- **Custom output folder / Explorer toggle:** Edit `CONFIG.outDir` (relative to `%USERPROFILE%`, or an absolute path) and `CONFIG.openFolder` at the top of the script.

</details>
