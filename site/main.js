/* Toque website: the live theme editor, the hero video, code highlighting and copy buttons.
   No dependencies. Everything degrades to readable static HTML without JavaScript. */
(() => {
  'use strict';

  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));
  const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

  /* Themes: the same files Toque ships in themes/examples (without "$schema"). */
  const THEMES = {
    sunset: {
      name: 'Sunset',
      description: 'Warm violet with a coral outline and soft dots.',
      author: 'Toque',
      background: '#2B1B3D',
      buttonBackground: '#FF7A5926',
      textColor: '#FFE8D6',
      iconColor: '#FFE8D6',
      borderColor: '#FF7A59',
      borderWidth: 1,
      cornerRadius: 12,
      accentColor: '#FFB86B',
      trackColor: '#FFB86B',
      trackBackground: '#3D2A52',
      pattern: 'dots',
      patternOpacity: 0.14,
      font: 'Avenir Next',
      fontWeight: 600,
      motion: 'elastica'
    },
    midnight: {
      name: 'Midnight',
      description: 'Deep blue glass with a thin outline and a cyan highlight.',
      background: '#0B1020',
      textColor: '#DCE6FF',
      iconColor: '#DCE6FF',
      borderColor: '#3D5AFE',
      borderWidth: 1,
      cornerRadius: 9,
      accentColor: '#4DD0E1',
      trackColor: '#4DD0E1',
      trackBackground: '#1C2440',
      pattern: 'dots',
      patternOpacity: 0.12,
      patternSpacing: 8,
      motion: 'standard'
    },
    elastica: {
      name: 'Elástica',
      description: 'Jelly buttons: they squash under the finger, a ripple runs through the neighbours, groups drop in and bounce.',
      background: '#0C2B21',
      textColor: '#F6F8F1',
      iconColor: '#F6F8F1',
      borderColor: '#F6F8F1',
      borderWidth: 1.6,
      cornerRadius: 15,
      accentColor: '#FFE14A',
      trackColor: '#FFE14A',
      trackBackground: '#24503F',
      motion: 'elastica'
    },
    neon: {
      name: 'Neon',
      description: 'Black bar, hot pink outlines and jelly motion.',
      background: '#07070A',
      textColor: '#FF4FD8',
      iconColor: '#FF4FD8',
      borderColor: '#FF4FD8',
      borderWidth: 1.4,
      cornerRadius: 15,
      accentColor: '#00F0FF',
      trackColor: '#00F0FF',
      trackBackground: '#2A0F2A',
      pattern: 'lines',
      patternOpacity: 0.08,
      patternSpacing: 6,
      motion: 'elastica'
    },
    paper: {
      name: 'Paper',
      description: 'Plain light paper with dark ink, the Palco highlight without the mascot.',
      background: '#FAF7F0',
      textColor: '#1F1B16',
      iconColor: '#1F1B16',
      accentColor: '#B8E986',
      stampColor: '#F5A623',
      trackColor: '#B8E986',
      trackBackground: '#1F1B16',
      pattern: 'grid',
      patternSpacing: 12,
      patternOpacity: 0.06,
      motion: 'palco'
    }
  };

  const MOTION_NOTES = {
    standard: ['Standard motion', 'The system\u2019s own feel: a highlight under your finger and nothing else. Press a button on the bar.'],
    elastica: ['Elástica motion', 'Buttons squash like jelly and a ripple runs through their neighbours. Press one on the bar.'],
    palco: ['Palco motion', 'Ink on paper, no button outlines, and a marker stroke under your finger. Press a button on the bar.']
  };

  /* Colour helpers */
  const HEX = /^#([0-9a-f]{6}|[0-9a-f]{8})$/i;
  const color = (v) => (typeof v === 'string' && HEX.test(v.trim()) ? v.trim() : null);
  const num = (v) => (typeof v === 'number' && Number.isFinite(v) ? v : null);
  function rgba(hex) {
    const h = hex.slice(1);
    return {
      r: parseInt(h.slice(0, 2), 16), g: parseInt(h.slice(2, 4), 16), b: parseInt(h.slice(4, 6), 16),
      a: h.length === 8 ? parseInt(h.slice(6, 8), 16) / 255 : 1
    };
  }
  const brightness = ({ r, g, b }) => Math.max(r, g, b) / 255;

  /* Highlighting */
  const JSON_TOKEN = /("(?:[^"\\\n]|\\.)*")(\s*:)?|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)|\b(true|false|null)\b|([{}[\],:])/g;
  function hlJsonLine(line) {
    let out = '';
    let last = 0;
    line.replace(JSON_TOKEN, (m, str, colon, number, lit, pun, idx) => {
      out += esc(line.slice(last, idx));
      if (str) {
        if (colon) {
          out += `<span class="t-key">${esc(str)}</span><span class="t-pun">${esc(colon)}</span>`;
        } else {
          const inner = str.slice(1, -1);
          out += HEX.test(inner)
            ? `<span class="t-str t-hex" style="--sw:${inner}">${esc(str)}</span>`
            : `<span class="t-str">${esc(str)}</span>`;
        }
      } else if (number || lit) {
        out += `<span class="t-num">${esc(m)}</span>`;
      } else {
        out += `<span class="t-pun">${esc(m)}</span>`;
      }
      last = idx + m.length;
      return m;
    });
    return out + esc(line.slice(last));
  }
  const hlJson = (text) => text.split('\n').map(hlJsonLine).join('\n');

  const SH_TOKEN = /("(?:[^"\\]|\\.)*")|((?:^|\s)--?[A-Za-z][\w-]*)|(\\$)/g;
  function hlSh(text) {
    let continued = false;
    return text.split('\n').map((line) => {
      if (/^\s*#/.test(line)) { continued = false; return `<span class="t-com">${esc(line)}</span>`; }
      let rest = line;
      let head = '';
      if (!continued) {
        const m = /^(\s*)(\S+)/.exec(line);
        if (m) { head = esc(m[1]) + `<span class="t-cmd">${esc(m[2])}</span>`; rest = line.slice(m[0].length); }
      }
      let out = '';
      let last = 0;
      rest.replace(SH_TOKEN, (m, str, flag, cont, idx) => {
        out += esc(rest.slice(last, idx));
        if (str) out += `<span class="t-num">${esc(str)}</span>`;
        else if (flag) {
          const lead = flag.match(/^\s*/)[0];
          out += esc(lead) + `<span class="t-flag">${esc(flag.slice(lead.length))}</span>`;
        } else out += `<span class="t-pun">${esc(m)}</span>`;
        last = idx + m.length;
        return m;
      });
      continued = /\\$/.test(line);
      return head + out + esc(rest.slice(last));
    }).join('\n');
  }

  $$('code[data-lang]').forEach((code) => {
    const text = code.textContent;
    code.innerHTML = code.dataset.lang === 'json' ? hlJson(text) : hlSh(text);
  });

  /* Copy buttons */
  const live = document.createElement('p');
  live.className = 'sr-only';
  live.setAttribute('aria-live', 'polite');
  document.body.append(live);

  async function copyText(text) {
    try {
      await navigator.clipboard.writeText(text);
      return true;
    } catch (_) {
      const ta = document.createElement('textarea');
      ta.value = text;
      ta.setAttribute('readonly', '');
      ta.style.cssText = 'position:fixed;top:0;left:0;opacity:0';
      document.body.append(ta);
      ta.select();
      let ok = false;
      try { ok = document.execCommand('copy'); } catch (_) { ok = false; }
      ta.remove();
      return ok;
    }
  }
  function confirmCopy(button, ok) {
    const label = $('span', button);
    const icon = $('use', button);
    const before = label.textContent;
    label.textContent = ok ? 'Copied' : 'Press \u2318C';
    if (ok) { button.classList.add('is-done'); icon && icon.setAttribute('href', '#i-check'); }
    live.textContent = ok ? 'Copied to the clipboard' : 'Could not copy. Select the text and press Command C.';
    clearTimeout(button._t);
    button._t = setTimeout(() => {
      label.textContent = before === 'Copied' ? 'Copy' : before;
      button.classList.remove('is-done');
      icon && icon.setAttribute('href', '#i-copy');
    }, 1600);
  }
  $$('[data-copy]').forEach((button) => {
    button.addEventListener('click', async () => {
      const code = $('pre code', button.closest('.code'));
      confirmCopy(button, await copyText(code.textContent));
    });
  });

  /* Sticky nav: a hairline once the page has scrolled */
  const nav = $('.nav');
  if (nav && 'IntersectionObserver' in window) {
    const sentinel = document.createElement('div');
    sentinel.style.cssText = 'position:absolute;top:0;left:0;width:1px;height:8px;pointer-events:none';
    document.body.prepend(sentinel);
    new IntersectionObserver(([entry]) => nav.classList.toggle('is-scrolled', !entry.isIntersecting)).observe(sentinel);
  }

  /* Hero: the video if it exists, otherwise the real capture */
  const heroBar = $('[data-hero-bar]');
  if (heroBar) {
    const video = $('video', heroBar);
    const img = $('img', heroBar);
    const useImage = () => {
      if (!video.isConnected) return;
      img.hidden = false;
      video.remove();
    };
    const sources = $$('source', video);
    if (sources.length) sources[sources.length - 1].addEventListener('error', useImage);
    video.addEventListener('error', useImage);
    const check = () => { if (video.isConnected && video.networkState === 3) useImage(); };
    setTimeout(check, 1500);
    setTimeout(check, 5000);
    const start = () => {
      if (reduceMotion.matches) { video.pause(); return; }
      const p = video.play();
      if (p && p.catch) p.catch(() => {});
    };
    video.addEventListener('loadeddata', start, { once: true });
    if (video.readyState >= 2) start();
    reduceMotion.addEventListener?.('change', start);
  }

  /* On narrow screens the keyboard is wider than the viewport: start with the middle of the bar in view */
  const deckScroller = $('[data-deck-scroller]');
  const centerDeck = () => {
    if (!deckScroller) return;
    const extra = deckScroller.scrollWidth - deckScroller.clientWidth;
    if (extra > 0) deckScroller.scrollLeft = extra * 0.46;
  };
  centerDeck();

  /* Integrations: run the two toque lines on a small piece of bar */
  const mini = $('[data-mini]');
  if (mini) {
    const ch = $('.mini-ch', mini);
    const runs = $$('[data-run]');
    runs.forEach((button) => {
      button.addEventListener('click', () => {
        const busy = button.dataset.run === 'busy';
        ch.dataset.state = busy ? 'busy' : 'done';
        $('.tb-t', ch).textContent = busy ? 'deploying\u2026' : 'live';
        $('use', ch).setAttribute('href', busy ? '#i-circle-arrow-up' : '#i-circle-check');
        runs.forEach((b) => b.setAttribute('aria-pressed', String(b === button)));
        mini.setAttribute('aria-label', `Touch Bar preview: the deploy channel shows ${busy ? 'deploying, breathing' : 'live, in green'}`);
        if (!busy && !reduceMotion.matches) {
          ch.animate(
            [
              { transform: 'scale(1)' },
              { transform: 'scale(1.06, 0.9)', offset: 0.25 },
              { transform: 'scale(0.98, 1.04)', offset: 0.55 },
              { transform: 'scale(1)' }
            ],
            { duration: 480, easing: 'cubic-bezier(.2,.7,.3,1)' }
          );
        }
      });
    });
  }

  /* The live theme editor */
  const tb = $('#tb');
  const chips = $('[data-theme-chips]');
  const input = $('[data-editor-input]');
  const hl = $('[data-editor-hl]');
  const status = $('[data-editor-status]');
  const fileLabel = $('[data-editor-file]');
  if (!tb || !chips || !input || !hl) return;

  const pat = $('.tb-pat', tb);
  const buttons = $$('.tb-btn', tb);
  let currentId = 'sunset';
  let lastGood = THEMES.sunset;

  Object.entries(THEMES).forEach(([id, t]) => {
    const label = document.createElement('label');
    label.className = 'chip';
    label.innerHTML = `<input type="radio" name="theme" value="${id}"${id === currentId ? ' checked' : ''}>` +
      `<span><i style="--sw-bg:${t.background};--sw-line:${t.borderColor || t.accentColor}"></i>${esc(t.name)}</span>`;
    chips.append(label);
  });

  function patternStyle(t, motion) {
    const kind = typeof t.pattern === 'string' ? t.pattern : (motion === 'palco' ? 'grid' : 'none');
    if (!['grid', 'dots', 'lines'].includes(kind)) return { backgroundImage: 'none' };
    const ink = color(t.patternColor) || color(t.textColor) || '#0C2B21';
    const c = rgba(ink);
    const spacing = Math.min(30, Math.max(4, num(t.patternSpacing) ?? 10));
    const base = num(t.patternOpacity) ?? (brightness(c) > 0.6 ? 0.05 : 0.075);
    const op = Math.min(1, Math.max(0, base)) * c.a;
    const ink2 = `rgb(${c.r} ${c.g} ${c.b} / ${op.toFixed(3)})`;
    const P = (v) => `calc(var(--pt) * ${v})`;
    const rows = `linear-gradient(to bottom, ${ink2} 0 ${P(1)}, transparent ${P(1)})`;
    if (kind === 'dots') {
      return {
        backgroundImage: `radial-gradient(circle at center, ${ink2} 0 ${P(0.75)}, transparent calc(var(--pt) * 0.75 + 0.6px))`,
        backgroundSize: `${P(spacing)} ${P(spacing)}`,
        backgroundPosition: `0 ${P(4.5 - spacing / 2)}`
      };
    }
    if (kind === 'lines') {
      return { backgroundImage: rows, backgroundSize: `100% ${P(spacing)}`, backgroundPosition: `0 ${P(4)}` };
    }
    return {
      backgroundImage: `linear-gradient(to right, ${ink2} 0 ${P(1)}, transparent ${P(1)}), ${rows}`,
      backgroundSize: `${P(spacing)} 100%, 100% ${P(spacing)}`,
      backgroundPosition: `${P(-1)} 0, 0 ${P(4)}`
    };
  }

  function fontStack(f) {
    if (typeof f !== 'string' || !f.trim() || /[/\\]|\.(woff2?|ttf|otf)$/i.test(f)) return 'var(--f-text)';
    return `"${f.replace(/["\\]/g, '')}", var(--f-text)`;
  }

  function applyTheme(t) {
    const motion = ['standard', 'elastica', 'palco'].includes(t.motion) ? t.motion : 'standard';
    const custom = motion !== 'palco' && (t.borderColor != null || t.borderWidth != null || t.cornerRadius != null);
    const text = color(t.textColor) || '#FFFFFF';
    const accent = color(t.accentColor);
    const s = tb.style;
    s.setProperty('--tb-bg', color(t.background) || '#000000');
    s.setProperty('--tb-btn', color(t.buttonBackground) || (custom ? 'transparent' : '#3A3A3C'));
    s.setProperty('--tb-text', text);
    s.setProperty('--tb-icon', color(t.iconColor) || text);
    s.setProperty('--tb-border', color(t.borderColor) || 'transparent');
    s.setProperty('--tb-bw', custom ? String(Math.max(0, num(t.borderWidth) ?? (color(t.borderColor) ? 2 : 0))) : '0');
    s.setProperty('--tb-radius', String(Math.max(0, custom ? (num(t.cornerRadius) ?? 8) : 7)));
    s.setProperty('--tb-accent', accent || 'rgb(255 255 255 / 0.28)');
    s.setProperty('--tb-track', color(t.trackColor) || accent || '#FFFFFF');
    s.setProperty('--tb-trackbg', color(t.trackBackground) || 'rgb(255 255 255 / 0.25)');
    s.setProperty('--tb-font', fontStack(t.font));
    s.setProperty('--tb-weight', String(Math.min(900, Math.max(100, num(t.fontWeight) ?? 400))));
    tb.dataset.motion = motion;
    tb.dataset.custom = custom ? '1' : '0';
    Object.assign(pat.style, patternStyle(t, motion));
    const name = typeof t.name === 'string' && t.name.trim() ? t.name.trim() : 'untitled';
    tb.setAttribute('aria-label', `Touch Bar preview in the ${name} theme: esc, Claude, CI main, volume, Fix, Explain and Focus buttons`);
    const note = MOTION_NOTES[motion];
    $('[data-motion-name]').textContent = note[0];
    $('[data-motion-text]').textContent = note[1];
  }

  const format = (t) => JSON.stringify(t, null, 2);

  function renderEditor(text, previous) {
    const lines = text.split('\n');
    hl.innerHTML = lines.map((line) => {
      let cls = 'ln';
      if (previous) {
        const m = /^\s*"([^"]+)"\s*:\s*(.+?),?\s*$/.exec(line);
        if (m && JSON.stringify(previous[m[1]]) !== m[2]) cls += ' is-new';
      }
      return `<span class="${cls}">${hlJsonLine(line) || ' '}</span>`;
    }).join('');
  }

  function setStatus(ok, message) {
    status.classList.toggle('is-error', !ok);
    status.textContent = message;
  }

  function wave() {
    if (reduceMotion.matches || tb.dataset.motion === 'standard') return;
    const pt = tb.clientWidth / 1004;
    buttons.forEach((b, i) => {
      b.animate(
        [
          { transform: `translateY(${-7 * pt}px) scale(0.96, 1.04)` },
          { transform: `translateY(${1.5 * pt}px) scale(1.03, 0.94)`, offset: 0.55 },
          { transform: 'translateY(0) scale(1, 1)' }
        ],
        { duration: 520, delay: i * 26, easing: 'cubic-bezier(.2,.8,.3,1)', fill: 'backwards' }
      );
    });
  }

  function loadTheme(id, animate) {
    const previous = THEMES[currentId];
    currentId = id;
    lastGood = THEMES[id];
    const text = format(lastGood);
    input.value = text;
    renderEditor(text, animate ? previous : null);
    fileLabel.textContent = `themes/${id}.json`;
    tb.classList.add('is-switching');
    applyTheme(lastGood);
    requestAnimationFrame(() => requestAnimationFrame(() => tb.classList.remove('is-switching')));
    setStatus(true, 'Valid JSON. The preview is up to date.');
    if (animate) wave();
  }

  chips.addEventListener('change', (e) => {
    if (e.target.name === 'theme') loadTheme(e.target.value, true);
  });

  function describeError(err, text) {
    const msg = String(err && err.message || 'Invalid JSON');
    let line = null;
    const lm = /line (\d+)/i.exec(msg);
    const pm = /position (\d+)/i.exec(msg);
    if (lm) line = Number(lm[1]);
    else if (pm) line = text.slice(0, Number(pm[1])).split('\n').length;
    let reason = msg.replace(/^JSON\.parse:\s*/i, '').replace(/\s*in JSON at position.*$/i, '').replace(/\s*at line \d+ column \d+.*$/i, '').trim();
    reason = reason.charAt(0).toUpperCase() + reason.slice(1);
    if (reason.length > 90) reason = 'This is not valid JSON';
    return `${line ? `Line ${line}: ` : ''}${reason.replace(/\.$/, '')}. The bar keeps the last version that worked.`;
  }

  input.addEventListener('input', () => {
    const text = input.value;
    renderEditor(text, null);
    try {
      const t = JSON.parse(text);
      if (!t || typeof t !== 'object' || Array.isArray(t)) throw new Error('A theme is one JSON object, between { and }');
      lastGood = t;
      applyTheme(t);
      setStatus(true, 'Valid JSON. The preview is up to date.');
    } catch (err) {
      setStatus(false, describeError(err, text));
    }
  });

  $('[data-reset]').addEventListener('click', () => loadTheme(currentId, false));
  $('[data-copy-editor]').addEventListener('click', async (e) => {
    confirmCopy(e.currentTarget, await copyText(input.value));
  });

  /* Pressing the bar */
  function press(btn) {
    btn.classList.add('is-down');
    btn._downAt = performance.now();
    if (reduceMotion.matches) return;
    const motion = tb.dataset.motion;
    if (motion === 'standard') return;
    const strong = motion === 'elastica';
    btn.animate(
      [
        { transform: 'scale(1, 1)' },
        { transform: strong ? 'scale(1.07, 0.82)' : 'scale(1.03, 0.92)', offset: 0.18 },
        { transform: strong ? 'scale(0.97, 1.06)' : 'scale(0.99, 1.02)', offset: 0.46 },
        { transform: 'scale(1.012, 0.99)', offset: 0.74 },
        { transform: 'scale(1, 1)' }
      ],
      { duration: strong ? 620 : 460, easing: 'cubic-bezier(.2,.7,.3,1)' }
    );
    if (!strong) return;
    const pt = tb.clientWidth / 1004;
    const i = buttons.indexOf(btn);
    buttons.forEach((other, j) => {
      if (j === i) return;
      const d = Math.abs(j - i);
      const dir = Math.sign(j - i);
      const amp = (4 / d) * pt;
      other.animate(
        [
          { transform: 'translateX(0)' },
          { transform: `translateX(${dir * amp}px)`, offset: 0.3 },
          { transform: `translateX(${-dir * amp * 0.35}px)`, offset: 0.65 },
          { transform: 'translateX(0)' }
        ],
        { duration: 540, delay: 30 + d * 45, easing: 'ease-out' }
      );
    });
  }
  function release(btn) {
    if (!btn.classList.contains('is-down')) return;
    const held = performance.now() - (btn._downAt || 0);
    setTimeout(() => btn.classList.remove('is-down'), Math.max(0, 140 - held));
  }
  buttons.forEach((btn) => {
    btn.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      press(btn);
    });
    ['pointerup', 'pointerleave', 'pointercancel'].forEach((type) => btn.addEventListener(type, () => release(btn)));
  });

  loadTheme(currentId, false);
})();
