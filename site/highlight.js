// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
(() => {
  'use strict';

  const LANG_MAP = {
    powershell: 'powershell', ps1: 'powershell', pwsh: 'powershell',
    bash: 'shell', sh: 'shell', shell: 'shell', zsh: 'shell',
    cmd: 'shell', bat: 'shell', dos: 'shell', console: 'shell',
    python: 'python', py: 'python',
    js: 'js', javascript: 'js', ts: 'js', css: 'js',
    json: 'config', toml: 'config', yaml: 'config', yml: 'config',
    ini: 'config', conf: 'config', cfg: 'config', config: 'config', properties: 'config', dotenv: 'config',
    ahk: 'ahk', autohotkey: 'ahk'
  };

  const EXT_MAP = {
    '.ps1': 'powershell', '.py': 'python', '.ahk': 'ahk', '.js': 'js', '.css': 'css',
    '.json': 'config', '.toml': 'config', '.yml': 'config', '.yaml': 'config',
    '.ini': 'config', '.conf': 'config', '.cfg': 'config', '.properties': 'config',
    '.sh': 'shell', '.cmd': 'shell', '.bat': 'shell'
  };

  const PS_KW = new Set('if|else|elseif|foreach|for|while|switch|function|param|return|try|catch|finally|throw|break|continue|exit|in|trap|filter'.split('|'));
  const PS_OPS = new Set('eq|ne|gt|ge|lt|le|like|notlike|match|notmatch|replace|split|join|contains|notcontains|in|notin|is|isnot|as|and|or|not|xor|band|bor|f'.split('|'));
  const SH_KW = new Set('if|then|else|elif|fi|for|do|done|while|case|esac|in|function|return|export|local|set|echo|call|goto'.split('|'));
  const SH_CMD_KW = new Set(['set', 'echo', 'call', 'goto']);
  const PY_KW = new Set('def|class|if|elif|else|for|while|in|try|except|finally|with|as|import|from|return|yield|raise|pass|break|continue|and|or|not|is|None|True|False|lambda|async|await'.split('|'));
  const JS_KW = new Set('const|let|var|function|return|if|else|for|while|switch|case|break|continue|try|catch|finally|throw|new|class|extends|async|await|import|export|default|from|true|false|null|undefined|typeof|in|of'.split('|'));
  const CFG_KW = new Set(['true', 'false', 'null', 'yes', 'no']);
  const AHK_KW = new Set('if|else|return|try|catch|loop|while|for|in|true|false|global|local|static'.split('|'));

  const escapeHtml = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  const isWord = (c) => c !== '' && /[A-Za-z0-9_]/.test(c);
  const isAlpha = (c) => c !== '' && /[A-Za-z_]/.test(c);
  const isSpace = (c) => c === ' ' || c === '\t';

  function isLineStart(src, i) {
    let j = i - 1;
    while (j >= 0 && isSpace(src[j])) j -= 1;
    return j < 0 || src[j] === '\n' || src[j] === '\r';
  }

  function scanLineEnd(src, i) {
    const nl = src.indexOf('\n', i);
    return nl === -1 ? src.length : nl;
  }

  function scanQuoted(src, i, quote, esc, multiline, doubled) {
    let j = i + 1;
    while (j < src.length) {
      const ch = src[j];
      if (esc && ch === esc) { j += 2; continue; }
      if (ch === quote) {
        if (doubled && src[j + 1] === quote) { j += 2; continue; }
        return j + 1;
      }
      if (!multiline && (ch === '\n' || ch === '\r')) return j;
      j += 1;
    }
    return src.length;
  }

  function scanUntil(src, i, close) {
    const idx = src.indexOf(close, i);
    return idx === -1 ? src.length : idx + close.length;
  }

  function matchFrom(src, i, re) {
    re.lastIndex = i;
    const m = re.exec(src);
    return m ? m[0].length : 0;
  }

  const RE_NUM = /(?:0[xX][0-9A-Fa-f_]+|0[bB][01_]+|\d+(?:\.\d+)?)/y;
  const RE_ID = /[A-Za-z_][A-Za-z0-9_]*/y;
  const RE_PS_CMDLET = /[A-Za-z][A-Za-z0-9]*-[A-Za-z][A-Za-z0-9-]*/y;
  const RE_PS_VAR = /\$(?:[A-Za-z_][A-Za-z0-9_:]*|[?_$^])/y;
  const RE_PS_FLAG = /-[A-Za-z][A-Za-z0-9_-]*/y;
  const RE_SH_VAR = /\$(?:[A-Za-z_][A-Za-z0-9_]*|[0-9@*#?$!-])/y;
  const RE_SH_FLAG = /--?[A-Za-z][A-Za-z0-9_-]*/y;
  const RE_SH_PCT = /%[A-Za-z_][A-Za-z0-9_]*%/y;
  const RE_SH_REM = /REM(?=[ \t\r\n]|$)/iy;
  const RE_CFG_KEY = /[A-Za-z0-9_.-]+(?=[ \t]*[:=])/y;
  const RE_CFG_SEC = /\[{1,2}[^\]\r\n]+\]{1,2}/y;
  const RE_PY_DEC = /@[A-Za-z_][A-Za-z0-9_.]*/y;
  const RE_AHK_DIR = /#[A-Za-z_][A-Za-z0-9_]*/y;
  const RE_AHK_HK = /[#^!+<>*~$]*[^\s:#;]+::/y;
  const RE_OP_PS = /(?:&&|\|\||[|=+>])/y;
  const RE_OP_SH = /(?:&&|\|\||>>|[|><])/y;
  const RE_OP_PY = /(?:==|!=|<=|>=|\/\/|\*\*|->|:=|[=+\-*/%<>&|^~])/y;
  const RE_OP_JS = /(?:===|!==|=>|&&|\|\||\?\?|==|!=|<=|>=|[=+\-*/%<>!&|])/y;

  function highlight(code, lang) {
    if (typeof code !== 'string' || !code) return '';
    const profile = LANG_MAP[String(lang || '').trim().toLowerCase()];
    if (!profile) return escapeHtml(code);

    let out = '';
    let plainStart = 0;
    let i = 0;
    const len = code.length;
    const emit = (cls, end) => {
      if (i > plainStart) out += escapeHtml(code.slice(plainStart, i));
      out += '<span class="hl-' + cls + '">' + escapeHtml(code.slice(i, end)) + '</span>';
      i = end;
      plainStart = end;
    };

    while (i < len) {
      const ch = code[i];
      const prev = i > 0 ? code[i - 1] : '';
      const next = i + 1 < len ? code[i + 1] : '';
      let n = 0;

      if (profile === 'powershell') {
        if (ch === '<' && next === '#') { emit('comment', scanUntil(code, i + 2, '#>')); continue; }
        if (ch === '#') { emit('comment', scanLineEnd(code, i)); continue; }
        if (ch === '@' && (next === '"' || next === "'")) { emit('string', scanUntil(code, i + 2, next + '@')); continue; }
        if (ch === '"') { emit('string', scanQuoted(code, i, '"', '`', false, false)); continue; }
        if (ch === "'") { emit('string', scanQuoted(code, i, "'", '', false, true)); continue; }
        if (ch === '$') {
          if (next === '{') {
            const close = code.indexOf('}', i + 2);
            const nl = scanLineEnd(code, i);
            emit('var', close !== -1 && close < nl ? close + 1 : nl);
            continue;
          }
          if ((n = matchFrom(code, i, RE_PS_VAR))) { emit('var', i + n); continue; }
        }
        if (ch === '-' && !isWord(prev) && prev !== '-' && prev !== '.' && prev !== '/') {
          if ((n = matchFrom(code, i, RE_PS_FLAG))) {
            const after = code[i + n] || '';
            const word = code.slice(i + 1, i + n).toLowerCase();
            if (!isWord(after)) { emit(PS_OPS.has(word) ? 'op' : 'flag', i + n); continue; }
          }
        }
        if (isAlpha(ch) && !isWord(prev) && prev !== '-' && prev !== '$' && prev !== '.' && prev !== '/' && prev !== '\\') {
          if ((n = matchFrom(code, i, RE_PS_CMDLET))) {
            const after = code[i + n] || '';
            if (after !== '.' && after !== '/' && after !== '\\') { emit('fn', i + n); continue; }
          }
          if ((n = matchFrom(code, i, RE_ID))) {
            if (PS_KW.has(code.slice(i, i + n).toLowerCase())) { emit('keyword', i + n); continue; }
            i += n;
            continue;
          }
        }
        if (/[0-9]/.test(ch) && !isWord(prev) && prev !== '-' && prev !== '.') {
          if ((n = matchFrom(code, i, RE_NUM))) { emit('num', i + n); continue; }
        }
        if ((n = matchFrom(code, i, RE_OP_PS))) { emit('op', i + n); continue; }
      } else if (profile === 'shell') {
        if (ch === '#' && (isLineStart(code, i) || isSpace(prev) || prev === ';' || prev === '(' || prev === '{')) {
          emit('comment', scanLineEnd(code, i)); continue;
        }
        if (ch === ':' && next === ':' && isLineStart(code, i)) { emit('comment', scanLineEnd(code, i)); continue; }
        if ((ch === 'R' || ch === 'r') && isLineStart(code, i) && matchFrom(code, i, RE_SH_REM)) {
          emit('comment', scanLineEnd(code, i)); continue;
        }
        if (ch === '"') { emit('string', scanQuoted(code, i, '"', '\\', false, false)); continue; }
        if (ch === "'") { emit('string', scanQuoted(code, i, "'", '', false, false)); continue; }
        if (ch === '$') {
          if (next === '{') {
            const close = code.indexOf('}', i + 2);
            const nl = scanLineEnd(code, i);
            emit('var', close !== -1 && close < nl ? close + 1 : nl);
            continue;
          }
          if ((n = matchFrom(code, i, RE_SH_VAR))) { emit('var', i + n); continue; }
        }
        if (ch === '%' && (n = matchFrom(code, i, RE_SH_PCT))) { emit('var', i + n); continue; }
        if (ch === '-' && (isLineStart(code, i) || isSpace(prev) || prev === '(' || prev === '=')) {
          if ((n = matchFrom(code, i, RE_SH_FLAG))) { emit('flag', i + n); continue; }
        }
        if (isAlpha(ch) && !isWord(prev) && prev !== '-' && prev !== '/' && prev !== '.' && prev !== '$') {
          if ((n = matchFrom(code, i, RE_ID))) {
            const raw = code.slice(i, i + n);
            const after = code[i + n] || '';
            if (after !== '-' && after !== '/' && after !== '.' && (SH_KW.has(raw) || SH_CMD_KW.has(raw.toLowerCase()))) {
              emit('keyword', i + n); continue;
            }
            i += n;
            continue;
          }
        }
        if (/[0-9]/.test(ch) && !isWord(prev) && prev !== '-' && prev !== '.' && prev !== '/') {
          if ((n = matchFrom(code, i, RE_NUM))) {
            const after = code[i + n] || '';
            if (!isWord(after) && after !== '.') { emit('num', i + n); continue; }
          }
        }
        if ((n = matchFrom(code, i, RE_OP_SH))) { emit('op', i + n); continue; }
      } else if (profile === 'python' || profile === 'js') {
        if (profile === 'python' && ch === '#') { emit('comment', scanLineEnd(code, i)); continue; }
        if (profile === 'js' && ch === '/' && next === '*') { emit('comment', scanUntil(code, i + 2, '*/')); continue; }
        if (profile === 'js' && ch === '/' && next === '/' && prev !== ':') { emit('comment', scanLineEnd(code, i)); continue; }
        if (profile === 'python' && (ch === '"' || ch === "'") && next === ch && code[i + 2] === ch) {
          emit('string', scanUntil(code, i + 3, ch + ch + ch)); continue;
        }
        if (profile === 'js' && ch === '`') { emit('string', scanQuoted(code, i, '`', '\\', true, false)); continue; }
        if (ch === '"' || ch === "'") { emit('string', scanQuoted(code, i, ch, '\\', false, false)); continue; }
        if (profile === 'python' && ch === '@' && isLineStart(code, i) && (n = matchFrom(code, i, RE_PY_DEC))) {
          emit('var', i + n); continue;
        }
        if (isAlpha(ch) && !isWord(prev) && (profile !== 'js' || prev !== '$')) {
          if ((n = matchFrom(code, i, RE_ID))) {
            const kw = profile === 'python' ? PY_KW : JS_KW;
            if (prev !== '.' && kw.has(code.slice(i, i + n))) { emit('keyword', i + n); continue; }
            if (code[i + n] === '(') { emit('fn', i + n); continue; }
            i += n;
            continue;
          }
        }
        if (/[0-9]/.test(ch) && !isWord(prev) && (profile !== 'js' || (prev !== '$' && prev !== '#'))) {
          if ((n = matchFrom(code, i, RE_NUM))) { emit('num', i + n); continue; }
        }
        if ((n = matchFrom(code, i, profile === 'python' ? RE_OP_PY : RE_OP_JS))) { emit('op', i + n); continue; }
      } else if (profile === 'config') {
        if ((ch === '#' || ch === ';') && (isLineStart(code, i) || isSpace(prev))) {
          emit('comment', scanLineEnd(code, i)); continue;
        }
        if (ch === '/' && next === '/' && (isLineStart(code, i) || isSpace(prev))) {
          emit('comment', scanLineEnd(code, i)); continue;
        }
        if (ch === '[' && isLineStart(code, i) && (n = matchFrom(code, i, RE_CFG_SEC))) {
          emit('keyword', i + n); continue;
        }
        if (ch === '"' || ch === "'") {
          const end = scanQuoted(code, i, ch, '\\', false, false);
          let k = end;
          while (k < len && isSpace(code[k])) k += 1;
          const isJsonKey = ch === '"' && code[k] === ':' && (isLineStart(code, i) || prev === '{' || prev === ',' || isSpace(prev));
          emit(isJsonKey ? 'fn' : 'string', end);
          continue;
        }
        if (isLineStart(code, i) && (n = matchFrom(code, i, RE_CFG_KEY))) {
          let k = i + n;
          while (k < len && isSpace(code[k])) k += 1;
          const sep = code[k];
          const sepAfter = code[k + 1] || '';
          if (sep === '=' || (sep === ':' && (sepAfter === '' || isSpace(sepAfter) || sepAfter === '\n' || sepAfter === '\r'))) {
            emit('fn', i + n); continue;
          }
        }
        if (isAlpha(ch) && !isWord(prev) && (n = matchFrom(code, i, RE_ID))) {
          const after = code[i + n] || '';
          if (!isWord(after) && after !== '-' && after !== '.' && CFG_KW.has(code.slice(i, i + n).toLowerCase())) {
            emit('keyword', i + n); continue;
          }
          i += n;
          continue;
        }
        if (((ch === '-' && /[0-9]/.test(next)) || /[0-9]/.test(ch)) && !isWord(prev) && prev !== '.') {
          const start = ch === '-' ? i + 1 : i;
          if ((n = matchFrom(code, start, RE_NUM))) {
            const end = start + n;
            if (!isWord(code[end] || '') && code[end] !== '.') { emit('num', end); continue; }
          }
        }
      } else if (profile === 'ahk') {
        if (ch === '/' && next === '*') { emit('comment', scanUntil(code, i + 2, '*/')); continue; }
        if (ch === ';' && (isLineStart(code, i) || isSpace(prev))) { emit('comment', scanLineEnd(code, i)); continue; }
        if (ch === '#' && isLineStart(code, i) && (n = matchFrom(code, i, RE_AHK_DIR))) {
          emit('keyword', i + n); continue;
        }
        if (isLineStart(code, i) && ch !== ':' && (n = matchFrom(code, i, RE_AHK_HK))) {
          emit('flag', i + n); continue;
        }
        if (ch === '"' || ch === "'") { emit('string', scanQuoted(code, i, ch, '`', false, false)); continue; }
        if (isAlpha(ch) && !isWord(prev) && (n = matchFrom(code, i, RE_ID))) {
          if (prev !== '.' && AHK_KW.has(code.slice(i, i + n).toLowerCase())) { emit('keyword', i + n); continue; }
          if (code[i + n] === '(') { emit('fn', i + n); continue; }
          i += n;
          continue;
        }
        if (/[0-9]/.test(ch) && !isWord(prev)) {
          if ((n = matchFrom(code, i, RE_NUM))) { emit('num', i + n); continue; }
        }
      }

      i += 1;
    }

    if (plainStart < len) out += escapeHtml(code.slice(plainStart));
    return out;
  }

  function langFromPath(relPath) {
    const name = (String(relPath || '').split(/[\\/]/).pop() || '').toLowerCase();
    if (name === '.bashrc' || name === '.bash_profile') return 'shell';
    const dot = name.lastIndexOf('.');
    return dot > 0 ? (EXT_MAP[name.slice(dot)] || '') : '';
  }

  window.mgHighlight = { highlight, langFromPath };
})();
