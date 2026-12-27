// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
(async () => {
  // If Netflix updates Viewing Activity markup, inspect one row title in DevTools
  // (Right-click title -> Inspect), grab its CSS selector or class name,
  // and replace `CONFIG.titleSelector` below before pasting into Console.
  const CONFIG = {
    titleSelector: '.retableRow .col.title a, [data-uia="viewing-activity-row"] a, .retip-title, .rowTitle, .history-title, a[href*="/title/"]',
    showMoreText: 'show more',
    maxLoops: 200,
    waitAfterClickMs: 2000,
    retryWaitMs: 1500,
    maxStalledLoops: 4,
    ignoredTitles: ['show more', 'back to your account']
  };

  if (!/(^|\.)netflix\.com$/i.test(location.hostname) || !location.pathname.toLowerCase().includes('/viewingactivity')) {
    console.warn('[netflix-simkl-exporter] Aborted: open netflix.com/viewingactivity first.');
    return;
  }

  const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

  const collectTitles = () => {
    const seen = new Set();
    const ignored = new Set(CONFIG.ignoredTitles.map((t) => t.toLowerCase()));
    document.querySelectorAll(CONFIG.titleSelector).forEach((el) => {
      const text = (el.textContent || '').trim();
      if (text && !ignored.has(text.toLowerCase())) {
        seen.add(text);
      }
    });
    return seen;
  };

  const findShowMoreButton = () => {
    const target = CONFIG.showMoreText.toLowerCase();
    return Array.from(document.querySelectorAll('button, a[role="button"], div, span, a')).find((el) => {
      return !el.disabled && el.offsetHeight > 0 && (el.innerText || el.textContent || '').trim().toLowerCase() === target;
    });
  };

  let prevCount = collectTitles().size;
  let stalledLoops = 0;

  for (let loop = 0; loop < CONFIG.maxLoops; loop++) {
    window.scrollTo(0, document.body.scrollHeight);
    const btn = findShowMoreButton();
    if (btn) {
      btn.click();
      await sleep(CONFIG.waitAfterClickMs);
    } else {
      await sleep(CONFIG.retryWaitMs);
    }

    const currentCount = collectTitles().size;

    if (currentCount > prevCount) {
      prevCount = currentCount;
      stalledLoops = 0;
    } else {
      stalledLoops += 1;
      if (stalledLoops >= CONFIG.maxStalledLoops) {
        break;
      }
    }
  }

  const titles = Array.from(collectTitles());
  if (titles.length === 0) {
    console.warn('[netflix-simkl-exporter] No titles matched CONFIG.titleSelector. Check DevTools selector.');
    return;
  }

  const csvRows = ['Title', ...titles.map((t) => `"${t.replace(/"/g, '""')}"`)];
  const csvContent = '\uFEFF' + csvRows.join('\r\n') + '\r\n';
  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);

  const a = document.createElement('a');
  a.href = url;
  a.download = 'netflix-ratings-seen.csv';
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);

  console.log(`[netflix-simkl-exporter] Exported ${titles.length} unique titles to netflix-ratings-seen.csv`);
})();
