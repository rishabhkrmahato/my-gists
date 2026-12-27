// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
(() => {
  // Reddit Gallery / Image / GIF Grabber (DevTools Snippet or Console)
  // Generates a single-line PowerShell 5.1 (or Bash/Termux) curl.exe download
  // command and copies it to the clipboard.
  // Tip: Set `shell: 'bash'` for Git Bash / Android Termux.
  const CONFIG = {
    outDir: 'Downloads\\Reddit',
    bashOutDir: '~/Downloads/Reddit',
    openFolder: true,
    shell: 'powershell'
  };

  const LOG_PREFIX = '[reddit-media-grabber]';

  // 1. Targeted active <shreddit-post> lookup (prevents scraping recommended posts below comments)
  const pathMatch = location.pathname.match(/\/comments\/([a-z0-9]+)/i);
  let postId = pathMatch ? pathMatch[1] : '';
  const posts = Array.from(document.querySelectorAll('shreddit-post'));
  let post = null;

  if (postId) {
    post =
      posts.find((p) => p.id === `t3_${postId}`) ||
      posts.find((p) => (p.getAttribute('permalink') || '').includes(`/${postId}/`)) ||
      null;
  }
  if (!post) {
    post = posts[0] || null;
  }
  if (!post) {
    console.warn(`${LOG_PREFIX} Aborted: no <shreddit-post> found. Open a Reddit post page first.`);
    return;
  }
  if (!postId) {
    const perm = post.getAttribute('permalink') || '';
    const permMatch = perm.match(/\/comments\/([a-z0-9]+)/i);
    postId = permMatch ? permMatch[1] : (post.id || '').replace(/^t3_/i, '') || 'post';
  }

  // 2. Shadow-piercing DOM traversal helpers
  const walkShadow = (root, visitor) => {
    if (!root) return;
    if (visitor(root) === false) return;
    if (root.shadowRoot) {
      walkShadow(root.shadowRoot, visitor);
    }
    const kids = root.children;
    if (kids) {
      for (let i = 0; i < kids.length; i++) {
        walkShadow(kids[i], visitor);
      }
    }
  };

  const findInShadow = (root, predicate) => {
    let found = null;
    walkShadow(root, (node) => {
      if (found) return false;
      if (node !== root && predicate(node)) {
        found = node;
        return false;
      }
    });
    return found;
  };

  const gallery = findInShadow(post, (el) => el.tagName === 'GALLERY-CAROUSEL');
  const mediaContainer =
    gallery ||
    findInShadow(post, (el) => el.getAttribute?.('slot') === 'post-media-container') ||
    findInShadow(post, (el) => el.tagName === 'SHREDDIT-MEDIA-LIGHTBOX-LISTENER') ||
    findInShadow(post, (el) => el.getAttribute?.('slot') === 'text-body') ||
    post;

  // 3. Collect candidate media URLs & detect v.redd.it videos
  const rawUrls = [];
  let hasVideo = false;

  const isIgnoredUrl = (raw, redditOnly = false) => {
    if (!raw || typeof raw !== 'string') return true;
    const trimmed = raw.trim();
    if (!/^https:\/\/[^\s'"`\\]+$/.test(trimmed) || /[\x00-\x1f\x7f]/.test(trimmed)) return true;
    const lower = trimmed.toLowerCase();
    if (lower.includes('v.redd.it')) {
      hasVideo = true;
      return true;
    }
    if (
      lower.includes('/snoovatar/') ||
      lower.includes('/award_images/') ||
      lower.includes('/styles/') ||
      lower.includes('/avatars/') ||
      lower.includes('redditstatic.com')
    ) {
      return true;
    }
    try {
      const u = new URL(trimmed);
      if (u.searchParams.has('blur')) return true;
      if (redditOnly) {
        const host = u.hostname.toLowerCase();
        if (host !== 'i.redd.it' && host !== 'preview.redd.it') return true;
      }
    } catch (_) {
      return true;
    }
    return false;
  };

  const pushRaw = (val, redditOnly = false) => {
    if (!val) return;
    const trimmed = val.trim();
    if (!isIgnoredUrl(trimmed, redditOnly)) {
      rawUrls.push(trimmed);
    }
  };

  const isGifSourceUrl = (val) =>
    typeof val === 'string' && /(?:i|preview)\.redd\.it\/.*(?:\.gif|format=mp4)/i.test(val);

  const playerHasGifSource = (playerEl) => {
    if (isGifSourceUrl(playerEl.getAttribute?.('src'))) return true;
    let foundGif = false;
    walkShadow(playerEl, (node) => {
      if (foundGif) return false;
      const tag = node.tagName;
      if (tag === 'VIDEO' || tag === 'SOURCE') {
        if (isGifSourceUrl(node.getAttribute?.('src'))) {
          foundGif = true;
          return false;
        }
      }
    });
    return foundGif;
  };

  walkShadow(mediaContainer, (node) => {
    const tag = node.tagName;
    if (mediaContainer === post && (node.getAttribute?.('slot') === 'credit-bar' || tag === 'SHREDDIT-POST-FLAIR')) {
      return false;
    }
    if (tag === 'SHREDDIT-PLAYER' || tag === 'SHREDDIT-PLAYER-2') {
      if (!playerHasGifSource(node)) {
        hasVideo = true;
        return false;
      }
    }
    if (tag === 'IMG') {
      pushRaw(node.getAttribute('data-lazy-src'), true);
      pushRaw(node.getAttribute('src'), true);
    } else if (tag === 'VIDEO' || tag === 'SOURCE') {
      pushRaw(node.getAttribute('src'), true);
    }
  });

  if (!gallery) {
    const contentHref = (post.getAttribute('content-href') || '').trim();
    if (contentHref) {
      if (contentHref.toLowerCase().includes('v.redd.it')) {
        hasVideo = true;
      } else {
        try {
          const cu = new URL(contentHref);
          const isDirectMedia =
            cu.hostname === 'i.redd.it' ||
            cu.hostname === 'preview.redd.it' ||
            /\.(?:jpe?g|png|gif|webp)$/i.test(cu.pathname);
          if (isDirectMedia) {
            pushRaw(contentHref, false);
          }
        } catch (_) {}
      }
    }
  }

  if (hasVideo) {
    console.warn(`${LOG_PREFIX} Skipped v.redd.it video — images/GIFs only`);
  }

  // 4. Normalize to { primary, fallback } and deduplicate by primary preserving order
  const normalizeUrl = (raw) => {
    let u;
    try {
      u = new URL(raw);
    } catch (_) {
      return null;
    }
    const host = u.hostname.toLowerCase();
    if (host === 'i.redd.it') {
      if (!u.pathname || u.pathname === '/') return null;
      return { primary: `https://i.redd.it${u.pathname}`, fallback: null };
    }
    if (host === 'preview.redd.it') {
      const file = u.pathname.split('/').filter(Boolean).pop() || '';
      const cleanFile = file.includes('-v0-') ? file.split('-v0-').pop() : file;
      if (!cleanFile) {
        return { primary: raw, fallback: null };
      }
      const isGif =
        /\.gif$/i.test(cleanFile) ||
        (u.searchParams.get('format') || '').toLowerCase() === 'mp4';
      if (isGif) {
        const base = cleanFile.replace(/\.[^.]+$/, '');
        return { primary: `https://i.redd.it/${base}.gif`, fallback: raw };
      }
      if (/\.(?:jpe?g|png|webp)$/i.test(cleanFile)) {
        return { primary: `https://i.redd.it/${cleanFile}`, fallback: raw };
      }
      return { primary: raw, fallback: null };
    }
    return { primary: raw, fallback: null };
  };

  const validUrl = (url) =>
    typeof url === 'string' &&
    /^https:\/\/[^\s'"`\\]+$/.test(url) &&
    !/[\x00-\x1f\x7f]/.test(url);

  const byPrimary = new Map();
  for (const raw of rawUrls) {
    const entry = normalizeUrl(raw);
    if (!entry || !validUrl(entry.primary)) continue;
    if (entry.fallback && !validUrl(entry.fallback)) {
      entry.fallback = null;
    }
    const existing = byPrimary.get(entry.primary);
    if (!existing) {
      byPrimary.set(entry.primary, entry);
    } else if (!existing.fallback && entry.fallback) {
      existing.fallback = entry.fallback;
    }
  }

  const items = Array.from(byPrimary.values());
  if (items.length === 0) {
    if (!hasVideo) {
      console.warn(`${LOG_PREFIX} No downloadable images or GIFs found in this post.`);
    }
    return;
  }

  // Count light-DOM slide <li> nodes (avoids shadow pagination dots)
  const slideCount = gallery ? gallery.querySelectorAll('li').length : 0;
  if (gallery && slideCount > 0 && items.length < slideCount) {
    const unloaded = slideCount - items.length;
    console.warn(
      `${LOG_PREFIX} Warning: ${unloaded} of ${slideCount} gallery slide(s) not loaded yet. Click next through the gallery and re-run.`
    );
  }

  // 5. Safe folder name (<slug>_<postId>)
  const slugMatch = location.pathname.match(/\/comments\/[a-z0-9]+\/([^/?#]+)/i);
  let rawSlug = '';
  if (slugMatch) {
    try {
      rawSlug = decodeURIComponent(slugMatch[1]);
    } catch (_) {
      rawSlug = slugMatch[1];
    }
  } else {
    rawSlug = post.getAttribute('post-title') || 'reddit';
  }
  let slug = rawSlug
    .replace(/[^a-z0-9_-]+/gi, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 40)
    .replace(/_+$/g, '');
  if (!slug) slug = 'reddit';
  const safePostId = postId.replace(/[^a-z0-9_-]+/gi, '') || 'post';
  const folder = `${slug}_${safePostId}`;

  // 6. Build PowerShell 5.1 or Bash command (single-quoted strings; explicit curl.exe on PS)
  const psQuote = (s) => `'${String(s).replace(/'/g, "''")}'`;
  const shQuote = (s) => `'${String(s).replace(/'/g, "'\\''")}'`;
  const shellMode = String(CONFIG.shell || 'powershell').toLowerCase() === 'bash' ? 'bash' : 'powershell';

  let cmd;
  if (shellMode === 'bash') {
    const baseDir = String(CONFIG.bashOutDir || '~/Downloads/Reddit').replace(/\/+$/, '');
    let dirExpr;
    if (baseDir === '~') {
      dirExpr = `"$HOME"/${shQuote(folder)}`;
    } else if (baseDir.startsWith('~/')) {
      dirExpr = `"$HOME"/${shQuote(`${baseDir.slice(2)}/${folder}`)}`;
    } else {
      dirExpr = shQuote(`${baseDir}/${folder}`);
    }
    const calls = items.map((it) => `dl ${shQuote(it.primary)} ${shQuote(it.fallback || '')}`).join('; ');
    const openCmd = CONFIG.openFolder
      ? '; if [ "$ok" -gt 0 ]; then if command -v explorer.exe >/dev/null 2>&1; then if command -v cygpath >/dev/null 2>&1; then explorer.exe "$(cygpath -w "$d")"; elif command -v wslpath >/dev/null 2>&1; then explorer.exe "$(wslpath -w "$d")"; fi; fi; fi'
      : '';
    cmd =
      `d=${dirExpr}; mkdir -p "$d"; ok=0; fail=0; i=1; ` +
      `_p(){ local p b e='.jpg'; p="\${1%%[?#]*}"; b="\${p##*/}"; case "$b" in *?.*?) e=".\${b##*.}";; esac; case "$1" in *\\?format=mp4|*\\?format=mp4\\&*|*\\&format=mp4|*\\&format=mp4\\&*) e='.mp4';; esac; printf '%s/%02d%s' "$d" "$i" "$e"; }; ` +
      `dl(){ local u="$1" f="$2" out; out="$(_p "$u")"; ` +
      `if curl -fsSL --retry 2 --retry-delay 1 "$u" -o "$out"; then ok=$((ok+1)); ` +
      `elif [ -n "$f" ]; then rm -f "$out"; out="$(_p "$f")"; if curl -fsSL --retry 2 --retry-delay 1 "$f" -o "$out"; then ok=$((ok+1)); else rm -f "$out"; fail=$((fail+1)); fi; ` +
      `else rm -f "$out"; fail=$((fail+1)); fi; i=$((i+1)); }; ` +
      `${calls}; printf 'Saved %d/%d -> %s\\n' "$ok" "${items.length}" "$d"; unset -f _p dl${openCmd}`;
  } else {
    const rawInit = String(CONFIG.outDir || 'Downloads\\Reddit').trim() || 'Downloads\\Reddit';
    const isAbsWin = /^[a-zA-Z]:[\\/]|^\\\\/.test(rawInit);
    const rawOutDir = /^[a-zA-Z]:[\\/]$/.test(rawInit)
      ? rawInit
      : /^[a-zA-Z]:[\\/]+$/.test(rawInit)
        ? `${rawInit.slice(0, 2)}\\`
        : rawInit.replace(/[\\/]+$/, '');
    let baseExpr;
    if (isAbsWin) {
      baseExpr = psQuote(rawOutDir);
    } else if (!rawOutDir || rawOutDir === '~') {
      baseExpr = '$HOME';
    } else {
      const cleanedRel = rawOutDir.replace(/^~[\\/]+/, '');
      baseExpr = cleanedRel ? `(Join-Path $HOME ${psQuote(cleanedRel)})` : '$HOME';
    }
    const pairLiterals = items.map((it) => `@(${psQuote(it.primary)},${psQuote(it.fallback || '')})`);
    const arrayExpr = pairLiterals.length === 1 ? `@(,${pairLiterals[0]})` : `@(${pairLiterals.join(',')})`;
    const openCmd = CONFIG.openFolder ? `; if($ok -gt 0){explorer.exe $d}` : '';
    cmd =
      `$d=Join-Path ${baseExpr} ${psQuote(folder)}; ` +
      `$null=New-Item -ItemType Directory -Force -Path $d; ` +
      `$total=${items.length}; $ok=0; $fail=0; $i=1; ` +
      `$ext={param($x) if($x -match '[?&]format=mp4(?:&|$)') {'.mp4'} else { $t=[IO.Path]::GetExtension(([uri]$x).AbsolutePath); if($t){$t}else{'.jpg'} } }; ` +
      `${arrayExpr} | % { $p=$_[0]; $f=$_[1]; $u=$p; $e=& $ext $u; $o=Join-Path $d ('{0:D2}{1}'-f$i,$e); curl.exe -fsSL --retry 2 --retry-delay 1 "$u" -o $o; if($LASTEXITCODE -ne 0 -and $f){ Remove-Item $o -EA SilentlyContinue; $u=$f; $e=& $ext $u; $o=Join-Path $d ('{0:D2}{1}'-f$i,$e); curl.exe -fsSL --retry 2 --retry-delay 1 "$u" -o $o }; if($LASTEXITCODE -eq 0){$ok++}else{Remove-Item $o -EA SilentlyContinue;$fail++}; $i++ }; ` +
      `if($fail){Write-Host "Saved $ok/$total ($fail failed) -> $d"}else{Write-Host "Saved $ok/$total -> $d"}${openCmd}`;
  }

  // 7. 3-tier clipboard copy
  const doneMsg = `${LOG_PREFIX} Copied ${shellMode} command for ${items.length} item(s) -> ${folder}`;
  let copied = false;
  try {
    if (typeof copy === 'function') {
      copy(cmd);
      copied = true;
    }
  } catch (_) {}

  if (copied) {
    console.log(doneMsg);
  } else if (navigator.clipboard?.writeText) {
    navigator.clipboard
      .writeText(cmd)
      .then(() => console.log(doneMsg))
      .catch(() => {
        console.warn(`${LOG_PREFIX} Clipboard write blocked; command printed below:`);
        console.log(cmd);
      });
  } else {
    console.warn(`${LOG_PREFIX} Clipboard API unavailable; command printed below:`);
    console.log(cmd);
  }
})();
