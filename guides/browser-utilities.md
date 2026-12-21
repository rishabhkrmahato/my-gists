[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/browser-utilities.md)

# Browser Utilities

Lightweight, zero-extension browser helpers: a DevTools console exporter for Netflix watch history, a one-click GitHub Raw URL bookmarklet, and a Reddit gallery/image/GIF download command generator.

---

## 1. Netflix → Simkl Viewing Activity Exporter

Exports your watched Netflix titles into a deduplicated, UTF-8 BOM CSV (`netflix-ratings-seen.csv`) ready for the [Simkl](https://simkl.com/) CSV importer.

> **Direct script file:** [`scripts/netflix-simkl-exporter.js`](../scripts/netflix-simkl-exporter.js)

### Steps

1. Open your **Netflix Viewing Activity** page in your browser ([netflix.com/viewingactivity](https://www.netflix.com/viewingactivity) — select the profile you want to export).
2. Press `F12` (or `Ctrl + Shift + J`) to open the **DevTools Console**. *(Modern Chrome/Edge blocks first-time console pastes—if warned, type `allow pasting` and press **Enter** first.)*
3. Open [`scripts/netflix-simkl-exporter.js`](../scripts/netflix-simkl-exporter.js), click **Copy raw file** (top-right on GitHub), paste it into the Console, and press **Enter**.
4. Wait while the script scrolls and clicks **Show More** until all entries load—`netflix-ratings-seen.csv` downloads automatically.
5. Import the downloaded CSV on [Simkl's CSV importer](https://simkl.com/apps/import/csv/).

> [!TIP]
> **If Netflix changes its page markup:** right-click any title row on Viewing Activity → **Inspect**, copy its updated CSS selector, and update `CONFIG.titleSelector` at the top of `netflix-simkl-exporter.js`.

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

Extracts full-resolution image and GIF URLs from the active Reddit post (piercing Shadow DOM galleries and preferring `i.redd.it` originals with `preview.redd.it` fallbacks), generates a single-line PowerShell 5.1 (or Bash/[Termux](https://termux.dev/)) `curl.exe` / `curl` download command, and copies it to your clipboard.

> **Direct script file:** [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js)

### Option A — 1-Time Chromium DevTools Snippet (Recommended)

Save [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js) once as a Snippet so you can run it on any post in four keystrokes:

1. Press `F12` in Chrome, Edge, or Brave → open **Sources** → **Snippets** *(click `>>` in the left navigator if Snippets is hidden)*.
2. Click **+ New snippet**, name it `reddit-dl`, paste [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js), and press `Ctrl + S` to save.
3. Open any Reddit image, GIF, or gallery post (`www.reddit.com/r/.../comments/...`).
4. Run `F12` → `Ctrl + P` → type `!reddit-dl` → press `Enter`, then paste (`Ctrl + V` → `Enter`) into Windows Terminal / PowerShell 5.1. Files save into `%USERPROFILE%\Downloads\Reddit\<slug>_<postId>` and open automatically in Explorer.

### Option B — One-Off Console Paste

1. Open any Reddit post and press `F12` (or `Ctrl + Shift + J`) to open the **DevTools Console**. *(Modern Chrome/Edge blocks first-time console pastes—if warned, type `allow pasting` and press **Enter** first.)*
2. Open [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js), click **Copy raw file**, paste it into the Console, and press **Enter**.
3. Paste the copied command into PowerShell 5.1 (or [Git Bash](https://git-scm.com/downloads/win)/Termux if configured).

### Option C — Android Chrome Bookmarklet (`!rdl`) + Termux

**Prerequisite (one-time):** Set up Termux using [`configs/termux/README.md`](../configs/termux/README.md) (for `curl`, storage access, 1-tap `PASTE`, and optional [Termux:API](https://github.com/termux/termux-api) for Gallery auto-scan).

**1-Time Bookmark Setup:**
1. Bookmark any page in Chrome Android → tap **Edit**.
2. Set **Name** to `!rdl`.
3. Paste the single line below into **URL** and save *(confirm it ends in `})())` so Chrome Android's ~4,096-character limit did not truncate it)*.

```javascript
javascript:void((()=>{try{const D=document,I='https://i.redd.it/',g=(e,a)=>e.getAttribute?.(a)||'',O=D.getElementById('rdl');O&&O.remove();const pm=location.pathname.match(/\/comments\/([a-z0-9]+)/i),ps=[...D.querySelectorAll('shreddit-post')];let pid=pm?pm[1]:'',P=(pid&&ps.find(p=>p.id==='t3_'+pid||g(p,'permalink').includes('/'+pid+'/')))||ps[0];if(!P)return alert('Open a Reddit post first');pid=(pid||P.id.replace(/^t3_/i,'')||'p').replace(/\W+/g,'');const wk=(n,f)=>{if(!n||f(n)===0)return;wk(n.shadowRoot,f);for(const c of n.children||[])wk(c,f)},fd=(n,p)=>{let r;wk(n,e=>r?0:e!==n&&p(e)?(r=e,0):1);return r},G=fd(P,e=>e.tagName==='GALLERY-CAROUSEL'),B=G||fd(P,e=>g(e,'slot')==='post-media-container')||P,M=new Map(),ok=u=>/^https:\/\/[^\s'"\x60\\]+$/.test(u),F=s=>/[?&]format=mp4/i.test(s);let vid=0;const add=(v,ro)=>{const s=v.trim();if(!ok(s)||/snoovatar|award_images/i.test(s))return;if(/v\.redd\.it/i.test(s))return void(vid=1);try{const u=new URL(s),h=u.hostname;if(/[?&]blur=/.test(s)||(ro&&h!=='i.redd.it'&&h!=='preview.redd.it'))return;let p=s,f='';if(h==='i.redd.it')p=I+u.pathname.slice(1);else if(h==='preview.redd.it'){const cf=u.pathname.split('/').pop().split('-v0-').pop();if(/\.gif$/i.test(cf)||F(s)){p=I+cf.replace(/\.[^.]+$/,'')+'.gif';f=s}else if(/\.(jpe?g|png|webp)$/i.test(cf)){p=I+cf;f=s}}if(!ok(p))return;const e=M.get(p);e?!e.f&&f&&(e.f=f):M.set(p,{p,f})}catch(_){}};wk(B,n=>{const t=n.tagName;if(/^SHREDDIT-PLAYER/.test(t)&&!/\.gif|format=mp4/i.test(g(n,'src')+(n.innerHTML||''))){vid=1;return 0}if(t==='IMG'){add(g(n,'data-lazy-src'),1);add(g(n,'src'),1)}else if(t==='VIDEO'||t==='SOURCE')add(g(n,'src'),1)});if(!G){const ch=g(P,'content-href').trim();if(/v\.redd\.it/i.test(ch))vid=1;else if(ok(ch))try{const u=new URL(ch);(/^(i|preview)\.redd\.it$/.test(u.hostname)||/\.(jpe?g|png|gif|webp)$/i.test(u.pathname))&&add(ch,0)}catch(_){}}const it=[...M.values()];if(!it.length)return alert(vid?'v.redd.it video skipped':'No images/GIFs found');const sl=G?G.querySelectorAll('li').length:0,sm=location.pathname.match(/\/comments\/[a-z0-9]+\/([^/]+)/i),rs=sm?decodeURIComponent(sm[1]):g(P,'post-title')||'r',dir=(rs.replace(/\W+/g,'_').replace(/^_|_$/g,'').slice(0,40).replace(/_$/,'')||'r')+'_'+pid,q=s=>"'"+s.replace(/'/g,"'\\''")+"'",E=s=>F(s)?'.mp4':(s.split(/[?\x23]/)[0].match(/\.[a-z0-9]{2,4}$/i)||['.jpg'])[0],cmd='d=/sdcard/Download/Reddit/'+dir+';mkdir -p "$d"&&{ ok=0;dl(){ curl -fsSL --retry 2 "$2" -o "$d/$1"&&ok=$((ok+1))||{ rm -f "$d/$1";[ "$4" ]&&{ curl -fsSL --retry 2 "$4" -o "$d/$3"&&ok=$((ok+1))||rm -f "$d/$3";};};};'+it.map((x,i)=>{let n=(i<9?'0':'')+(i+1);return'dl '+n+E(x.p)+' '+q(x.p)+(x.f?' '+n+E(x.f)+' '+q(x.f):'')}).join(';')+';echo "Saved $ok/'+it.length+' -> $d";unset -f dl;[ "$ok" -gt 0 ]&&command -v termux-media-scan >/dev/null&&termux-media-scan -r "$d" >/dev/null 2>&1; }';const b=D.createElement('div');b.id='rdl';b.textContent='TAP TO COPY '+it.length+(sl>it.length?' ('+(sl-it.length)+' unloaded)':'')+' -> Termux';b.style.cssText='all:initial;display:block;position:fixed;bottom:24px;left:16px;right:16px;z-index:2147483647;background:orange;color:black;border-radius:99px;padding:16px;font:700 15px/1.2 sans-serif;text-align:center;box-shadow:0 8px 24px rgba(0,0,0,0.45);cursor:pointer';b.onclick=()=>{const y=()=>{b.textContent='COPIED! Paste in Termux';b.style.background='limegreen';setTimeout(()=>b.remove(),1800)},fb=()=>{const a=D.createElement('textarea');a.value=cmd;a.style.cssText='position:fixed;top:0;left:0;opacity:0';D.body.appendChild(a);a.select();const k=D.execCommand('copy');a.remove();k?y():prompt('Copy:',cmd)};navigator.clipboard?.writeText?navigator.clipboard.writeText(cmd).then(y).catch(fb):fb()};D.body.appendChild(b);setTimeout(()=>b.remove(),20000)}catch(e){alert('RDL: '+e)}})())
```

**Daily Use:**
1. Open any Reddit image, GIF, or gallery post in Chrome Android.
2. Tap the **address bar**, type `!rdl`, and tap the **starred `!rdl` suggestion** *(do not open from the Bookmarks menu)*.
3. Tap the bottom orange **`TAP TO COPY`** pill until it turns green, switch to Termux, tap the **`PASTE`** icon, and press **Enter**. Files save to `/sdcard/Download/Reddit/<slug>_<postId>` and auto-index in Gallery when `Termux:API` is installed.

<details>
<summary>Notes: Large lazy-loaded galleries, v.redd.it videos, and Bash/Termux mode</summary>

- **Lazy-loaded galleries:** Reddit's `<gallery-carousel>` only loads nearby slides into the DOM. If the Console warns about unloaded slides, click **Next** through the carousel until all slides appear, then re-run `!reddit-dl`.
- **`v.redd.it` video exclusion:** Reddit-hosted video streams (`v.redd.it` / `<shreddit-player>`) are skipped with a Console notice—use [`yt-dlp-windows.md`](./yt-dlp-windows.md) or [`yt-dlp-termux.md`](./yt-dlp-termux.md) for Reddit videos with audio.
- **Git Bash / Android Termux (`CONFIG.shell`):** Change `shell: 'powershell'` to `shell: 'bash'` at the top of [`scripts/reddit-media-grabber.js`](../scripts/reddit-media-grabber.js) (or in your `reddit-dl` snippet). Files save to `~/Downloads/Reddit/<slug>_<postId>` (`CONFIG.bashOutDir`).
- **Custom output folder / Explorer toggle:** Edit `CONFIG.outDir` (relative to `%USERPROFILE%`, or an absolute path) and `CONFIG.openFolder` at the top of the script.
- **Chrome Android bookmarklet (`!rdl`):** Chrome Android requires running `!rdl` from the **address bar** (not the Bookmarks menu) and tapping the floating **`TAP TO COPY`** pill to grant user-gesture clipboard access.

</details>
