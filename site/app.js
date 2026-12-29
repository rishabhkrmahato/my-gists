// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
(() => {
  'use strict';

  const REPO_WEB = 'https://github.com/rishabhkrmahato/my-gists';
  const NEW_WINDOW_DAYS = 21;
  const UPD_WINDOW_DAYS = 14;
  const SEARCH_CONCURRENCY = 6;
  const LOCAL_ORIGIN = 'https://local.invalid';
  const FILE_CACHE = new Map();

  const EXACT_VIEWER_NAMES = new Set([
    'LICENSE',
    '.bashrc',
    '.bash_profile',
    '.gitattributes',
    '.gitignore'
  ]);

  const VIEWER_EXT_RE = /\.(ps1|py|ahk|js|json|toml|yml|yaml|txt|cmd|bat|sh|css|properties|conf|ini|cfg|gitattributes|gitignore)$/i;
  const CALLOUT_RE = /^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*(?:\r?\n|$)/i;
  const COMMENT_ADDED_RE = /^\s*added:\s*(\d{4}-\d{2}-\d{2})\s*$/i;
  const COMMENT_UPDATED_RE = /^\s*updated:\s*(\d{4}-\d{2}-\d{2})\s*$/i;

  const CALLOUT_META = {
    note: { label: 'Note', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z"/></svg>' },
    tip: { label: 'Tip', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.223.264.47.556.673.848.284.411.537.896.621 1.49a.75.75 0 0 1-1.484.211c-.04-.282-.163-.547-.37-.847a8.456 8.456 0 0 0-.542-.68c-.084-.1-.173-.205-.268-.32C3.201 7.75 2.5 6.766 2.5 5.25 2.5 2.31 4.863 0 8 0s5.5 2.31 5.5 5.25c0 1.516-.701 2.5-1.328 3.259-.095.115-.184.22-.268.319-.207.245-.383.453-.541.681-.208.3-.33.565-.37.847a.751.751 0 0 1-1.485-.212c.084-.593.337-1.078.621-1.489.203-.292.45-.584.673-.848.075-.088.147-.173.213-.253.561-.679.985-1.32.985-2.304 0-2.06-1.637-3.75-4-3.75ZM5.75 12h4.5a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1 0-1.5ZM6 15.25a.75.75 0 0 1 .75-.75h2.5a.75.75 0 0 1 0 1.5h-2.5a.75.75 0 0 1-.75-.75Z"/></svg>' },
    important: { label: 'Important', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25Zm1.75-.25a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z"/></svg>' },
    warning: { label: 'Warning', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z"/></svg>' },
    caution: { label: 'Caution', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z"/></svg>' }
  };

  const els = {
    topbar: document.querySelector('.topbar'),
    readProgress: document.getElementById('readProgress'),
    layout: document.querySelector('.layout'),
    navToggle: document.getElementById('navToggle'),
    brandHome: document.getElementById('brandHome'),
    searchTrigger: document.getElementById('searchTrigger'),
    tocToggle: document.getElementById('tocToggle'),
    themeToggle: document.getElementById('themeToggle'),
    topbarGithub: document.getElementById('topbarGithub'),
    themeColorMeta: document.getElementById('themeColorMeta'),
    backdrop: document.getElementById('backdrop'),
    sidebar: document.getElementById('sidebar'),
    searchInput: document.getElementById('searchInput'),
    searchClear: document.getElementById('searchClear'),
    homeLink: document.getElementById('homeLink'),
    entryCount: document.getElementById('entryCount'),
    navTree: document.getElementById('navTree'),
    searchStatus: document.getElementById('searchStatus'),
    fileBanner: document.getElementById('fileBanner'),
    docBar: document.getElementById('docBar'),
    backIndexLink: document.getElementById('backIndexLink'),
    docPath: document.getElementById('docPath'),
    oneOffBar: document.getElementById('oneOffBar'),
    oneOffLaunch: document.getElementById('oneOffLaunch'),
    oneOffDownload: document.getElementById('oneOffDownload'),
    content: document.getElementById('content'),
    pager: document.getElementById('pager'),
    footerMeta: document.getElementById('footerMeta'),
    tocPane: document.getElementById('tocPane'),
    tocList: document.getElementById('tocList'),
    fileModal: document.getElementById('fileModal'),
    fileModalName: document.getElementById('fileModalName'),
    fileModalMeta: document.getElementById('fileModalMeta'),
    fileModalPath: document.getElementById('fileModalPath'),
    fileModalCopy: document.getElementById('fileModalCopy'),
    fileModalDownload: document.getElementById('fileModalDownload'),
    fileModalGithub: document.getElementById('fileModalGithub'),
    fileModalClose: document.getElementById('fileModalClose'),
    fileModalCode: document.getElementById('fileModalCode')
  };

  const state = {
    chapters: [],
    entries: [],
    readmeHash: '',
    currentPath: 'README.md',
    tocScrollHandler: null,
    tocUpdateFn: null,
    tocVisible: true,
    tocHasHeadings: false,
    searchIndex: null,
    searchIndexPromise: null,
    kbdSearchIdx: -1,
    modalText: '',
    modalRequestId: 0,
    renderId: 0,
    enterEndHandler: null,
    slugCounts: new Map(),
    markedConfigured: false,
    bannerPreloaded: false
  };

  function escapeHtml(str) {
    return str
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function decodeHtmlEntities(str) {
    const ta = document.createElement('textarea');
    ta.innerHTML = str;
    return ta.value;
  }

  function safeDecode(str) {
    try {
      return decodeURIComponent(str);
    } catch {
      return str;
    }
  }

  const prefersReducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const scrollBehavior = () => (prefersReducedMotion() ? 'auto' : 'smooth');

  function revealTarget(el) {
    let d = el?.parentElement?.closest('details');
    while (d) {
      d.open = true;
      d = d.parentElement?.closest('details');
    }
  }

  function extractTokenText(tokens) {
    if (!Array.isArray(tokens)) return '';
    let out = '';
    for (const tok of tokens) {
      if (tok.type === 'html') continue;
      if (tok.tokens && tok.tokens.length) {
        out += extractTokenText(tok.tokens);
      } else if (typeof tok.text === 'string') {
        out += tok.text;
      } else if (typeof tok.raw === 'string') {
        out += tok.raw;
      }
    }
    return out;
  }

  function slugifyGithub(text, counts) {
    const base = text
      .toLowerCase()
      .trim()
      .replace(/[^\p{L}\p{N}\s_-]/gu, '')
      .replace(/ /g, '-');
    const seen = counts.get(base) || 0;
    counts.set(base, seen + 1);
    return seen === 0 ? base : `${base}-${seen}`;
  }

  function normalizeRepoPath(raw, baseFile = '') {
    if (typeof raw !== 'string') return null;
    const trimmed = raw.trim();
    if (!trimmed) return null;
    if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(trimmed) || trimmed.startsWith('//') || trimmed.startsWith('/') || trimmed.includes('\\')) {
      return null;
    }

    const baseDir = baseFile.includes('/') ? baseFile.slice(0, baseFile.lastIndexOf('/') + 1) : '';
    const pathOnly = trimmed.split(/[?#]/)[0];
    if (!pathOnly) return null;

    let depth = 0;
    const combinedSegments = (baseDir + pathOnly).split('/');
    for (const seg of combinedSegments) {
      if (!seg || seg === '.') continue;
      if (seg === '..') {
        depth -= 1;
        if (depth < 0) return null;
      } else {
        depth += 1;
      }
    }

    try {
      const resolved = new URL(pathOnly, `${LOCAL_ORIGIN}/${baseDir}`);
      if (resolved.origin !== LOCAL_ORIGIN) return null;
      const clean = resolved.pathname.replace(/^\/+/, '');
      if (!clean || clean.split('/').some((s) => s === '..')) return null;
      return clean;
    } catch {
      return null;
    }
  }

  function validateQueryDocPath(raw) {
    if (!raw || !raw.trim()) return 'README.md';
    if (raw.trim().startsWith('..')) return 'README.md';
    const rel = normalizeRepoPath(raw, '');
    if (!rel || !/\.md$/i.test(rel)) return 'README.md';
    return rel;
  }

  function isCodeViewerFile(relPath) {
    if (!relPath) return false;
    const name = relPath.split('/').pop() || '';
    return EXACT_VIEWER_NAMES.has(name) || VIEWER_EXT_RE.test(name);
  }

  function parseIsoDateUtc(dateStr) {
    if (!dateStr) return null;
    const m = dateStr.match(/^(\d{4})-(\d{2})-(\d{2})$/);
    if (!m) return null;
    const year = Number(m[1]);
    const month = Number(m[2]);
    const day = Number(m[3]);
    const d = new Date(Date.UTC(year, month - 1, day));
    if (
      Number.isNaN(d.getTime()) ||
      d.getUTCFullYear() !== year ||
      d.getUTCMonth() !== month - 1 ||
      d.getUTCDate() !== day
    ) {
      return null;
    }
    return d.getTime();
  }

  function isWithinWindow(dateStr, maxDays) {
    const targetUtc = parseIsoDateUtc(dateStr);
    if (targetUtc === null) return false;
    const now = new Date();
    const todayUtc = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
    const ageDays = (todayUtc - targetUtc) / 86400000;
    return ageDays >= -1 && ageDays <= maxDays;
  }

  function formatDisplayDate(dateStr) {
    const m = dateStr && dateStr.match(/^(\d{4})-(\d{2})-(\d{2})$/);
    return m ? `${m[3]}-${m[2]}-${m[1]}` : dateStr;
  }

  function createStatusBadgeEl(kind, dateStr) {
    const wrap = document.createElement('span');
    const formatted = formatDisplayDate(dateStr);

    if (kind === 'new') {
      wrap.className = 'new-badge';
      wrap.title = formatted ? `Added ${formatted}` : 'Recently added';

      const ns = 'http://www.w3.org/2000/svg';
      const svg = document.createElementNS(ns, 'svg');
      svg.setAttribute('viewBox', '0 0 16 16');
      svg.setAttribute('width', '14');
      svg.setAttribute('height', '14');
      svg.setAttribute('class', 'new-star');
      svg.setAttribute('aria-hidden', 'true');

      const path = document.createElementNS(ns, 'path');
      path.setAttribute('fill', 'currentColor');
      path.setAttribute('d', 'M8 0.5 9.9 6.1 15.5 8 9.9 9.9 8 15.5 6.1 9.9 0.5 8 6.1 6.1Z');
      svg.appendChild(path);

      const pill = document.createElement('span');
      pill.className = 'new-pill';
      pill.textContent = 'NEW';

      wrap.appendChild(svg);
      wrap.appendChild(pill);
      return wrap;
    }

    wrap.className = 'upd-badge';
    wrap.title = formatted ? `Updated ${formatted}` : 'Recently updated';

    const pill = document.createElement('span');
    pill.className = 'upd-pill';
    pill.textContent = 'UPD';

    wrap.appendChild(pill);
    return wrap;
  }

  function stripInlineMarkdown(text) {
    return text
      .replace(/`([^`]+)`/g, '$1')
      .replace(/\*\*([^*]+)\*\*/g, '$1')
      .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
      .replace(/<[^>]+>/g, '')
      .trim();
  }

  function parseIndex(readmeMd) {
    const lines = readmeMd.split(/\r?\n/);
    const chapters = [];
    const entries = [];
    let currentChapter = null;

    for (let i = 0; i < lines.length; i += 1) {
      const line = lines[i];
      const chapMatch = line.match(/^##\s+([IVX]+\.\s+.+?)\s*$/);
      if (chapMatch) {
        currentChapter = { title: chapMatch[1].trim(), entries: [] };
        chapters.push(currentChapter);
        continue;
      }

      const entryMatch = line.match(/^▸\s+\[\*\*(.+?)\*\*\]\(([^)]+)\)(.*)$/);
      if (!entryMatch || !currentChapter) continue;

      const title = stripInlineMarkdown(entryMatch[1]);
      const path = normalizeRepoPath(entryMatch[2], 'README.md');
      if (!path) continue;

      const tail = entryMatch[3] || '';
      const badgeMatch = tail.match(/!\[([^\]]+)\]\(https:\/\/img\.shields\.io\//);
      const badge = badgeMatch ? badgeMatch[1].trim() : '';
      const addedMatch = tail.match(/<!--\s*added:\s*(\d{4}-\d{2}-\d{2})\s*-->/i);
      const updatedMatch = tail.match(/<!--\s*updated:\s*(\d{4}-\d{2}-\d{2})\s*-->/i);
      const addedDate = addedMatch ? addedMatch[1] : '';
      const updatedDate = updatedMatch ? updatedMatch[1] : '';
      const isNew = isWithinWindow(addedDate, NEW_WINDOW_DAYS);
      const isUpdated = !isNew && isWithinWindow(updatedDate, UPD_WINDOW_DAYS);
      const badgeKind = isNew ? 'new' : (isUpdated ? 'updated' : '');
      const badgeDate = isNew ? addedDate : (isUpdated ? updatedDate : '');

      let desc = '';
      for (let j = i + 1; j < Math.min(i + 4, lines.length); j += 1) {
        const nextLine = lines[j].trim();
        if (!nextLine || nextLine === '---' || nextLine.startsWith('▸') || nextLine.startsWith('##') || nextLine === '<br>') {
          break;
        }
        if (nextLine.startsWith('<sub>')) {
          desc = desc ? `${desc} ${stripInlineMarkdown(nextLine)}` : stripInlineMarkdown(nextLine);
          break;
        }
        if (!desc) {
          desc = stripInlineMarkdown(nextLine);
        }
      }

      const item = {
        title,
        path,
        badge,
        addedDate,
        updatedDate,
        isNew,
        isUpdated,
        badgeKind,
        badgeDate,
        description: desc,
        chapterTitle: currentChapter.title
      };
      currentChapter.entries.push(item);
      entries.push(item);
    }

    return { chapters, entries };
  }

  function extractSearchDoc(rawMd) {
    const { markdown } = preprocessMarkdown(rawMd);
    const headings = [];

    if (window.marked && typeof window.marked.lexer === 'function') {
      const counts = new Map();
      const tokens = window.marked.lexer(markdown);
      for (const tok of tokens) {
        if (tok.type === 'heading') {
          const text = decodeHtmlEntities(extractTokenText(tok.tokens)).trim();
          const id = slugifyGithub(text, counts);
          if (text && id) headings.push({ text, id });
        }
      }
    }

    const bodyText = markdown
      .replace(/<!--[\s\S]*?-->/g, ' ')
      .replace(/^\s*(?:\[←[^\]]*\]\([^)]+\)(?:\s*[·|]\s*\[[^\]]*Live Book[^\]]*\]\([^)]+\))?|\[[^\]]*Live Book[^\]]*\]\([^)]+\))\s*$/gim, ' ')
      .replace(/!\[([^\]]*)\]\([^)]+\)/g, ' $1 ')
      .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
      .replace(/^[\t ]*(`{3,}|~{3,})[^\n]*$/gm, ' ')
      .replace(/`([^`]*)`/g, '$1')
      .replace(/^[\t ]{0,3}#{1,6}\s+/gm, '')
      .replace(/^[\t ]{0,3}>\s?(?:\[!(?:NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*)?/gim, '')
      .replace(/^[\t ]*([-*+]|\d+\.)\s+/gm, '')
      .replace(/<\/?(?:details|summary|sub|sup|br|hr|div|span|a|kbd|code|strong|em|b|i)\b[^>]*>/gi, ' ')
      .replace(/[*_~|]/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();

    return { headings, bodyText };
  }

  function fnv1aHex(str) {
    let h = 0x811c9dc5;
    for (let i = 0; i < str.length; i += 1) {
      h ^= str.charCodeAt(i);
      h = Math.imul(h, 0x01000193);
    }
    return (h >>> 0).toString(16);
  }

  function getSearchCacheKey() {
    return `mg-search-v2:${state.readmeHash}:${state.entries.length}`;
  }

  function isPreviewHost() {
    const h = (location.hostname || '').toLowerCase();
    return h === '127.0.0.1' || h === 'localhost' || h === '::1' || h === '[::1]' || h.endsWith('.trycloudflare.com');
  }

  function setSearchStatus(msg) {
    if (!els.searchStatus) return;
    if (msg) {
      els.searchStatus.textContent = msg;
      els.searchStatus.hidden = false;
    } else {
      els.searchStatus.textContent = '';
      els.searchStatus.hidden = true;
    }
  }

  async function ensureSearchIndex() {
    if (location.protocol === 'file:' || !state.entries.length) return null;
    if (state.searchIndex) return state.searchIndex;
    if (state.searchIndexPromise) return state.searchIndexPromise;

    const previewHost = isPreviewHost();
    const cacheKey = getSearchCacheKey();
    if (!previewHost) {
      try {
        const rawCached = sessionStorage.getItem(cacheKey);
        if (rawCached) {
          const parsed = JSON.parse(rawCached);
          if (parsed && typeof parsed === 'object') {
            const map = new Map();
            for (const entry of state.entries) {
              if (parsed[entry.path]) map.set(entry.path, parsed[entry.path]);
            }
            if (map.size === state.entries.length) {
              state.searchIndex = map;
              return map;
            }
          }
        }
      } catch {
        // Ignore storage access or parse error
      }
    }

    state.searchIndexPromise = (async () => {
      setSearchStatus('Indexing full manual…');
      const indexMap = new Map();
      const pending = state.entries.slice();
      let cursor = 0;
      let failedCount = 0;

      async function worker() {
        while (cursor < pending.length) {
          const item = pending[cursor++];
          try {
            const md = await fetchRepoText(item.path);
            indexMap.set(item.path, extractSearchDoc(md));
          } catch {
            failedCount += 1;
            indexMap.set(item.path, { headings: [], bodyText: '' });
          }
        }
      }

      const count = Math.min(SEARCH_CONCURRENCY, pending.length);
      await Promise.all(Array.from({ length: count }, () => worker()));

      if (failedCount < pending.length) {
        state.searchIndex = indexMap;
      }
      if (!previewHost && failedCount === 0) {
        try {
          const serializable = Object.create(null);
          for (const [k, v] of indexMap.entries()) {
            serializable[k] = v;
          }
          sessionStorage.setItem(cacheKey, JSON.stringify(serializable));
        } catch {
          // Ignore storage quota or restriction
        }
      }

      setSearchStatus('');
      if (els.searchInput.value.trim().length > 0) {
        renderNavTree(els.searchInput.value);
      }
      return failedCount < pending.length ? indexMap : null;
    })().finally(() => {
      state.searchIndexPromise = null;
    });

    return state.searchIndexPromise;
  }

  function buildBodySnippet(bodyText, hitIdx) {
    if (!bodyText || hitIdx < 0) return '';
    const windowSize = 76;
    let start = Math.max(0, hitIdx - 28);
    let end = Math.min(bodyText.length, start + windowSize);
    if (end === bodyText.length) {
      start = Math.max(0, end - windowSize);
    }
    if (start > 0 && bodyText[start - 1] !== ' ') {
      const nextSpace = bodyText.indexOf(' ', start);
      if (nextSpace !== -1 && nextSpace < hitIdx) start = nextSpace + 1;
    }
    if (end < bodyText.length && bodyText[end] !== ' ') {
      const prevSpace = bodyText.lastIndexOf(' ', end);
      if (prevSpace > hitIdx) end = prevSpace;
    }
    const prefix = start > 0 ? '…' : '';
    const suffix = end < bodyText.length ? '…' : '';
    return `${prefix}${bodyText.slice(start, end).trim()}${suffix}`;
  }

  function appendHighlightedText(parentEl, text, tokens) {
    if (!tokens || !tokens.length) {
      parentEl.appendChild(document.createTextNode(text));
      return;
    }
    const escaped = tokens
      .filter(Boolean)
      .map((t) => t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'));
    if (!escaped.length) {
      parentEl.appendChild(document.createTextNode(text));
      return;
    }
    escaped.sort((a, b) => b.length - a.length);
    const re = new RegExp(`(${escaped.join('|')})`, 'gi');
    let lastIdx = 0;
    let m;
    while ((m = re.exec(text)) !== null) {
      if (m.index > lastIdx) {
        parentEl.appendChild(document.createTextNode(text.slice(lastIdx, m.index)));
      }
      const mark = document.createElement('mark');
      mark.textContent = m[0];
      parentEl.appendChild(mark);
      lastIdx = re.lastIndex;
      if (m[0].length === 0) break;
    }
    if (lastIdx < text.length) {
      parentEl.appendChild(document.createTextNode(text.slice(lastIdx)));
    }
  }

  function scoreSearchEntry(entry, tokens) {
    const titleL = entry.title.toLowerCase();
    const descL = entry.description.toLowerCase();
    const chapL = entry.chapterTitle.toLowerCase();
    const pathL = entry.path.toLowerCase();
    const badgeL = entry.badge.toLowerCase();

    const doc = state.searchIndex ? state.searchIndex.get(entry.path) : null;
    const headings = doc ? doc.headings : [];
    const bodyText = doc ? doc.bodyText : '';
    const bodyL = bodyText.toLowerCase();

    let totalScore = 0;
    let titleHits = 0;
    const nonTitleTokens = [];
    let firstBodyIdx = -1;
    let firstNonTitleBodyIdx = -1;

    for (const tok of tokens) {
      let tokenScore = 0;
      const inTitle = titleL.includes(tok);
      if (inTitle) {
        tokenScore = Math.max(tokenScore, 100);
        titleHits += 1;
      } else {
        nonTitleTokens.push(tok);
      }

      for (const h of headings) {
        if (h.text.toLowerCase().includes(tok)) {
          tokenScore = Math.max(tokenScore, 60);
          break;
        }
      }

      if (
        descL.includes(tok) ||
        badgeL.includes(tok) ||
        pathL.includes(tok) ||
        chapL.includes(tok)
      ) {
        tokenScore = Math.max(tokenScore, 40);
      }

      const bIdx = bodyL.indexOf(tok);
      if (bIdx !== -1) {
        tokenScore = Math.max(tokenScore, 15);
        if (firstBodyIdx === -1) firstBodyIdx = bIdx;
        if (!inTitle && firstNonTitleBodyIdx === -1) firstNonTitleBodyIdx = bIdx;
      }

      if (tokenScore === 0) return null;
      totalScore += tokenScore;
    }

    const titleCoversAll = titleHits === tokens.length;
    let bestHeading = null;
    let bestHeadingScore = 0;
    let bestHeadingNonTitleHits = 0;

    if (!titleCoversAll && headings.length > 0) {
      for (const h of headings) {
        const hL = h.text.toLowerCase();
        let totalHeadingHits = 0;
        let nonTitleHits = 0;
        for (const tok of tokens) {
          if (hL.includes(tok)) totalHeadingHits += 1;
        }
        if (totalHeadingHits === 0) continue;
        for (const tok of nonTitleTokens) {
          if (hL.includes(tok)) nonTitleHits += 1;
        }
        const hScore = nonTitleHits * 10 + totalHeadingHits;
        if (hScore > bestHeadingScore) {
          bestHeadingScore = hScore;
          bestHeading = h;
          bestHeadingNonTitleHits = nonTitleHits;
        }
      }
    }

    const bodySnippetIdx = firstNonTitleBodyIdx !== -1 ? firstNonTitleBodyIdx : firstBodyIdx;
    let snippetText = '';
    let headingId = '';

    if (!titleCoversAll) {
      if (bestHeading && (bestHeadingNonTitleHits > 0 || firstNonTitleBodyIdx === -1)) {
        snippetText = `§ ${bestHeading.text}`;
        headingId = bestHeading.id;
      } else if (bodySnippetIdx !== -1) {
        snippetText = buildBodySnippet(bodyText, bodySnippetIdx);
      }
    }

    return { entry, score: totalScore, snippetText, headingId };
  }

  function syncKbdSelection() {
    const items = Array.from(els.navTree.querySelectorAll('.nav-item-link'));
    items.forEach((el, idx) => {
      const selected = idx === state.kbdSearchIdx;
      el.classList.toggle('is-kbd-selected', selected);
      if (selected) {
        el.scrollIntoView({ block: 'nearest' });
      }
    });
    return items;
  }

  function renderNavTree(query = '') {
    const rawQuery = query.trim();
    const tokens = rawQuery ? rawQuery.toLowerCase().split(/\s+/).filter(Boolean) : [];
    state.kbdSearchIdx = -1;
    els.navTree.textContent = '';

    const groups = [];
    for (let cIdx = 0; cIdx < state.chapters.length; cIdx += 1) {
      const chapter = state.chapters[cIdx];
      if (!tokens.length) {
        if (chapter.entries.length) {
          groups.push({
            title: chapter.title,
            order: cIdx,
            maxScore: 0,
            items: chapter.entries.map((entry) => ({
              entry,
              score: 0,
              snippetText: '',
              headingId: ''
            }))
          });
        }
        continue;
      }

      const hits = [];
      for (let eIdx = 0; eIdx < chapter.entries.length; eIdx += 1) {
        const res = scoreSearchEntry(chapter.entries[eIdx], tokens);
        if (res) {
          res.order = eIdx;
          hits.push(res);
        }
      }
      if (hits.length) {
        hits.sort((a, b) => (b.score - a.score) || (a.order - b.order));
        groups.push({
          title: chapter.title,
          order: cIdx,
          maxScore: hits[0].score,
          items: hits
        });
      }
    }

    if (tokens.length) {
      groups.sort((a, b) => (b.maxScore - a.maxScore) || (a.order - b.order));
    }

    let matched = 0;
    for (const group of groups) {
      const section = document.createElement('div');
      section.className = 'nav-chapter';

      const heading = document.createElement('div');
      heading.className = 'nav-chapter-title';
      heading.textContent = group.title;
      section.appendChild(heading);

      const ul = document.createElement('ul');
      ul.className = 'nav-list';

      for (const hit of group.items) {
        const { entry, snippetText, headingId } = hit;
        matched += 1;
        const li = document.createElement('li');
        const link = document.createElement('a');
        link.className = 'nav-item-link';
        const cleanHash = headingId ? `#${encodeURIComponent(headingId)}` : '';
        link.href = `?p=${encodeURIComponent(entry.path)}${cleanHash}`;
        link.dataset.path = entry.path;
        if (headingId) link.dataset.hash = headingId;

        if (entry.path === state.currentPath) {
          link.classList.add('is-active');
        }

        const mainCol = document.createElement('span');
        mainCol.className = 'nav-item-main';

        const titleSpan = document.createElement('span');
        titleSpan.className = 'nav-item-title';
        titleSpan.textContent = entry.title;
        mainCol.appendChild(titleSpan);

        if (snippetText) {
          const snippetSpan = document.createElement('span');
          snippetSpan.className = 'nav-match-snippet';
          appendHighlightedText(snippetSpan, snippetText, tokens);
          mainCol.appendChild(snippetSpan);
        }

        link.appendChild(mainCol);

        if (entry.badgeKind) {
          link.appendChild(createStatusBadgeEl(entry.badgeKind, entry.badgeDate));
        }

        link.addEventListener('click', (e) => {
          if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
          e.preventDefault();
          closeDrawer();
          navigateTo(entry.path, headingId || '');
        });

        li.appendChild(link);
        ul.appendChild(li);
      }

      section.appendChild(ul);
      els.navTree.appendChild(section);
    }

    if (matched === 0) {
      const empty = document.createElement('div');
      empty.className = 'nav-empty';
      empty.textContent = rawQuery ? `No guides match "${rawQuery}".` : 'No entries found.';
      els.navTree.appendChild(empty);
    }
  }

  function updateActiveNav() {
    els.homeLink.classList.toggle('is-active', state.currentPath === 'README.md');
    for (const link of els.navTree.querySelectorAll('.nav-item-link')) {
      link.classList.toggle('is-active', link.dataset.path === state.currentPath);
    }
  }

  function parseInputsSpec(spec) {
    const items = [];
    const re = /([A-Za-z0-9_]+)\s*=\s*"([^"]*)"/g;
    let m;
    while ((m = re.exec(spec)) !== null) {
      const key = m[1];
      const rawVal = m[2];
      const pipe = rawVal.indexOf('|');
      if (pipe === -1) {
        items.push({ key, label: rawVal.trim() || key, defaultValue: '' });
      } else {
        items.push({
          key,
          label: rawVal.slice(0, pipe).trim() || key,
          defaultValue: rawVal.slice(pipe + 1)
        });
      }
    }
    return items;
  }

  function preprocessMarkdown(md) {
    const lines = md.split(/\r?\n/);
    const out = [];
    const hooks = new Map();
    let fenceChar = '';
    let fenceLen = 0;
    let pendingInputs = [];
    let pendingCopyLines = false;
    let nextHookId = 1;

    for (const line of lines) {
      if (fenceLen > 0) {
        out.push(line);
        const closeMatch = line.match(/^\s*(`{3,}|~{3,})\s*$/);
        if (closeMatch && closeMatch[1][0] === fenceChar && closeMatch[1].length >= fenceLen) {
          fenceLen = 0;
          fenceChar = '';
        }
        continue;
      }

      const inputsMatch = line.match(/^\s*<!--\s*inputs:\s*(.*?)\s*-->\s*$/i);
      if (inputsMatch) {
        const parsed = parseInputsSpec(inputsMatch[1]);
        if (parsed.length) pendingInputs = pendingInputs.concat(parsed);
        continue;
      }

      if (/^\s*<!--\s*copy:\s*lines\s*-->\s*$/i.test(line)) {
        pendingCopyLines = true;
        continue;
      }

      const openMatch = line.match(/^(\s*)(`{3,}|~{3,})(.*)$/);
      if (openMatch) {
        const indent = openMatch[1];
        const ticks = openMatch[2];
        const info = openMatch[3];
        if (ticks[0] !== '`' || !info.includes('`')) {
          fenceChar = ticks[0];
          fenceLen = ticks.length;
          if (pendingInputs.length > 0 || pendingCopyLines) {
            const id = String(nextHookId++);
            hooks.set(id, { inputs: pendingInputs, copyLines: pendingCopyLines });
            pendingInputs = [];
            pendingCopyLines = false;
            const sep = info.trim() ? ' ' : '';
            out.push(`${indent}${ticks}${info}${sep}__mg${id}`);
          } else {
            out.push(line);
          }
          continue;
        }
      }

      if (line.trim() !== '') {
        pendingInputs = [];
        pendingCopyLines = false;
      }
      out.push(line);
    }

    return { markdown: out.join('\n'), hooks };
  }

  function ensureMarkedConfigured() {
    if (state.markedConfigured) return;
    const renderer = {
      heading({ tokens, depth }) {
        const rawText = decodeHtmlEntities(extractTokenText(tokens));
        const id = slugifyGithub(rawText, state.slugCounts);
        const inner = this.parser.parseInline(tokens);
        return `<h${depth} id="${escapeHtml(id)}">${inner}</h${depth}>\n`;
      },
      code({ text, lang }) {
        const rawLang = (lang || '').trim();
        const hookMatch = rawLang.match(/^(.*?)\s*__mg(\d+)$/);
        const cleanLang = hookMatch ? hookMatch[1].trim() : rawLang;
        const hookAttr = hookMatch ? ` data-hook-id="${hookMatch[2]}"` : '';
        return `<div class="code-slot"${hookAttr} data-lang="${escapeHtml(cleanLang)}"><pre><code>${escapeHtml(text)}</code></pre></div>\n`;
      }
    };
    window.marked.use({
      gfm: true,
      breaks: false,
      renderer
    });
    state.markedConfigured = true;
  }

  function renderMarkdownWithMarked(preprocessedMd) {
    ensureMarkedConfigured();
    state.slugCounts = new Map();
    return window.marked.parse(preprocessedMd);
  }

  async function copyTextToClipboard(text, btn) {
    let ok = false;
    if (navigator.clipboard && window.isSecureContext) {
      try {
        await navigator.clipboard.writeText(text);
        ok = true;
      } catch {
        ok = false;
      }
    }
    if (!ok) {
      const host = btn?.closest('dialog[open]') || document.body;
      const ta = document.createElement('textarea');
      ta.value = text;
      ta.setAttribute('readonly', '');
      ta.style.cssText = 'position:fixed;top:0;left:0;width:1px;height:1px;padding:0;border:0;opacity:0;font-size:16px;';
      host.appendChild(ta);
      ta.focus({ preventScroll: true });
      ta.select();
      ta.setSelectionRange(0, text.length);
      try {
        ok = document.execCommand('copy');
      } catch {
        ok = false;
      }
      ta.remove();
    }
    if (btn) {
      const original = btn.dataset.origLabel || btn.textContent;
      btn.dataset.origLabel = original;
      btn.classList.remove('is-copied', 'is-failed');
      if (ok) {
        btn.textContent = 'Copied ✓';
        btn.classList.add('is-copied');
      } else {
        btn.textContent = 'Copy failed';
        btn.classList.add('is-failed');
      }
      window.clearTimeout(btn._copyTimer);
      btn._copyTimer = window.setTimeout(() => {
        btn.textContent = original;
        btn.classList.remove('is-copied', 'is-failed');
      }, 1600);
    }
  }

  function stripOuterQuotes(raw) {
    const trimmed = raw.trim();
    if (
      trimmed.length >= 2 &&
      ((trimmed[0] === '"' && trimmed[trimmed.length - 1] === '"') ||
        (trimmed[0] === "'" && trimmed[trimmed.length - 1] === "'"))
    ) {
      return trimmed.slice(1, -1);
    }
    return raw;
  }

  function substituteTemplate(template, inputs, values) {
    let result = template;
    for (const def of inputs) {
      const val = values.get(def.key) ?? '';
      if (val === '') continue;
      const token = `<${def.key}>`;
      const escaped = token.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const re = new RegExp(`(["'])${escaped}\\1|${escaped}`, 'g');
      const unwrapped = stripOuterQuotes(val);
      result = result.replace(re, (_, quote) => (quote ? `${quote}${unwrapped}${quote}` : val));
    }
    return result;
  }

  function hasSingleQuoteHazard(template, inputs, values) {
    const singleSpanRe = /'([^'\n]*)'/g;
    let m;
    while ((m = singleSpanRe.exec(template)) !== null) {
      const span = m[1];
      for (const def of inputs) {
        const raw = values.get(def.key) ?? '';
        const effective = span === `<${def.key}>` ? stripOuterQuotes(raw) : raw;
        if (span.includes(`<${def.key}>`) && effective.includes("'")) {
          return true;
        }
      }
    }
    return false;
  }

  function hydrateCodeSlot(slot, hooks) {
    const hookId = slot.dataset.hookId;
    const lang = slot.dataset.lang || '';
    const rawCode = slot.querySelector('code')?.textContent || '';
    const hook = hookId ? hooks.get(hookId) : null;
    const inputs = hook ? hook.inputs : [];
    const copyLines = hook ? hook.copyLines : false;

    const group = document.createElement('div');
    group.className = 'code-block-group';
    if (inputs.length > 0) group.classList.add('has-inputs');

    const values = new Map();
    for (const def of inputs) {
      values.set(def.key, def.defaultValue);
    }

    let warnEl = null;
    const inputEls = [];

    if (inputs.length > 0) {
      const bar = document.createElement('div');
      bar.className = 'input-bar';

      for (const def of inputs) {
        const field = document.createElement('div');
        field.className = 'input-field';

        const inputId = `mg-in-${Math.random().toString(36).slice(2, 9)}`;
        const label = document.createElement('label');
        label.setAttribute('for', inputId);
        label.textContent = def.label;

        const input = document.createElement('input');
        input.type = 'text';
        input.id = inputId;
        input.value = def.defaultValue;
        input.placeholder = `<${def.key}>`;
        input.spellcheck = false;
        input.autocomplete = 'off';

        input.addEventListener('input', () => {
          values.set(def.key, input.value);
          syncOutputs();
        });

        field.appendChild(label);
        field.appendChild(input);
        bar.appendChild(field);
        inputEls.push({ def, input });
      }

      const actions = document.createElement('div');
      actions.className = 'input-actions';

      warnEl = document.createElement('span');
      warnEl.className = 'input-warn';
      warnEl.textContent = "Note: value contains ' inside a '...' shell argument";
      warnEl.hidden = true;

      const resetBtn = document.createElement('button');
      resetBtn.type = 'button';
      resetBtn.className = 'input-reset-btn';
      resetBtn.textContent = 'Reset';
      resetBtn.addEventListener('click', () => {
        for (const { def, input } of inputEls) {
          input.value = def.defaultValue;
          values.set(def.key, def.defaultValue);
        }
        syncOutputs();
      });

      actions.appendChild(warnEl);
      actions.appendChild(resetBtn);
      bar.appendChild(actions);
      group.appendChild(bar);
    }

    const wrap = document.createElement('div');
    wrap.className = 'code-wrap';

    const head = document.createElement('div');
    head.className = 'code-head';
    const langSpan = document.createElement('span');
    langSpan.className = 'code-lang';
    langSpan.textContent = lang || 'text';
    head.appendChild(langSpan);

    let liveCodeEl = null;
    const lineEntries = [];

    if (!copyLines) {
      const copyBtn = document.createElement('button');
      copyBtn.type = 'button';
      copyBtn.className = 'copy-btn';
      copyBtn.textContent = 'Copy';
      copyBtn.addEventListener('click', () => {
        const text = substituteTemplate(rawCode, inputs, values);
        copyTextToClipboard(text, copyBtn);
      });
      head.appendChild(copyBtn);
      wrap.appendChild(head);

      const pre = document.createElement('pre');
      liveCodeEl = document.createElement('code');
      pre.appendChild(liveCodeEl);
      wrap.appendChild(pre);
    } else {
      const hint = document.createElement('span');
      hint.className = 'code-lang';
      hint.textContent = 'Per-line copy';
      head.appendChild(hint);
      wrap.appendChild(head);

      const linesBox = document.createElement('div');
      linesBox.className = 'code-lines';

      const splitLines = rawCode.replace(/\n$/, '').split(/\r?\n/);
      for (const rawLine of splitLines) {
        const trimmed = rawLine.trim();
        if (!trimmed) continue;

        if (trimmed.startsWith('#')) {
          const commentDiv = document.createElement('div');
          commentDiv.className = 'cmd-comment';
          commentDiv.textContent = rawLine;
          linesBox.appendChild(commentDiv);
          continue;
        }

        const row = document.createElement('div');
        row.className = 'cmd-row';

        const cmdCode = document.createElement('code');
        cmdCode.className = 'cmd-text';

        const lineCopyBtn = document.createElement('button');
        lineCopyBtn.type = 'button';
        lineCopyBtn.className = 'copy-btn';
        lineCopyBtn.textContent = 'Copy';
        lineCopyBtn.addEventListener('click', () => {
          const text = substituteTemplate(rawLine, inputs, values);
          copyTextToClipboard(text, lineCopyBtn);
        });

        row.appendChild(cmdCode);
        row.appendChild(lineCopyBtn);
        linesBox.appendChild(row);
        lineEntries.push({ rawLine, cmdCode });
      }

      wrap.appendChild(linesBox);
    }

    const renderCode = (el, plain) => {
      if (window.mgHighlight && typeof window.mgHighlight.highlight === 'function') {
        el.innerHTML = window.mgHighlight.highlight(plain, lang);
      } else {
        el.textContent = plain;
      }
    };

    function syncOutputs() {
      if (warnEl) {
        warnEl.hidden = !hasSingleQuoteHazard(rawCode, inputs, values);
      }
      if (liveCodeEl) {
        renderCode(liveCodeEl, substituteTemplate(rawCode, inputs, values));
      }
      for (const item of lineEntries) {
        renderCode(item.cmdCode, substituteTemplate(item.rawLine, inputs, values));
      }
    }

    syncOutputs();
    group.appendChild(wrap);
    slot.replaceWith(group);
  }

  function enhanceCallouts(root) {
    for (const bq of root.querySelectorAll('blockquote')) {
      const firstP = bq.firstElementChild;
      if (!firstP || firstP.tagName !== 'P') continue;

      const firstNode = firstP.firstChild;
      if (!firstNode || firstNode.nodeType !== Node.TEXT_NODE) continue;

      const m = firstNode.nodeValue.match(CALLOUT_RE);
      if (!m) continue;

      const type = m[1].toLowerCase();
      const meta = CALLOUT_META[type];
      if (!meta) continue;

      firstNode.nodeValue = firstNode.nodeValue.slice(m[0].length);
      if (!firstP.textContent.trim() && firstP.children.length === 0) {
        firstP.remove();
      } else if (firstP.firstChild && firstP.firstChild.tagName === 'BR') {
        firstP.firstChild.remove();
      }

      const card = document.createElement('div');
      card.className = `callout callout-${type}`;

      const titleDiv = document.createElement('div');
      titleDiv.className = 'callout-title';
      titleDiv.innerHTML = `${meta.icon}<span>${meta.label}</span>`;

      const bodyDiv = document.createElement('div');
      bodyDiv.className = 'callout-body';
      while (bq.firstChild) {
        bodyDiv.appendChild(bq.firstChild);
      }

      card.appendChild(titleDiv);
      card.appendChild(bodyDiv);
      bq.replaceWith(card);
    }
  }

  function injectHomeNewBadges(root) {
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_COMMENT);
    const addedMatches = [];
    const updatedMatches = [];
    const parentsWithActiveAdded = new Set();
    let node;

    while ((node = walker.nextNode())) {
      const addedM = node.nodeValue.match(COMMENT_ADDED_RE);
      if (addedM && isWithinWindow(addedM[1], NEW_WINDOW_DAYS)) {
        addedMatches.push({ node, dateStr: addedM[1] });
        if (node.parentNode) parentsWithActiveAdded.add(node.parentNode);
        continue;
      }
      const updatedM = node.nodeValue.match(COMMENT_UPDATED_RE);
      if (updatedM && isWithinWindow(updatedM[1], UPD_WINDOW_DAYS)) {
        updatedMatches.push({ node, dateStr: updatedM[1] });
      }
    }

    for (const { node: commentNode, dateStr } of addedMatches) {
      commentNode.replaceWith(createStatusBadgeEl('new', dateStr));
    }
    for (const { node: commentNode, dateStr } of updatedMatches) {
      if (commentNode.parentNode && parentsWithActiveAdded.has(commentNode.parentNode)) {
        continue;
      }
      commentNode.replaceWith(createStatusBadgeEl('updated', dateStr));
    }
  }

  function isTopNavParagraph(el) {
    if (!el || el.tagName !== 'P') return false;
    let hasNavLink = false;
    for (const node of el.childNodes) {
      if (node.nodeType === Node.TEXT_NODE) {
        if (!/^[\s\u00a0·|•/–—-]*$/.test(node.nodeValue || '')) return false;
      } else if (node.nodeType === Node.ELEMENT_NODE && node.tagName === 'A') {
        const href = (node.getAttribute('href') || '').trim();
        if (!/(?:^|\/)README\.md$/i.test(href) && !/^https:\/\/rishabhkrmahato\.github\.io\/my-gists\/\?p=/i.test(href)) {
          return false;
        }
        hasNavLink = true;
      } else {
        return false;
      }
    }
    return hasNavLink;
  }

  function enhanceArticle(root, currentPath, hooks) {
    enhanceCallouts(root);

    if (currentPath !== 'README.md') {
      const firstP = root.firstElementChild;
      if (isTopNavParagraph(firstP)) {
        firstP.remove();
      }
    } else {
      injectHomeNewBadges(root);
    }

    for (const table of root.querySelectorAll('table')) {
      if (table.parentElement && table.parentElement.classList.contains('table-wrap')) continue;
      const wrap = document.createElement('div');
      wrap.className = 'table-wrap';
      table.replaceWith(wrap);
      wrap.appendChild(table);
    }

    for (const img of root.querySelectorAll('img')) {
      const rawSrc = img.getAttribute('src');
      if (!rawSrc || /^(https?:|data:|blob:)/i.test(rawSrc) || rawSrc.startsWith('#')) continue;
      const rel = normalizeRepoPath(rawSrc, currentPath);
      if (rel) {
        img.setAttribute('src', rel);
      }
    }

    if (currentPath === 'README.md') {
      const bannerImg = root.querySelector('picture img[src$="banner.svg"], picture img[src$="banner-light.svg"]');
      if (bannerImg) {
        const pic = bannerImg.closest('picture');
        if (pic) {
          for (const source of pic.querySelectorAll('source')) {
            source.remove();
          }
        }
        bannerImg.dataset.themeBanner = '1';
        syncCoverBanner();
        if (!state.bannerPreloaded) {
          state.bannerPreloaded = true;
          const current = document.documentElement.dataset.theme === 'light' ? 'light' : 'dark';
          new Image().src = current === 'light' ? 'assets/banner.svg' : 'assets/banner-light.svg';
        }
      }
    }

    for (const a of root.querySelectorAll('a')) {
      const rawHref = a.getAttribute('href');
      if (!rawHref) continue;

      if (rawHref.startsWith('#')) {
        a.addEventListener('click', (e) => {
          if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
          const targetId = safeDecode(rawHref.slice(1));
          const targetEl = document.getElementById(targetId);
          if (targetEl) {
            e.preventDefault();
            revealTarget(targetEl);
            targetEl.scrollIntoView({ behavior: scrollBehavior() });
            const base = currentPath === 'README.md'
              ? location.pathname
              : `${location.pathname}?p=${encodeURIComponent(currentPath)}`;
            const nextHashStr = `#${encodeURIComponent(targetId)}`;
            if (location.hash !== nextHashStr) {
              history.pushState({ path: currentPath }, '', `${base}${nextHashStr}`);
            }
          }
        });
        continue;
      }

      if (/^https?:\/\//i.test(rawHref)) {
        if (currentPath === 'README.md' && /^https:\/\/drrkm\.pages\.dev\/gists\/?$/i.test(rawHref) && !a.querySelector('img')) {
          a.replaceWith(document.createTextNode(a.textContent || ''));
          continue;
        }
        a.target = '_blank';
        a.rel = 'noopener noreferrer';
        continue;
      }

      if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(rawHref)) {
        if (/^javascript:/i.test(rawHref.trim())) {
          a.removeAttribute('href');
        }
        continue;
      }

      const hashIdx = rawHref.indexOf('#');
      const pathPart = hashIdx === -1 ? rawHref : rawHref.slice(0, hashIdx);
      const hashPart = hashIdx === -1 ? '' : rawHref.slice(hashIdx + 1);
      const rel = normalizeRepoPath(pathPart, currentPath);

      if (!rel) {
        a.removeAttribute('href');
        continue;
      }

      if (pathPart.endsWith('/')) {
        a.href = `${REPO_WEB}/tree/main/${rel.replace(/\/+$/, '')}`;
        a.target = '_blank';
        a.rel = 'noopener noreferrer';
        continue;
      }

      if (/\.md$/i.test(rel)) {
        const cleanHash = hashPart ? `#${hashPart}` : '';
        a.href = rel === 'README.md'
          ? (cleanHash ? `./${cleanHash}` : './')
          : `?p=${encodeURIComponent(rel)}${cleanHash}`;
        a.addEventListener('click', (e) => {
          if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
          e.preventDefault();
          navigateTo(rel, hashPart);
        });
        continue;
      }

      if (/^one-offs\/[^/]+\/[^/]+\.html$/i.test(rel)) {
        a.href = rel;
        a.target = '_blank';
        a.rel = 'noopener noreferrer';
        continue;
      }

      if (isCodeViewerFile(rel)) {
        a.href = `${REPO_WEB}/blob/main/${rel}`;
        a.addEventListener('click', (e) => {
          if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
          e.preventDefault();
          openFileModal(rel);
        });
        continue;
      }

      a.href = `${REPO_WEB}/blob/main/${rel}`;
      a.target = '_blank';
      a.rel = 'noopener noreferrer';
    }

    for (const slot of root.querySelectorAll('.code-slot')) {
      hydrateCodeSlot(slot, hooks);
    }
  }

  function updateOneOffBar(currentPath, root = null) {
    const m = currentPath.match(/^one-offs\/([^/]+)\/README\.md$/);
    if (!m) {
      els.oneOffBar.hidden = true;
      return;
    }
    const slug = m[1];
    let htmlPath = `one-offs/${slug}/${slug}.html`;
    if (root) {
      const prefix = `one-offs/${slug}/`;
      const links = Array.from(root.querySelectorAll('a[href]'))
        .map((a) => a.getAttribute('href') || '')
        .filter((h) => h.startsWith(prefix) && /\.html$/i.test(h) && !h.slice(prefix.length).includes('/'));
      if (links.length && !links.includes(htmlPath)) {
        htmlPath = links[0];
      }
    }
    const fileName = htmlPath.split('/').pop() || `${slug}.html`;
    els.oneOffLaunch.href = htmlPath;
    els.oneOffDownload.href = htmlPath;
    els.oneOffDownload.setAttribute('download', fileName);
    els.oneOffBar.hidden = false;
  }

  function clearTocScrollSpy() {
    if (state.tocScrollHandler) {
      window.removeEventListener('scroll', state.tocScrollHandler);
      state.tocScrollHandler = null;
    }
    state.tocUpdateFn = null;
  }

  function buildToc(root, currentPath) {
    clearTocScrollSpy();
    els.tocList.textContent = '';

    const headings = Array.from(root.querySelectorAll('h2[id], h3[id]'));
    if (currentPath === 'README.md' || headings.length < 2) {
      state.tocHasHeadings = false;
      syncTocVisibility();
      return;
    }

    const linkMap = new Map();
    for (const h of headings) {
      const link = document.createElement('a');
      link.className = `toc-link${h.tagName === 'H3' ? ' is-h3' : ''}`;
      link.href = `#${encodeURIComponent(h.id)}`;
      link.textContent = h.textContent.trim();
      link.addEventListener('click', (e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
        e.preventDefault();
        revealTarget(h);
        h.scrollIntoView({ behavior: scrollBehavior() });
        const base = currentPath === 'README.md'
          ? location.pathname
          : `${location.pathname}?p=${encodeURIComponent(currentPath)}`;
        const nextHashStr = `#${encodeURIComponent(h.id)}`;
        if (location.hash !== nextHashStr) {
          history.pushState({ path: currentPath }, '', `${base}${nextHashStr}`);
        }
      });
      els.tocList.appendChild(link);
      linkMap.set(h.id, link);
    }

    state.tocHasHeadings = true;
    syncTocVisibility();

    let ticking = false;
    const updateActiveToc = () => {
      ticking = false;
      const topbarH = els.topbar ? els.topbar.getBoundingClientRect().height : 54;
      const cutoff = topbarH + 28;
      let active = headings[0];

      if (window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 4) {
        active = headings[headings.length - 1];
      } else {
        for (const h of headings) {
          if (h.getBoundingClientRect().top <= cutoff) {
            active = h;
          } else {
            break;
          }
        }
      }

      for (const [id, link] of linkMap.entries()) {
        link.classList.toggle('is-active', id === active.id);
      }
    };

    const onScroll = () => {
      if (ticking) return;
      ticking = true;
      window.requestAnimationFrame(updateActiveToc);
    };

    state.tocScrollHandler = onScroll;
    state.tocUpdateFn = updateActiveToc;
    window.addEventListener('scroll', onScroll, { passive: true });
    updateActiveToc();
  }

  function buildPager(currentPath) {
    els.pager.textContent = '';
    if (currentPath === 'README.md' || state.entries.length === 0) {
      els.pager.hidden = true;
      return;
    }

    const idx = state.entries.findIndex((e) => e.path === currentPath);
    if (idx === -1) {
      els.pager.hidden = true;
      return;
    }

    const prev = idx > 0 ? state.entries[idx - 1] : null;
    const next = idx < state.entries.length - 1 ? state.entries[idx + 1] : null;
    if (!prev && !next) {
      els.pager.hidden = true;
      return;
    }

    if (prev) {
      const a = document.createElement('a');
      a.className = 'pager-link is-prev';
      a.href = `?p=${encodeURIComponent(prev.path)}`;
      const dir = document.createElement('span');
      dir.className = 'pager-dir';
      dir.textContent = '← Previous';
      const title = document.createElement('span');
      title.className = 'pager-title';
      title.textContent = prev.title;
      a.appendChild(dir);
      a.appendChild(title);
      a.addEventListener('click', (e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
        e.preventDefault();
        navigateTo(prev.path, '');
      });
      els.pager.appendChild(a);
    }

    if (next) {
      const a = document.createElement('a');
      a.className = 'pager-link is-next';
      a.href = `?p=${encodeURIComponent(next.path)}`;
      const dir = document.createElement('span');
      dir.className = 'pager-dir';
      dir.textContent = 'Next →';
      const title = document.createElement('span');
      title.className = 'pager-title';
      title.textContent = next.title;
      a.appendChild(dir);
      a.appendChild(title);
      a.addEventListener('click', (e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
        e.preventDefault();
        navigateTo(next.path, '');
      });
      els.pager.appendChild(a);
    }

    els.pager.hidden = false;
  }

  async function fetchRepoText(relPath) {
    if (FILE_CACHE.has(relPath)) {
      return FILE_CACHE.get(relPath);
    }
    const res = await fetch(`./${relPath}`);
    if (!res.ok) {
      throw new Error(`HTTP ${res.status}`);
    }
    const text = await res.text();
    FILE_CACHE.set(relPath, text);
    return text;
  }

  function updateReadProgress() {
    if (!els.readProgress || els.readProgress.hidden) return;
    const max = document.documentElement.scrollHeight - window.innerHeight;
    const pct = max > 0 ? Math.min(1, Math.max(0, window.scrollY / max)) : 0;
    els.readProgress.style.setProperty('--read-progress', pct.toFixed(4));
  }

  function clearContentEnter() {
    if (state.enterEndHandler) {
      els.content.removeEventListener('animationend', state.enterEndHandler);
      state.enterEndHandler = null;
    }
    els.content.classList.remove('is-entering');
  }

  function triggerContentEnter() {
    if (prefersReducedMotion()) {
      clearContentEnter();
      return;
    }
    clearContentEnter();
    void els.content.offsetWidth;
    const onAnimationEnd = (e) => {
      if (e.target !== els.content) return;
      els.content.classList.remove('is-entering');
      els.content.removeEventListener('animationend', onAnimationEnd);
      if (state.enterEndHandler === onAnimationEnd) {
        state.enterEndHandler = null;
      }
    };
    state.enterEndHandler = onAnimationEnd;
    els.content.addEventListener('animationend', onAnimationEnd);
    els.content.classList.add('is-entering');
  }

  async function loadDoc(relPath, hash = '') {
    const token = ++state.renderId;
    state.currentPath = relPath;
    updateActiveNav();

    const isHome = relPath === 'README.md';
    els.docBar.hidden = isHome;
    if (els.readProgress) {
      els.readProgress.hidden = true;
      els.readProgress.style.setProperty('--read-progress', '0');
    }
    clearContentEnter();
    if (!isHome) {
      els.docPath.textContent = relPath;
    }

    if (els.topbarGithub) {
      els.topbarGithub.href = isHome ? REPO_WEB : `${REPO_WEB}/blob/main/${relPath}`;
      const ghTitle = isHome ? 'View repository on GitHub' : `View ${relPath} on GitHub`;
      els.topbarGithub.title = ghTitle;
      els.topbarGithub.setAttribute('aria-label', ghTitle);
    }

    if (els.footerMeta) {
      if (isHome) {
        els.footerMeta.textContent = 'Field Manual · Zero bloat · Native tools';
      } else {
        const entry = state.entries.find((e) => e.path === relPath);
        els.footerMeta.textContent = entry
          ? `${entry.chapterTitle} · Field Manual`
          : `${relPath} · Field Manual`;
      }
    }

    updateOneOffBar(relPath);
    els.content.innerHTML = '<div class="loading-state">Loading…</div>';

    try {
      const rawMd = await fetchRepoText(relPath);
      if (token !== state.renderId) return;

      const { markdown, hooks } = preprocessMarkdown(rawMd);
      const html = renderMarkdownWithMarked(markdown);
      els.content.innerHTML = html;

      enhanceArticle(els.content, relPath, hooks);
      updateOneOffBar(relPath, els.content);
      buildToc(els.content, relPath);
      buildPager(relPath);

      const heading = els.content.querySelector('h1');
      document.title = isHome
        ? 'my-gists — Field Manual, Scripts & Configs'
        : `${heading ? heading.textContent.trim() : relPath} — my-gists`;

      if (hash) {
        const cleanHash = safeDecode(hash);
        const target = document.getElementById(cleanHash);
        if (target) {
          revealTarget(target);
          target.scrollIntoView({ behavior: 'auto' });
        } else {
          window.scrollTo(0, 0);
        }
      } else {
        window.scrollTo(0, 0);
      }
      if (els.readProgress) {
        els.readProgress.hidden = isHome;
        els.readProgress.style.setProperty('--read-progress', '0');
        updateReadProgress();
      }
      if (state.tocUpdateFn) state.tocUpdateFn();
      triggerContentEnter();
    } catch (err) {
      if (token !== state.renderId) return;
      clearTocScrollSpy();
      state.tocHasHeadings = false;
      syncTocVisibility();
      if (els.readProgress) {
        els.readProgress.hidden = true;
        els.readProgress.style.setProperty('--read-progress', '0');
      }
      clearContentEnter();
      els.pager.hidden = true;
      els.content.textContent = '';

      const box = document.createElement('div');
      box.className = 'error-state';
      const strong = document.createElement('strong');
      strong.textContent = `Could not load ${relPath}`;
      const p = document.createElement('p');
      p.textContent = `${err && err.message ? err.message : 'Fetch error'}. `;
      const gh = document.createElement('a');
      gh.href = `${REPO_WEB}/blob/main/${relPath}`;
      gh.target = '_blank';
      gh.rel = 'noopener noreferrer';
      gh.textContent = 'View file on GitHub ↗';
      p.appendChild(gh);
      box.appendChild(strong);
      box.appendChild(p);
      els.content.appendChild(box);
    }
  }

  function scrollToPageHash(hash = '') {
    if (hash) {
      const target = document.getElementById(safeDecode(hash));
      if (target) {
        revealTarget(target);
        target.scrollIntoView({ behavior: scrollBehavior() });
      }
    } else {
      window.scrollTo({ top: 0, behavior: scrollBehavior() });
    }
    state.tocUpdateFn?.();
  }

  function navigateTo(relPath, hash = '') {
    const cleanHash = hash ? `#${encodeURIComponent(safeDecode(hash))}` : '';
    const nextUrl = relPath === 'README.md'
      ? `${location.pathname}${cleanHash}`
      : `${location.pathname}?p=${encodeURIComponent(relPath)}${cleanHash}`;
    if (nextUrl !== location.pathname + location.search + location.hash) {
      history.pushState({ path: relPath }, '', nextUrl);
    }
    if (relPath === state.currentPath && !els.content.querySelector('.error-state')) {
      scrollToPageHash(hash);
      return;
    }
    loadDoc(relPath, hash);
  }

  async function openFileModal(relPath) {
    const fileName = relPath.split('/').pop() || relPath;
    const ghUrl = `${REPO_WEB}/blob/main/${relPath}`;

    if (typeof els.fileModal.showModal !== 'function') {
      window.open(ghUrl, '_blank', 'noopener,noreferrer');
      return;
    }

    const reqId = ++state.modalRequestId;
    state.modalText = '';
    els.fileModalName.textContent = fileName;
    els.fileModalPath.textContent = relPath;
    els.fileModalMeta.textContent = 'Loading…';
    els.fileModalCode.textContent = 'Loading…';
    els.fileModalGithub.href = ghUrl;
    els.fileModalDownload.href = relPath;
    els.fileModalDownload.setAttribute('download', fileName);
    els.fileModalCopy.disabled = true;

    if (!els.fileModal.open) els.fileModal.showModal();

    try {
      const text = await fetchRepoText(relPath);
      if (reqId !== state.modalRequestId || !els.fileModal.open) return;
      state.modalText = text;

      const lines = text === '' ? 0 : text.split(/\r?\n/).length;
      const kb = (new Blob([text]).size / 1024).toFixed(1);

      els.fileModalMeta.textContent = `${lines} lines · ${kb} KB`;
      const modalLang = window.mgHighlight && typeof window.mgHighlight.langFromPath === 'function'
        ? window.mgHighlight.langFromPath(relPath)
        : '';
      if (modalLang && text.length <= 120000 && typeof window.mgHighlight.highlight === 'function') {
        els.fileModalCode.innerHTML = window.mgHighlight.highlight(text, modalLang);
      } else {
        els.fileModalCode.textContent = text;
      }
      els.fileModalCopy.disabled = false;
    } catch {
      if (reqId !== state.modalRequestId || !els.fileModal.open) return;
      els.fileModalMeta.textContent = 'Load failed';
      els.fileModalCode.textContent = 'Could not load file preview. Use the GitHub button above to view it.';
    }
  }

  function syncCoverBanner(theme = document.documentElement.dataset.theme === 'light' ? 'light' : 'dark') {
    if (!els.content) return;
    const target = theme === 'light' ? 'assets/banner-light.svg' : 'assets/banner.svg';
    for (const img of els.content.querySelectorAll('img[data-theme-banner]')) {
      if (img.getAttribute('src') !== target) {
        img.setAttribute('src', target);
      }
    }
  }

  function syncThemeButton() {
    const current = document.documentElement.dataset.theme === 'light' ? 'light' : 'dark';
    els.themeToggle.setAttribute(
      'aria-label',
      current === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'
    );
    const chromeBg = getComputedStyle(document.documentElement).getPropertyValue('--chrome-bg').trim();
    if (els.themeColorMeta && chromeBg) {
      els.themeColorMeta.setAttribute('content', chromeBg);
    }
    syncCoverBanner(current);
  }

  function initThemeControls() {
    syncThemeButton();

    window.matchMedia('(prefers-color-scheme: light)').addEventListener('change', (e) => {
      let saved = null;
      try { saved = localStorage.getItem('mg-theme'); } catch {}
      if (saved === 'dark' || saved === 'light') return;
      document.documentElement.dataset.theme = e.matches ? 'light' : 'dark';
      syncThemeButton();
    });

    let themeTxId = 0, fadeTimer = null;
    els.themeToggle.addEventListener('click', () => {
      const next = document.documentElement.dataset.theme === 'light' ? 'dark' : 'light';
      const apply = () => {
        document.documentElement.dataset.theme = next;
        try { localStorage.setItem('mg-theme', next); } catch {}
        syncThemeButton();
      };
      const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
      if (!reduced && typeof document.startViewTransition === 'function') {
        document.documentElement.classList.remove('theme-fading');
        const id = ++themeTxId;
        document.documentElement.dataset.themeSweep = '1';
        document.startViewTransition(apply).finished.catch(() => {}).finally(() => {
          if (themeTxId === id) delete document.documentElement.dataset.themeSweep;
        });
      } else if (!reduced) {
        document.documentElement.classList.add('theme-fading');
        apply();
        window.clearTimeout(fadeTimer);
        fadeTimer = window.setTimeout(() => document.documentElement.classList.remove('theme-fading'), 240);
      } else { apply(); }
    });
  }

  function readTocPreference() {
    try {
      const saved = localStorage.getItem('mg-toc');
      return saved !== 'hidden' && saved !== 'false' && saved !== '0';
    } catch {
      return true;
    }
  }

  function syncTocVisibility() {
    const showToc = state.tocHasHeadings && state.tocVisible;
    if (els.tocToggle) {
      els.tocToggle.hidden = !state.tocHasHeadings;
      els.tocToggle.setAttribute('aria-expanded', String(showToc));
      els.tocToggle.setAttribute('aria-label', showToc ? 'Hide outline' : 'Show outline');
    }
    if (els.tocPane) {
      els.tocPane.hidden = !showToc;
    }
    if (els.layout) {
      els.layout.classList.toggle('has-toc', showToc);
    }
  }

  function toggleToc() {
    if (!state.tocHasHeadings) return;
    state.tocVisible = !state.tocVisible;
    try {
      localStorage.setItem('mg-toc', state.tocVisible ? 'visible' : 'hidden');
    } catch {
      // Ignore storage restriction
    }
    syncTocVisibility();
    updateReadProgress();
    if (state.tocVisible && state.tocUpdateFn) {
      state.tocUpdateFn();
    }
  }

  function setDrawer(isOpen) {
    const shouldReturnFocus = !isOpen && els.sidebar.contains(document.activeElement);
    els.sidebar.classList.toggle('is-open', isOpen);
    els.sidebar.inert = !isOpen;
    els.backdrop.hidden = !isOpen;
    els.navToggle.setAttribute('aria-expanded', String(isOpen));
    document.body.classList.toggle('drawer-open', isOpen);
    if (shouldReturnFocus) {
      els.navToggle.focus();
    }
  }

  function openDrawer() {
    setDrawer(true);
  }

  function closeDrawer() {
    setDrawer(false);
  }

  function toggleDrawer() {
    setDrawer(!els.sidebar.classList.contains('is-open'));
  }

  function openDrawerSearch() {
    openDrawer();
    els.searchInput.focus();
    els.searchInput.select();
    ensureSearchIndex();
  }

  function isShortcutBlocked() {
    const active = document.activeElement;
    const tag = active?.tagName;
    return tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || Boolean(active?.isContentEditable) || els.fileModal.open;
  }

  function initChromeControls() {
    initThemeControls();
    setDrawer(false);
    state.tocVisible = readTocPreference();
    syncTocVisibility();

    els.navToggle.addEventListener('click', toggleDrawer);
    els.backdrop.addEventListener('click', closeDrawer);
    if (els.tocToggle) {
      els.tocToggle.addEventListener('click', toggleToc);
    }

    let progressTicking = false;
    const scheduleReadProgress = () => {
      if (progressTicking) return;
      progressTicking = true;
      window.requestAnimationFrame(() => {
        progressTicking = false;
        updateReadProgress();
      });
    };
    window.addEventListener('scroll', scheduleReadProgress, { passive: true });
    window.addEventListener('resize', scheduleReadProgress, { passive: true });

    const goHome = (e) => {
      if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
      e.preventDefault();
      closeDrawer();
      navigateTo('README.md', '');
    };
    els.brandHome.addEventListener('click', goHome);
    els.homeLink.addEventListener('click', goHome);
    els.backIndexLink.addEventListener('click', goHome);

    els.searchInput.addEventListener('focus', () => {
      ensureSearchIndex();
    });

    els.searchInput.addEventListener('input', () => {
      const val = els.searchInput.value;
      els.searchClear.hidden = val.length === 0;
      if (val.trim().length >= 2) ensureSearchIndex();
      renderNavTree(val);
    });

    els.searchInput.addEventListener('keydown', (e) => {
      if (e.isComposing) return;
      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
        const items = els.navTree.querySelectorAll('.nav-item-link');
        if (!items.length) return;
        e.preventDefault();
        if (e.key === 'ArrowDown') {
          state.kbdSearchIdx = state.kbdSearchIdx < items.length - 1 ? state.kbdSearchIdx + 1 : 0;
        } else {
          state.kbdSearchIdx = state.kbdSearchIdx > 0 ? state.kbdSearchIdx - 1 : items.length - 1;
        }
        syncKbdSelection();
      } else if (e.key === 'Enter') {
        const items = els.navTree.querySelectorAll('.nav-item-link');
        if (!items.length) return;
        e.preventDefault();
        const target = (state.kbdSearchIdx >= 0 && state.kbdSearchIdx < items.length)
          ? items[state.kbdSearchIdx]
          : items[0];
        if (target) target.click();
      } else if (e.key === 'Escape') {
        e.preventDefault();
        e.stopPropagation();
        if (els.searchInput.value) {
          els.searchInput.value = '';
          els.searchClear.hidden = true;
          renderNavTree('');
        } else {
          els.searchInput.blur();
          if (els.sidebar.classList.contains('is-open')) {
            closeDrawer();
          }
        }
      }
    });

    els.searchClear.addEventListener('click', () => {
      els.searchInput.value = '';
      els.searchClear.hidden = true;
      renderNavTree('');
      els.searchInput.focus();
    });

    els.searchTrigger.addEventListener('click', openDrawerSearch);

    els.fileModalCopy.addEventListener('click', () => {
      copyTextToClipboard(state.modalText, els.fileModalCopy);
    });
    els.fileModalClose.addEventListener('click', () => els.fileModal.close());
    let modalBackdropDown = false;
    els.fileModal.addEventListener('pointerdown', (e) => {
      modalBackdropDown = e.target === els.fileModal;
    });
    els.fileModal.addEventListener('click', (e) => {
      if (e.target === els.fileModal && modalBackdropDown) els.fileModal.close();
      modalBackdropDown = false;
    });

    document.addEventListener('keydown', (e) => {
      if (e.isComposing) return;
      if ((e.metaKey || e.ctrlKey) && !e.altKey && !e.shiftKey && e.key.toLowerCase() === 'k') {
        if (els.fileModal.open) return;
        e.preventDefault();
        openDrawerSearch();
      } else if (!e.ctrlKey && !e.metaKey && !e.altKey && (e.key === '/' || e.key === '[' || e.key === ']')) {
        if (isShortcutBlocked()) return;
        if (e.key === '/') {
          e.preventDefault();
          openDrawerSearch();
        } else if (e.key === '[') {
          e.preventDefault();
          toggleDrawer();
        } else if (e.key === ']' && state.tocHasHeadings && window.innerWidth >= 1120) {
          e.preventDefault();
          toggleToc();
        }
      } else if (e.key === 'Escape' && els.sidebar.classList.contains('is-open')) {
        closeDrawer();
      }
    });
  }

  async function init() {
    initChromeControls();

    if (location.protocol === 'file:') {
      els.fileBanner.hidden = false;
      els.content.textContent = '';
      return;
    }

    if (!window.marked || typeof window.marked.parse !== 'function') {
      els.content.innerHTML = '<div class="error-state"><strong>Parser missing:</strong> Could not initialize <code>site/vendor/marked.min.js</code>.</div>';
      return;
    }

    try {
      const readmeMd = await fetchRepoText('README.md');
      state.readmeHash = fnv1aHex(readmeMd);
      const parsed = parseIndex(readmeMd);
      state.chapters = parsed.chapters;
      state.entries = parsed.entries;
      els.entryCount.textContent = String(parsed.entries.length);
      renderNavTree();
    } catch {
      els.entryCount.textContent = '0';
    }

    const params = new URLSearchParams(location.search);
    const initialPath = validateQueryDocPath(params.get('p'));
    const initialHash = location.hash ? location.hash.slice(1) : '';
    await loadDoc(initialPath, initialHash);

    window.addEventListener('popstate', () => {
      if (els.fileModal.open) els.fileModal.close();
      if (els.sidebar.classList.contains('is-open')) closeDrawer();
      const nextParams = new URLSearchParams(location.search);
      const nextPath = validateQueryDocPath(nextParams.get('p'));
      const nextHash = location.hash ? location.hash.slice(1) : '';
      if (nextPath === state.currentPath && !els.content.querySelector('.error-state')) {
        scrollToPageHash(nextHash);
        return;
      }
      loadDoc(nextPath, nextHash);
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
