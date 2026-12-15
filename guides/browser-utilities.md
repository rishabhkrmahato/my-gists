[← Back to `my-gists` Index](../README.md)

# Browser Utilities

Lightweight, zero-extension browser helpers: a DevTools console exporter for Netflix watch history and a one-click GitHub Raw URL bookmarklet.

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
