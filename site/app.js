(() => {
  'use strict';

  const REPO_WEB = 'https://github.com/rishabhkrmahato/my-gists';
  const NEW_WINDOW_DAYS = 21;
  const LOCAL_ORIGIN = 'https://local.invalid';
  const FILE_CACHE = new Map();

  const EXACT_VIEWER_NAMES = new Set([
    'LICENSE',
    '.bashrc',
    '.bash_profile',
    '.gitattributes',
    '.gitignore'
  ]);

  const VIEWER_EXT_RE = /\.(ps1|py|ahk|js|json|toml|yml|yaml|txt|cmd|bat|sh|css|gitattributes|gitignore)$/i;
  const CALLOUT_RE = /^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\]\s*(?:\r?\n|$)/i;
  const COMMENT_ADDED_RE = /^\s*added:\s*(\d{4}-\d{2}-\d{2})\s*$/;

  const CALLOUT_META = {
    note: { label: 'Note', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z"/></svg>' },
    tip: { label: 'Tip', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.223.264.47.556.673.848.284.411.537.896.621 1.49a.75.75 0 0 1-1.484.211c-.04-.282-.163-.547-.37-.847a8.456 8.456 0 0 0-.542-.68c-.084-.1-.173-.205-.268-.32C3.201 7.75 2.5 6.766 2.5 5.25 2.5 2.31 4.863 0 8 0s5.5 2.31 5.5 5.25c0 1.516-.701 2.5-1.328 3.259-.095.115-.184.22-.268.319-.207.245-.383.453-.541.681-.208.3-.33.565-.37.847a.751.751 0 0 1-1.485-.212c.084-.593.337-1.078.621-1.489.203-.292.45-.584.673-.848.075-.088.147-.173.213-.253.561-.679.985-1.32.985-2.304 0-2.06-1.637-3.75-4-3.75ZM5.75 12h4.5a.75.75 0 0 1 0 1.5h-4.5a.75.75 0 0 1 0-1.5ZM6 15.25a.75.75 0 0 1 .75-.75h2.5a.75.75 0 0 1 0 1.5h-2.5a.75.75 0 0 1-.75-.75Z"/></svg>' },
    important: { label: 'Important', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25Zm1.75-.25a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z"/></svg>' },
    warning: { label: 'Warning', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z"/></svg>' },
    caution: { label: 'Caution', icon: '<svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true"><path d="M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z"/></svg>' }
  };

  const els = {
    navToggle: document.getElementById('navToggle'),
    brandHome: document.getElementById('brandHome'),
    searchTrigger: document.getElementById('searchTrigger'),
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
    currentPath: 'README.md',
    tocObserver: null,
    modalBlobUrl: null,
    modalText: '',
    renderId: 0,
    slugCounts: new Map(),
    markedConfigured: false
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

  function extractTokenText(tokens) {
    if (!Array.isArray(tokens)) return '';
    let out = '';
    for (const tok of tokens) {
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

  function isWithinNewWindow(dateStr) {
    if (!dateStr) return false;
    const m = dateStr.match(/^(\d{4})-(\d{2})-(\d{2})$/);
    if (!m) return false;
    const addedUtc = Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
    if (Number.isNaN(addedUtc)) return false;
    const now = new Date();
    const todayUtc = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
    const ageDays = (todayUtc - addedUtc) / 86400000;
    return ageDays >= -1 && ageDays <= NEW_WINDOW_DAYS;
  }

  function createNewBadgeEl() {
    const wrap = document.createElement('span');
    wrap.className = 'new-badge';
    wrap.title = 'Recently added';

    const ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg');
    svg.setAttribute('viewBox', '0 0 18 18');
    svg.setAttribute('width', '18');
    svg.setAttribute('height', '18');
    svg.setAttribute('class', 'new-star');
    svg.setAttribute('aria-hidden', 'true');

    const rects = [
      [8, 1, 2, 16, '#FBBF24'],
      [1, 8, 16, 2, '#FBBF24'],
      [6, 6, 6, 6, '#FBBF24'],
      [5, 5, 2, 2, '#FBBF24'],
      [11, 5, 2, 2, '#FBBF24'],
      [5, 11, 2, 2, '#FBBF24'],
      [11, 11, 2, 2, '#FBBF24'],
      [3, 3, 2, 2, '#FBBF24'],
      [13, 3, 2, 2, '#FBBF24'],
      [3, 13, 2, 2, '#FBBF24'],
      [13, 13, 2, 2, '#FBBF24'],
      [8, 8, 2, 2, '#38BDF8']
    ];
    for (const [x, y, w, h, fill] of rects) {
      const r = document.createElementNS(ns, 'rect');
      r.setAttribute('x', String(x));
      r.setAttribute('y', String(y));
      r.setAttribute('width', String(w));
      r.setAttribute('height', String(h));
      r.setAttribute('fill', fill);
      svg.appendChild(r);
    }

    const pill = document.createElement('span');
    pill.className = 'new-pill';
    pill.textContent = 'NEW';

    wrap.appendChild(svg);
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
      const addedMatch = tail.match(/<!--\s*added:\s*(\d{4}-\d{2}-\d{2})\s*-->/);
      const addedDate = addedMatch ? addedMatch[1] : '';
      const isNew = isWithinNewWindow(addedDate);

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
        isNew,
        description: desc,
        chapterTitle: currentChapter.title
      };
      currentChapter.entries.push(item);
      entries.push(item);
    }

    return { chapters, entries };
  }

  function renderNavTree(query = '') {
    const q = query.trim().toLowerCase();
    els.navTree.textContent = '';

    let matched = 0;
    for (const chapter of state.chapters) {
      const filtered = q
        ? chapter.entries.filter((entry) =>
            entry.title.toLowerCase().includes(q) ||
            entry.description.toLowerCase().includes(q) ||
            entry.chapterTitle.toLowerCase().includes(q) ||
            entry.path.toLowerCase().includes(q) ||
            entry.badge.toLowerCase().includes(q)
          )
        : chapter.entries;

      if (!filtered.length) continue;

      const section = document.createElement('div');
      section.className = 'nav-chapter';

      const heading = document.createElement('div');
      heading.className = 'nav-chapter-title';
      heading.textContent = chapter.title;
      section.appendChild(heading);

      const ul = document.createElement('ul');
      ul.className = 'nav-list';

      for (const entry of filtered) {
        matched += 1;
        const li = document.createElement('li');
        const link = document.createElement('a');
        link.className = 'nav-item-link';
        link.href = `?p=${encodeURIComponent(entry.path)}`;
        link.dataset.path = entry.path;

        if (entry.path === state.currentPath) {
          link.classList.add('is-active');
        }

        const titleSpan = document.createElement('span');
        titleSpan.className = 'nav-item-title';
        titleSpan.textContent = entry.title;
        link.appendChild(titleSpan);

        if (entry.isNew) {
          link.appendChild(createNewBadgeEl());
        }

        link.addEventListener('click', (e) => {
          if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
          e.preventDefault();
          closeMobileDrawer();
          navigateTo(entry.path, '');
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
      empty.textContent = q ? `No guides match "${query.trim()}".` : 'No entries found.';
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
      const ta = document.createElement('textarea');
      ta.value = text;
      ta.setAttribute('readonly', '');
      ta.style.position = 'fixed';
      ta.style.top = '-9999px';
      document.body.appendChild(ta);
      ta.select();
      try {
        ok = document.execCommand('copy');
      } catch {
        ok = false;
      }
      document.body.removeChild(ta);
    }
    if (ok && btn) {
      const original = btn.dataset.origLabel || btn.textContent;
      btn.dataset.origLabel = original;
      btn.textContent = 'Copied ✓';
      btn.classList.add('is-copied');
      window.clearTimeout(btn._copyTimer);
      btn._copyTimer = window.setTimeout(() => {
        btn.textContent = original;
        btn.classList.remove('is-copied');
      }, 1600);
    }
  }

  function substituteTemplate(template, inputs, values) {
    let result = template;
    for (const def of inputs) {
      const val = values.get(def.key) ?? '';
      const replacement = val !== '' ? val : `<${def.key}>`;
      result = result.split(`<${def.key}>`).join(replacement);
    }
    return result;
  }

  function hasSingleQuoteHazard(template, inputs, values) {
    const singleSpanRe = /'([^'\n]*)'/g;
    let m;
    while ((m = singleSpanRe.exec(template)) !== null) {
      const span = m[1];
      for (const def of inputs) {
        if (span.includes(`<${def.key}>`) && (values.get(def.key) ?? '').includes("'")) {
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

    function syncOutputs() {
      if (warnEl) {
        warnEl.hidden = !hasSingleQuoteHazard(rawCode, inputs, values);
      }
      if (liveCodeEl) {
        liveCodeEl.textContent = substituteTemplate(rawCode, inputs, values);
      }
      for (const item of lineEntries) {
        item.cmdCode.textContent = substituteTemplate(item.rawLine, inputs, values);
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
    const matches = [];
    let node;
    while ((node = walker.nextNode())) {
      const m = node.nodeValue.match(COMMENT_ADDED_RE);
      if (m && isWithinNewWindow(m[1])) {
        matches.push(node);
      }
    }
    for (const commentNode of matches) {
      commentNode.replaceWith(createNewBadgeEl());
    }
  }

  function enhanceArticle(root, currentPath, hooks) {
    enhanceCallouts(root);

    if (currentPath !== 'README.md') {
      const firstP = root.firstElementChild;
      if (firstP && firstP.tagName === 'P') {
        const firstA = firstP.querySelector('a');
        if (firstA && /README\.md$/i.test(firstA.getAttribute('href') || '') && /Back/i.test(firstP.textContent || '')) {
          firstP.remove();
        }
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

    for (const a of root.querySelectorAll('a')) {
      const rawHref = a.getAttribute('href');
      if (!rawHref) continue;

      if (rawHref.startsWith('#')) {
        a.addEventListener('click', (e) => {
          const targetId = safeDecode(rawHref.slice(1));
          const targetEl = document.getElementById(targetId);
          if (targetEl) {
            e.preventDefault();
            targetEl.scrollIntoView({ behavior: 'smooth' });
            const base = currentPath === 'README.md'
              ? location.pathname
              : `${location.pathname}?p=${encodeURIComponent(currentPath)}`;
            history.replaceState(null, '', `${base}#${encodeURIComponent(targetId)}`);
          }
        });
        continue;
      }

      if (/^https?:\/\//i.test(rawHref)) {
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

  function updateOneOffBar(currentPath) {
    const m = currentPath.match(/^one-offs\/([^/]+)\/README\.md$/);
    if (!m) {
      els.oneOffBar.hidden = true;
      return;
    }
    const slug = m[1];
    const htmlPath = `one-offs/${slug}/${slug}.html`;
    els.oneOffLaunch.href = htmlPath;
    els.oneOffDownload.href = htmlPath;
    els.oneOffDownload.setAttribute('download', `${slug}.html`);
    els.oneOffBar.hidden = false;
  }

  function buildToc(root, currentPath) {
    if (state.tocObserver) {
      state.tocObserver.disconnect();
      state.tocObserver = null;
    }
    els.tocList.textContent = '';

    const headings = Array.from(root.querySelectorAll('h2[id], h3[id]'));
    if (headings.length < 2) {
      els.tocPane.hidden = true;
      return;
    }

    const linkMap = new Map();
    for (const h of headings) {
      const link = document.createElement('a');
      link.className = `toc-link${h.tagName === 'H3' ? ' is-h3' : ''}`;
      link.href = `#${encodeURIComponent(h.id)}`;
      link.textContent = h.textContent.trim();
      link.addEventListener('click', (e) => {
        e.preventDefault();
        h.scrollIntoView({ behavior: 'smooth' });
        const base = currentPath === 'README.md'
          ? location.pathname
          : `${location.pathname}?p=${encodeURIComponent(currentPath)}`;
        history.replaceState(null, '', `${base}#${encodeURIComponent(h.id)}`);
      });
      els.tocList.appendChild(link);
      linkMap.set(h.id, link);
    }

    els.tocPane.hidden = false;

    if ('IntersectionObserver' in window) {
      state.tocObserver = new IntersectionObserver(
        (entries) => {
          for (const entry of entries) {
            if (entry.isIntersecting) {
              for (const l of linkMap.values()) l.classList.remove('is-active');
              const active = linkMap.get(entry.target.id);
              if (active) active.classList.add('is-active');
              break;
            }
          }
        },
        { rootMargin: '-72px 0px -70% 0px', threshold: 0 }
      );
      for (const h of headings) state.tocObserver.observe(h);
    }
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

  async function loadDoc(relPath, hash = '') {
    const token = ++state.renderId;
    state.currentPath = relPath;
    updateActiveNav();

    const isHome = relPath === 'README.md';
    els.docBar.hidden = isHome;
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
          target.scrollIntoView({ behavior: 'auto' });
        } else {
          window.scrollTo(0, 0);
        }
      } else {
        window.scrollTo(0, 0);
      }
    } catch (err) {
      if (token !== state.renderId) return;
      els.tocPane.hidden = true;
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

  function navigateTo(relPath, hash = '') {
    const cleanHash = hash ? `#${encodeURIComponent(safeDecode(hash))}` : '';
    const nextUrl = relPath === 'README.md'
      ? `${location.pathname}${cleanHash}`
      : `${location.pathname}?p=${encodeURIComponent(relPath)}${cleanHash}`;
    history.pushState({ path: relPath }, '', nextUrl);
    loadDoc(relPath, hash);
  }

  function revokeModalBlob() {
    if (state.modalBlobUrl) {
      URL.revokeObjectURL(state.modalBlobUrl);
      state.modalBlobUrl = null;
    }
  }

  async function openFileModal(relPath) {
    const fileName = relPath.split('/').pop() || relPath;
    const ghUrl = `${REPO_WEB}/blob/main/${relPath}`;

    try {
      const text = await fetchRepoText(relPath);
      state.modalText = text;

      const lines = text === '' ? 0 : text.split(/\r?\n/).length;
      const kb = (new Blob([text]).size / 1024).toFixed(1);

      els.fileModalName.textContent = fileName;
      els.fileModalMeta.textContent = `${lines} lines · ${kb} KB`;
      els.fileModalPath.textContent = relPath;
      els.fileModalCode.textContent = text;
      els.fileModalGithub.href = ghUrl;

      revokeModalBlob();
      state.modalBlobUrl = URL.createObjectURL(new Blob([text], { type: 'text/plain;charset=utf-8' }));
      els.fileModalDownload.href = state.modalBlobUrl;
      els.fileModalDownload.setAttribute('download', fileName);

      if (typeof els.fileModal.showModal === 'function') {
        els.fileModal.showModal();
      } else {
        window.open(ghUrl, '_blank', 'noopener,noreferrer');
      }
    } catch {
      window.open(ghUrl, '_blank', 'noopener,noreferrer');
    }
  }

  function syncThemeButton() {
    const current = document.documentElement.dataset.theme === 'light' ? 'light' : 'dark';
    els.themeToggle.setAttribute(
      'aria-label',
      current === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'
    );
    if (els.themeColorMeta) {
      els.themeColorMeta.setAttribute('content', current === 'light' ? '#EAE4D9' : '#000000');
    }
  }

  function initThemeControls() {
    syncThemeButton();

    els.themeToggle.addEventListener('click', () => {
      const current = document.documentElement.dataset.theme === 'light' ? 'light' : 'dark';
      const next = current === 'dark' ? 'light' : 'dark';
      document.documentElement.dataset.theme = next;
      try {
        localStorage.setItem('mg-theme', next);
      } catch {
        // Ignore storage restriction
      }
      syncThemeButton();
    });

    const mq = window.matchMedia('(prefers-color-scheme: light)');
    mq.addEventListener('change', (e) => {
      let saved = null;
      try {
        saved = localStorage.getItem('mg-theme');
      } catch {
        saved = null;
      }
      if (saved !== 'dark' && saved !== 'light') {
        document.documentElement.dataset.theme = e.matches ? 'light' : 'dark';
        syncThemeButton();
      }
    });
  }

  function openMobileDrawer() {
    els.sidebar.classList.add('is-open');
    els.backdrop.hidden = false;
    els.navToggle.setAttribute('aria-expanded', 'true');
  }

  function closeMobileDrawer() {
    els.sidebar.classList.remove('is-open');
    els.backdrop.hidden = true;
    els.navToggle.setAttribute('aria-expanded', 'false');
  }

  function initChromeControls() {
    initThemeControls();

    els.navToggle.addEventListener('click', () => {
      if (els.sidebar.classList.contains('is-open')) {
        closeMobileDrawer();
      } else {
        openMobileDrawer();
      }
    });

    els.backdrop.addEventListener('click', closeMobileDrawer);

    const goHome = (e) => {
      if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
      e.preventDefault();
      closeMobileDrawer();
      navigateTo('README.md', '');
    };
    els.brandHome.addEventListener('click', goHome);
    els.homeLink.addEventListener('click', goHome);
    els.backIndexLink.addEventListener('click', goHome);

    els.searchInput.addEventListener('input', () => {
      const val = els.searchInput.value;
      els.searchClear.hidden = val.length === 0;
      renderNavTree(val);
    });

    els.searchClear.addEventListener('click', () => {
      els.searchInput.value = '';
      els.searchClear.hidden = true;
      renderNavTree('');
      els.searchInput.focus();
    });

    els.searchTrigger.addEventListener('click', () => {
      if (window.innerWidth <= 959) openMobileDrawer();
      els.searchInput.focus();
      els.searchInput.select();
    });

    els.fileModalCopy.addEventListener('click', () => {
      copyTextToClipboard(state.modalText, els.fileModalCopy);
    });
    els.fileModalClose.addEventListener('click', () => els.fileModal.close());
    els.fileModal.addEventListener('click', (e) => {
      if (e.target === els.fileModal) els.fileModal.close();
    });
    els.fileModal.addEventListener('close', revokeModalBlob);

    document.addEventListener('keydown', (e) => {
      if (e.key === '/' && !e.ctrlKey && !e.metaKey && !e.altKey) {
        const tag = document.activeElement?.tagName;
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || document.activeElement?.isContentEditable || els.fileModal.open) {
          return;
        }
        e.preventDefault();
        if (window.innerWidth <= 959) openMobileDrawer();
        els.searchInput.focus();
        els.searchInput.select();
      } else if (e.key === 'Escape') {
        if (els.sidebar.classList.contains('is-open')) {
          closeMobileDrawer();
        } else if (document.activeElement === els.searchInput && els.searchInput.value) {
          els.searchInput.value = '';
          els.searchClear.hidden = true;
          renderNavTree('');
        }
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
      const nextParams = new URLSearchParams(location.search);
      const nextPath = validateQueryDocPath(nextParams.get('p'));
      const nextHash = location.hash ? location.hash.slice(1) : '';
      loadDoc(nextPath, nextHash);
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
