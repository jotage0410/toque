/* Toque website: the live theme editor, the hero video, code highlighting and copy buttons.
   No dependencies. Everything degrades to readable static HTML without JavaScript.

   The editor draws a theme the way Toque does: the material presets of Toque/ThemeMaterial.swift and the
   effect geometry and timing of Toque/BarEffects.swift, in CSS, SVG and Web Animations. Effects hold a
   still frame with Reduce Motion and pause while the bar is off screen. */
(() => {
  'use strict';

  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));
  const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

  /* Themes: the factory files of Toque/ThemeLibrary.swift. The two glass themes also write out the fill,
     outline, light line and shadow that "liquidGlass" sets, with the same values, so they can be edited. */
  const THEMES = {
    native: {
      name: 'Native',
      description: 'As close to Apple\u2019s own Touch Bar as it gets: the system\u2019s graphite keys on black, white symbols and text, no outline, no pattern, no motion.',
      material: 'native',
      background: '#000000',
      textColor: '#FFFFFF',
      iconColor: '#FFFFFF',
      motion: 'standard'
    },
    'liquid-glass': {
      name: 'Liquid Glass',
      description: 'Clear glass keys: a light line along the top edge, an outline that fades out towards the bottom and a soft shadow, over a deep blue gradient. No animation.',
      material: 'liquidGlass',
      backgroundGradient: ['#2A3157', '#151A2E', '#0A0B12'],
      backgroundAngle: 0,
      buttonGradient: ['#FFFFFF17', '#FFFFFF06', '#FFFFFF0F'],
      borderGradient: ['#FFFFFF57', '#FFFFFF1A', '#FFFFFF33'],
      highlight: 0.8,
      shadow: 0.3,
      textColor: '#F5F7FF',
      iconColor: '#F5F7FF',
      accentColor: '#9DBBFF',
      trackColor: '#F5F7FF',
      trackBackground: '#FFFFFF24',
      motion: 'standard'
    },
    'liquid-glass-light': {
      name: 'Liquid Glass Light',
      description: 'The same glass on a pale silver bar, with dark ink. No animation.',
      material: 'liquidGlass',
      backgroundGradient: ['#E9EDF4', '#CBD2DE'],
      backgroundAngle: 90,
      buttonGradient: ['#FFFFFF94', '#FFFFFF3D', '#FFFFFF66'],
      borderGradient: ['#FFFFFFF2', '#FFFFFF66', '#0000001F'],
      highlight: 1,
      shadow: 0.24,
      textColor: '#1C1C1E',
      iconColor: '#1C1C1E',
      accentColor: '#0A84FF',
      trackColor: '#1C1C1E',
      trackBackground: '#1C1C1E26',
      motion: 'standard'
    },
    minimal: {
      name: 'Minimal',
      description: 'No keys and no outlines: thin white symbols and light text on black, nothing else.',
      material: 'flat',
      background: '#000000',
      buttonBackground: '#00000000',
      textColor: '#E8E8ED',
      iconColor: '#E8E8ED',
      font: 'system',
      fontWeight: 300,
      trackColor: '#E8E8ED',
      trackBackground: '#FFFFFF1F',
      motion: 'standard'
    },
    rgb: {
      name: 'RGB',
      description: 'Black keys outlined in moving rainbow light, like a gaming keyboard. Animated; it holds still with Reduce Motion and in Low Power Mode.',
      material: 'outline',
      background: '#000000',
      borderColor: '#FFFFFF14',
      borderWidth: 1.5,
      cornerRadius: 8,
      textColor: '#FFFFFF',
      iconColor: '#FFFFFF',
      effect: { type: 'spectrum', speed: 1, intensity: 1, target: 'borders' },
      motion: 'standard'
    },
    palco: {
      name: 'Palco',
      description: 'Squared paper, a marker highlight under the finger, mango stamps and the Toque key living in the middle (add {"type": "palco"}).',
      background: '#F6F8F1',
      textColor: '#0C2B21',
      iconColor: '#0C2B21',
      accentColor: '#FFE14A',
      stampColor: '#FF7A2F',
      characterColor: '#FFE14A',
      trackColor: '#FFE14A',
      trackBackground: '#0C2B21',
      pattern: 'grid',
      patternSpacing: 10,
      patternOpacity: 0.075,
      font: 'bricolage-grotesque.woff2',
      fontWeight: 800,
      motion: 'palco'
    }
  };

  /* The chip swatch and a suggestion for each theme */
  const RAINBOW = ['#FF2D55', '#FF9500', '#FFD60A', '#34C759', '#00C7FF', '#5856D6', '#AF52DE'];
  const META = {
    native: {
      swatch: '#000', line: '#3A3A3C',
      try: 'Try <code>"material": "liquidGlass"</code>, or add <code>"effect": "aurora"</code>.'
    },
    'liquid-glass': {
      swatch: 'linear-gradient(90deg, #2A3157, #151A2E 55%, #0A0B12)', line: 'rgb(255 255 255 / 0.42)',
      try: 'Try <code>"highlight": 0.3</code> for a quieter edge, or another first colour in <code>"backgroundGradient"</code>.'
    },
    'liquid-glass-light': {
      swatch: 'linear-gradient(180deg, #E9EDF4, #CBD2DE)', line: '#FFFFFF',
      try: 'Try <code>"material": "frosted"</code>, or <code>"shadow": 0.6</code>.'
    },
    minimal: {
      swatch: '#000', line: 'rgb(232 232 237 / 0.55)',
      try: 'Try <code>"material": "outline"</code>, or a <code>"fontWeight"</code> of <code>500</code>.'
    },
    rgb: {
      swatch: `radial-gradient(circle, #000 0 50%, transparent 52%), conic-gradient(${RAINBOW.join(', ')}, ${RAINBOW[0]})`, line: 'transparent',
      try: 'Try <code>"type": "chase"</code>, a <code>"speed"</code> of <code>3</code>, or <code>"target": "text"</code>.'
    },
    palco: {
      swatch: '#F6F8F1', line: '#FFE14A',
      try: 'Press a button: the marker follows your finger. Try <code>"accentColor": "#B8E986"</code>.'
    }
  };

  const MATERIAL_NAMES = { solid: 'Solid colours', native: 'Native keys', liquidGlass: 'Liquid glass', frosted: 'Frosted glass', outline: 'Outline', flat: 'Flat' };
  const FX_NAMES = { spectrum: 'Spectrum', wave: 'Wave', chase: 'Chase', aurora: 'Aurora', starlight: 'Starlight', breathing: 'Breathing', ripple: 'Ripple', reactive: 'Reactive' };
  const FX_WHERE = { background: 'the bar', buttons: 'the keys', borders: 'the outlines', text: 'the text' };
  const FX_HINTS = {
    spectrum: 'The rainbow slides slowly along.',
    wave: 'Bands of colour run left to right.',
    chase: 'A beam runs round each outline, like an LED strip.',
    aurora: 'Soft clouds of colour drift and blend.',
    starlight: 'Small points of light twinkle and come back somewhere else.',
    breathing: 'The colours light up and go out, one at a time.',
    ripple: 'Still until you press a button on the bar: then a ring of light leaves your finger.',
    reactive: 'Press a button on the bar: it lights up in the next colour and fades.'
  };

  /* Colour helpers */
  const HEX = /^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i;
  const color = (v) => (typeof v === 'string' && HEX.test(v.trim()) ? v.trim() : null);
  const num = (v) => (typeof v === 'number' && Number.isFinite(v) ? v : null);
  const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
  const unit = (v) => (num(v) == null ? null : clamp(v, 0, 1));
  function rgba(hex) {
    let h = hex.slice(1);
    if (h.length === 3) h = h.split('').map((c) => c + c).join('');
    return {
      r: parseInt(h.slice(0, 2), 16), g: parseInt(h.slice(2, 4), 16), b: parseInt(h.slice(4, 6), 16),
      a: h.length === 8 ? parseInt(h.slice(6, 8), 16) / 255 : 1
    };
  }
  const W = (a) => ({ r: 255, g: 255, b: 255, a });
  const K = (a) => ({ r: 0, g: 0, b: 0, a });
  const css = (c, k = 1) => `rgb(${c.r} ${c.g} ${c.b} / ${+(c.a * k).toFixed(3)})`;
  const hexOf = (c) => '#' + [c.r, c.g, c.b].map((v) => Math.round(v).toString(16).padStart(2, '0')).join('');
  const brightness = ({ r, g, b }) => Math.max(r, g, b) / 255;
  /* Perceived lightness, as Toque decides whether a bar is dark (a translucent colour sits on black) */
  function lightness(c) {
    const lin = (v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
    const l = 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
    return Math.pow(l, 1 / 2.2) * c.a;
  }
  function average(list) {
    const n = list.length;
    return list.reduce((s, c) => ({ r: s.r + c.r / n, g: s.g + c.g / n, b: s.b + c.b / n, a: s.a + c.a / n }), { r: 0, g: 0, b: 0, a: 0 });
  }
  function mix(hexA, base, k) {
    const a = rgba(hexA), b = typeof base === 'string' ? parseCss(base) : base;
    return `rgb(${Math.round(b.r + (a.r - b.r) * k)} ${Math.round(b.g + (a.g - b.g) * k)} ${Math.round(b.b + (a.b - b.b) * k)})`;
  }
  function parseCss(value) {
    const m = /rgba?\(\s*([\d.]+)[ ,]+([\d.]+)[ ,]+([\d.]+)/.exec(value);
    return m ? { r: +m[1], g: +m[2], b: +m[3], a: 1 } : (color(value) ? rgba(value) : { r: 255, g: 255, b: 255, a: 1 });
  }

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
        $(':scope > .tb-ic use', ch).setAttribute('href', busy ? '#i-circle-arrow-up' : '#i-circle-check');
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
  const fxLayer = $('.tb-fx', tb);
  const buttons = $$('.tb-btn', tb);
  const fxButtons = buttons.filter((b) => !b.classList.contains('tb-slider'));
  const letters = $$('.tb-name span', tb);
  let currentId = 'liquid-glass';
  let lastGood = THEMES[currentId];

  Object.entries(THEMES).forEach(([id, t]) => {
    const label = document.createElement('label');
    label.className = 'chip';
    label.innerHTML = `<input type="radio" name="theme" value="${id}"${id === currentId ? ' checked' : ''}>` +
      `<span><i style="--sw-bg:${META[id].swatch};--sw-line:${META[id].line}"></i>${esc(t.name)}</span>`;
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
    if (typeof f !== 'string' || !f.trim() || f.trim().toLowerCase() === 'system' || /[/\\]|\.(woff2?|ttf|otf)$/i.test(f)) return 'var(--f-text)';
    return `"${f.replace(/["\\]/g, '')}", var(--f-text)`;
  }

  /* Materials: the presets of Toque/ThemeMaterial.swift, for a dark or a light bar */
  const MATERIALS = ['solid', 'native', 'liquidGlass', 'frosted', 'outline', 'flat'];
  function materialKind(v) {
    if (typeof v !== 'string') return null;
    const folded = v.toLowerCase().replace(/[^a-z]/g, '');
    return MATERIALS.find((m) => m.toLowerCase() === folded) || null;
  }
  function preset(kind, dark) {
    switch (kind) {
      case 'liquidGlass':
        return dark
          ? { fill: [W(0.09), W(0.025), W(0.06)], border: [W(0.34), W(0.1), W(0.2)], bw: 0.75, r: 13, h: 0.8, s: 0.3, inset: 2 }
          : { fill: [W(0.58), W(0.24), W(0.4)], border: [W(0.95), W(0.4), K(0.12)], bw: 0.75, r: 13, h: 1, s: 0.24, inset: 2 };
      case 'frosted':
        return dark
          ? { fill: [W(0.22), W(0.15)], border: [W(0.2), W(0.08)], bw: 0.75, r: 9, h: 0.22, s: 0.2, inset: 2 }
          : { fill: [W(0.66), W(0.54)], border: [W(0.8), K(0.05)], bw: 0.75, r: 9, h: 0.3, s: 0.12, inset: 2 };
      case 'outline':
        return { fill: [], border: [dark ? W(0.38) : K(0.28)], bw: 1, r: 8, h: 0, s: 0, inset: 1.5 };
      case 'flat':
        return { fill: [dark ? W(0.13) : K(0.07)], border: [], bw: 0, r: 7, h: 0, s: 0, inset: 0 };
      default:
        return { fill: [], border: [], bw: 2, r: 8, h: 0, s: 0, inset: 0 };
    }
  }

  /* Effects: "effect" as Toque reads it (a name or an object; bad values fall back, nothing throws) */
  const FX_TYPES = ['spectrum', 'breathing', 'wave', 'aurora', 'chase', 'starlight', 'ripple', 'reactive', 'none'];
  const FX_TARGETS = ['background', 'buttons', 'borders', 'text'];
  function parseEffect(v) {
    if (typeof v === 'string') {
      const k = v.toLowerCase();
      return { kind: FX_TYPES.includes(k) ? k : 'none', colors: RAINBOW, speed: 1, intensity: 0.7, target: 'background' };
    }
    if (!v || typeof v !== 'object' || Array.isArray(v)) return null;
    const type = typeof v.type === 'string' ? v.type.toLowerCase() : '';
    const target = typeof v.target === 'string' ? v.target.toLowerCase() : '';
    const colors = Array.isArray(v.colors) ? v.colors.map(color).filter(Boolean) : [];
    return {
      kind: FX_TYPES.includes(type) ? type : 'none',
      colors: colors.length ? colors : RAINBOW,
      speed: clamp(num(v.speed) ?? 1, 0.25, 4),
      intensity: clamp(num(v.intensity) ?? 0.7, 0, 1),
      target: FX_TARGETS.includes(target) ? target : 'background'
    };
  }

  /* A theme file, resolved the way the app draws it */
  function resolve(t) {
    const motion = ['standard', 'elastica', 'palco'].includes(t.motion) ? t.motion : 'standard';
    const kind = materialKind(t.material);
    const list = (v) => (Array.isArray(v) ? v.map(color).filter(Boolean) : []);
    let grad = list(t.backgroundGradient);
    let bg = color(t.background);
    let angle = num(t.backgroundAngle);
    if (kind === 'native' && !bg && !grad.length) bg = '#000000';
    if (kind === 'liquidGlass' && !bg && !grad.length) { grad = ['#1B2034', '#0B0C14']; angle = angle ?? 0; }
    angle = angle ?? 90;
    const bgList = (grad.length ? grad : bg ? [bg] : []).map(rgba);
    const dark = !bgList.length || bgList.reduce((s, c) => s + lightness(c), 0) / bgList.length < 0.45;

    let text = color(t.textColor);
    let icon = color(t.iconColor);
    if (kind === 'native') { text = text || '#FFFFFF'; icon = icon || '#FFFFFF'; }
    if (kind && kind !== 'solid' && kind !== 'native' && !dark) { text = text || '#1C1C1F'; icon = icon || '#1C1C1F'; }
    text = text || '#FFFFFF';
    icon = icon || text;

    const fills = list(t.buttonGradient);
    const borders = list(t.borderGradient);
    const keys = {
      fill: fills.length ? fills : color(t.buttonBackground) ? [color(t.buttonBackground)] : null,
      border: borders.length ? borders : color(t.borderColor) ? [color(t.borderColor)] : null,
      bw: num(t.borderWidth), r: num(t.cornerRadius), h: unit(t.highlight), s: unit(t.shadow), o: unit(t.buttonOpacity)
    };
    const needsRenderer = fills.length > 0 || borders.length > 0 || keys.h != null || keys.s != null || keys.o != null;
    const accent = color(t.accentColor);
    let body;
    let custom = false;
    if (motion === 'palco') {
      body = { mode: 'palco', fill: [], border: [], bw: 0, r: 7, h: 0, s: 0, o: 1, iy: 1, ix: 0, ring: 1.25 };
    } else if (kind === 'native') {
      body = { mode: 'legacy', fill: [rgba('#3A3A3C')], border: [], bw: 0, r: 6, h: 0, s: 0, o: 1, iy: 1, ix: 0, ring: 1.25 };
    } else if ((kind || 'solid') === 'solid' && !needsRenderer) {
      custom = t.borderColor != null || t.borderWidth != null || t.cornerRadius != null;
      const bb = color(t.buttonBackground);
      if (custom) {
        const bc = color(t.borderColor);
        const bw = Math.max(0, keys.bw ?? (bc ? 2 : 0));
        body = { mode: 'legacy', fill: bb ? [rgba(bb)] : [], border: bc ? [rgba(bc)] : [], bw: bc ? bw : 0, r: Math.max(0, keys.r ?? 8),
          h: 0, s: 0, o: 1, iy: 1, ix: 0, ring: Math.max(1.25, bw) };
      } else {
        body = { mode: 'legacy', fill: [rgba(bb || '#3A3A3C')], border: [], bw: 0, r: 7, h: 0, s: 0, o: 1, iy: 1, ix: 0, ring: 1.25 };
      }
    } else {
      const p = preset(kind || 'solid', dark);
      const border = keys.border ? keys.border.map(rgba) : p.border;
      const bw = border.length ? clamp(keys.bw ?? p.bw, 0, 6) : 0;
      body = {
        mode: 'material', kind: kind || 'solid',
        fill: keys.fill ? keys.fill.map(rgba) : p.fill, border, bw, r: Math.max(0, keys.r ?? p.r),
        h: keys.h ?? p.h, s: keys.s ?? p.s, o: keys.o ?? 1, iy: p.inset, ix: p.inset > 0 ? 1.5 : 0, ring: Math.max(1.25, bw)
      };
    }

    let slider = 'bezel';
    if (body.mode === 'palco') slider = 'palco';
    else if (body.mode === 'legacy') slider = motion === 'elastica' ? 'elastica' : 'bezel';
    else if (body.kind === 'liquidGlass' || body.kind === 'frosted') slider = 'glass';
    else if (body.kind === 'outline') slider = 'outline';
    else if (body.kind === 'flat') slider = 'flat';

    return {
      motion, kind, dark, custom, body, slider, text, icon, accent,
      bgColor: grad.length ? '#000000' : (bg || '#000000'),
      bgImage: grad.length ? `linear-gradient(${angle + 90}deg, ${(grad.length === 1 ? [grad[0], grad[0]] : grad).join(', ')})` : 'none',
      base: bgList.length ? hexOf(average(bgList)) : '#000000',
      effect: parseEffect(t.effect),
      weight: num(t.fontWeight) ?? (motion === 'palco' ? 700 : 400)
    };
  }

  function fillCss(b) {
    const layers = [];
    if (b.mode === 'material' && b.h > 0) layers.push(`linear-gradient(180deg, rgb(255 255 255 / ${+(0.16 * b.h).toFixed(3)}) 0%, rgb(255 255 255 / 0) 55%)`);
    if (b.fill.length) layers.push(gradCss(b.fill, b.o));
    return layers.join(', ') || 'none';
  }
  function gradCss(list, k = 1) {
    return list.length === 1
      ? `linear-gradient(${css(list[0], k)}, ${css(list[0], k)})`
      : `linear-gradient(180deg, ${list.map((c) => css(c, k)).join(', ')})`;
  }

  function applyTheme(t) {
    const R = resolve(t);
    const b = R.body;
    const bh = 30 - 2 * b.iy;
    const s = tb.style;
    s.setProperty('--tb-bg', R.bgColor);
    s.setProperty('--tb-bg-img', R.bgImage);
    s.setProperty('--tb-base', R.base);
    s.setProperty('--tb-text', R.text);
    s.setProperty('--tb-icon', R.icon);
    s.setProperty('--tb-accent', R.accent || 'rgb(255 255 255 / 0.28)');
    s.setProperty('--tb-track', color(t.trackColor) || R.accent || (R.dark ? '#FFFFFF' : '#1C1C1F'));
    s.setProperty('--tb-trackbg', color(t.trackBackground) || (R.dark ? 'rgb(255 255 255 / 0.25)' : 'rgb(0 0 0 / 0.15)'));
    s.setProperty('--tb-knob', b.mode === 'material' ? (R.dark ? '#2C2C2E' : '#FFFFFF') : (b.fill.length ? css(b.fill[0]) : '#3A3A3C'));
    s.setProperty('--tb-font', fontStack(t.font));
    s.setProperty('--tb-weight', String(clamp(R.weight, 100, 900)));
    s.setProperty('--b-iy', String(b.iy));
    s.setProperty('--b-ix', String(b.ix));
    s.setProperty('--b-r', String(b.r));
    s.setProperty('--b-r2', String(Math.max(0, b.r - b.bw)));
    s.setProperty('--b-reff', String(Math.min(b.r, bh / 2)));
    s.setProperty('--b-bh', String(bh));
    s.setProperty('--b-bw', String(b.bw));
    s.setProperty('--b-h', String(b.h));
    s.setProperty('--b-fill', fillCss(b));
    s.setProperty('--b-border', b.border.length && b.bw > 0 ? gradCss(b.border) : 'none');
    s.setProperty('--b-shadow', b.s > 0 ? `0 calc(var(--pt) * 1) calc(var(--pt) * 2.6) rgb(0 0 0 / ${+(0.55 * b.s).toFixed(3)})` : 'none');
    s.setProperty('--b-press', b.mode === 'material' ? (R.dark ? 'rgb(255 255 255 / 0.16)' : 'rgb(0 0 0 / 0.08)') : (R.accent || 'rgb(255 255 255 / 0.28)'));
    tb.dataset.motion = R.motion;
    tb.dataset.body = b.mode;
    tb.dataset.line = b.mode === 'material' && b.h > 0 ? (b.kind === 'liquidGlass' ? 'glass' : 'linear') : 'none';
    tb.dataset.slider = R.slider;
    tb.dataset.custom = R.custom ? '1' : '0';
    tb.dataset.dark = R.dark ? '1' : '0';
    Object.assign(pat.style, patternStyle(t, R.motion));

    const name = typeof t.name === 'string' && t.name.trim() ? t.name.trim() : 'untitled';
    const fx = R.effect && R.effect.kind !== 'none' && R.effect.intensity > 0 ? R.effect : null;
    tb.setAttribute('aria-label', `Touch Bar preview in the ${name} theme${fx ? `, with the ${FX_NAMES[fx.kind]} effect` : ''}: esc, Claude, CI main, volume, Fix, Explain and Focus buttons`);
    describe(t, R, fx);
    buildEffects(R);
    palcoShout(R.motion === 'palco');
  }

  /* The notes beside the editor follow the file */
  const noteKind = $('[data-note-kind]');
  const noteName = $('[data-note-name]');
  const noteText = $('[data-note-text]');
  const noteTry = $('[data-note-try]');
  const fxPick = $('[data-fx-pick]');
  const fxPills = $('[data-fx-pills]');
  const fxHint = $('[data-fx-hint]');
  function describe(t, R, fx) {
    const parts = [];
    if (R.motion === 'palco') parts.push('Palco motion');
    else parts.push(MATERIAL_NAMES[R.kind || 'solid']);
    if (R.motion === 'elastica') parts.push('El\u00e1stica motion');
    const where = fx && R.motion === 'palco' && fx.target !== 'background' ? null : fx;
    parts.push(where ? `${FX_NAMES[fx.kind]} on ${FX_WHERE[fx.target]}` : 'no effect');
    if (noteKind) noteKind.textContent = parts.join(' \u00b7 ');
    if (noteName) noteName.textContent = typeof t.name === 'string' && t.name.trim() ? t.name.trim() : 'Untitled theme';
    if (noteText) noteText.textContent = typeof t.description === 'string' ? t.description : '';
    if (fxPills) {
      const active = fx ? fx.kind : 'none';
      $$('button', fxPills).forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.fx === active)));
    }
    if (fxHint) {
      let hint = fx ? FX_HINTS[fx.kind] : 'Pick one to add it to the file. It is a few lines of JSON.';
      if (fx && R.motion === 'palco' && fx.target !== 'background') hint = 'Palco draws effects only behind the bar: set "target" to "background".';
      else if (fx && reduceMotion.matches) hint += ' Reduce Motion is on, so it holds a still frame.';
      fxHint.textContent = hint;
    }
  }

  /* Effects: SVG layers in bar points, animated with Web Animations. One shared start, like Toque's epoch,
     keeps neighbouring keys in one continuous effect. */
  const NS = 'http://www.w3.org/2000/svg';
  const BAR = { w: 1004, h: 30 };
  let uid = 0;
  const FX = { anims: [], sig: '', epoch: 0, visible: true, fx: null, R: null, hosts: [], barDefs: null, barG: null, textEls: [], colorIndex: 0 };

  function S(name, attrs, parent) {
    const node = document.createElementNS(NS, name);
    if (attrs) for (const k in attrs) node.setAttribute(k, attrs[k]);
    if (parent) parent.append(node);
    return node;
  }
  function stop(grad, offset, c, opacity) {
    S('stop', { offset: clamp(offset, 0, 1).toFixed(4), 'stop-color': c, 'stop-opacity': opacity }, grad);
  }
  function loop(node, frames, seconds, opts = {}) {
    const duration = Math.max(0.05, seconds);
    const anim = node.animate(frames, {
      duration: duration * 1000,
      iterations: Infinity,
      easing: opts.easing || 'linear',
      direction: opts.direction || 'normal',
      delay: -(((opts.offset || 0) % duration + duration) % duration) * 1000
    });
    anim.startTime = FX.epoch;
    if (!FX.visible) anim.pause();
    FX.anims.push(anim);
    return anim;
  }
  const ease = (frames, easing) => frames.map((f, i) => (i < frames.length - 1 ? { ...f, easing } : f));
  function seeded(seed) {
    let s = (Math.imul(seed | 0, 2654435761) >>> 0) || 1;
    return () => { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return (s % 10000) / 10000; };
  }

  /* Colours side by side that slide right: a smooth rainbow, or soft bands with dark between them.
     The gradient repeats every `period` points and is anchored to the bar, so keys line up. */
  function band(defs, g, colors, size, x0, still, period, gap, pps, bandWidth = 0.5) {
    const id = `tbfx${++uid}`;
    const grad = S('linearGradient', { id, gradientUnits: 'userSpaceOnUse', x1: -x0, y1: 0, x2: period - x0, y2: 0, spreadMethod: 'repeat' }, defs);
    const n = colors.length;
    if (gap) {
      colors.forEach((c, i) => {
        const mid = (i + 0.5) / n;
        const half = (bandWidth / n) / 2;
        stop(grad, mid - half, c, 0);
        stop(grad, mid, c, 1);
        stop(grad, mid + half, c, 0);
      });
    } else {
      colors.forEach((c, i) => stop(grad, i / n, c, 1));
      stop(grad, 1, colors[0], 1);
    }
    const rect = S('rect', { x: -period, y: 0, width: size.w + 2 * period, height: size.h, fill: `url(#${id})` }, g);
    if (!still) loop(rect, [{ transform: 'translateX(0px)' }, { transform: `translateX(${period}px)` }], period / Math.max(1, pps));
  }

  /* The colours light up and go out one after another; on the bar, an underglow rising from the bottom */
  function breathing(defs, g, fx, size, still, isBar) {
    const holder = S('g', null, g);
    if (isBar) {
      const gid = `tbfx${++uid}`;
      const mid = `tbfx${++uid}`;
      const lg = S('linearGradient', { id: gid, x1: 0, y1: 0, x2: 0, y2: 1 }, defs);
      stop(lg, 0, '#FFFFFF', 0.08);
      stop(lg, 0.6, '#FFFFFF', 0.55);
      stop(lg, 1, '#FFFFFF', 1);
      const mask = S('mask', { id: mid, maskUnits: 'userSpaceOnUse', x: 0, y: 0, width: size.w, height: size.h }, defs);
      S('rect', { x: 0, y: 0, width: size.w, height: size.h, fill: `url(#${gid})` }, mask);
      holder.setAttribute('mask', `url(#${mid})`);
    }
    const glow = S('g', null, holder);
    const rect = S('rect', { x: 0, y: 0, width: size.w, height: size.h, fill: fx.colors[0] }, glow);
    if (still) { glow.setAttribute('opacity', '0.85'); return; }
    const n = fx.colors.length;
    const total = (3.2 / fx.speed) * n;
    const tint = fx.colors.map((c, i) => ({ fill: c, offset: i / n, easing: 'steps(1, end)' }));
    tint.push({ fill: fx.colors[n - 1], offset: 1 });
    loop(rect, tint, total);
    const frames = [{ opacity: 0.04, offset: 0 }];
    for (let i = 0; i < n; i++) frames.push({ opacity: 1, offset: (i + 0.5) / n }, { opacity: 0.04, offset: (i + 1) / n });
    loop(glow, ease(frames, 'ease-in-out'), total);
  }

  /* Soft clouds of colour that drift and melt into each other */
  function aurora(defs, g, fx, size, x0, still, isBar) {
    const count = isBar ? 5 : 2;
    const rnd = seeded(Math.abs(Math.round(x0)) + 7);
    for (let i = 0; i < count; i++) {
      const c = fx.colors[i % fx.colors.length];
      const id = `tbfx${++uid}`;
      const rg = S('radialGradient', { id }, defs);
      stop(rg, 0, c, 1);
      stop(rg, 0.42, c, 0.42);
      stop(rg, 1, c, 0);
      const w = isBar ? Math.max(240, size.w * 0.42) : Math.max(40, size.w * 1.25);
      const h = isBar ? Math.max(96, size.h * 3.4) : Math.max(48, size.h * 2.4);
      const home = S('g', { transform: `translate(${((i + 0.5) / count) * size.w} ${size.h * (0.25 + 0.5 * rnd())})` }, g);
      const blob = S('ellipse', { cx: 0, cy: 0, rx: w / 2, ry: h / 2, fill: `url(#${id})` }, home);
      if (still) continue;
      const reach = isBar ? size.w * 0.32 : size.w * 0.6;
      const drift = [0, 1, 2, 3].map((k) => {
        const dx = k === 0 ? 0 : (rnd() * 2 - 1) * reach;
        const dy = k === 0 ? 0 : (rnd() * 2 - 1) * size.h * 0.6;
        return { transform: `translate(${dx.toFixed(1)}px, ${dy.toFixed(1)}px)` };
      });
      loop(blob, ease(drift, 'ease-in-out'), (11 + 3.5 * i) / fx.speed, { direction: 'alternate', offset: i * 1.7 });
      loop(blob, ease([0.55, 1, 0.7, 0.9, 0.55].map((o) => ({ opacity: o })), 'ease-in-out'), (7 + 2 * i) / fx.speed, { direction: 'alternate', offset: i });
    }
  }

  /* Small points of light that twinkle and come back somewhere else */
  function starlight(defs, g, fx, size, x0, still) {
    const count = Math.max(2, Math.min(40, Math.round((size.w * size.h) / 1100)));
    const rnd = seeded(Math.abs(Math.round(x0 * 13)) + 101);
    const dots = {};
    const dot = (c) => {
      if (!dots[c]) {
        const id = `tbfx${++uid}`;
        const rg = S('radialGradient', { id }, defs);
        stop(rg, 0, '#FFFFFF', 1);
        stop(rg, 0.18, c, 1);
        stop(rg, 0.45, c, 0.35);
        stop(rg, 1, c, 0);
        dots[c] = id;
      }
      return dots[c];
    };
    for (let i = 0; i < count; i++) {
      const side = 4 + rnd() * 5;
      const place = () => [2 + rnd() * Math.max(1, size.w - 4), 2 + rnd() * Math.max(1, size.h - 4)];
      const first = place();
      const pos = S('g', null, g);
      const star = S('circle', { cx: 0, cy: 0, r: side / 2, fill: `url(#${dot(fx.colors[i % fx.colors.length])})` }, pos);
      if (still) {
        pos.setAttribute('transform', `translate(${first[0]} ${first[1]})`);
        star.setAttribute('opacity', (0.35 + 0.65 * rnd()).toFixed(2));
        continue;
      }
      const cycles = 3;
      const spots = [first, place(), place()];
      const duration = ((2.4 + 1.8 * rnd()) * cycles) / fx.speed;
      const offset = rnd() * 5;
      const moves = spots.map((p, k) => ({ transform: `translate(${p[0].toFixed(1)}px, ${p[1].toFixed(1)}px)`, offset: k / cycles, easing: 'steps(1, end)' }));
      moves.push({ transform: moves[moves.length - 1].transform, offset: 1 });
      loop(pos, moves, duration, { offset });
      const blink = [];
      for (let c = 0; c < cycles; c++) {
        const start = c / cycles;
        const len = 1 / cycles;
        const peak = start + len * (0.15 + 0.5 * rnd());
        const at = [start, Math.max(start, peak - 0.18 * len), peak, Math.min(start + len, peak + 0.66 * len), start + len];
        [0, 0, 1, 0, 0].forEach((o, k) => blink.push({ opacity: o, offset: Math.min(1, at[k]) }));
      }
      loop(star, blink, duration, { offset });
    }
  }

  /* A beam that runs round an outline like a lit LED strip, over a faint track, with a soft glow */
  function chaseRing(defs, g, fx, x0, still, box, radius, width, isBar) {
    const rw = box.w - width;
    const rh = box.h - width;
    const r = Math.max(0, Math.min(radius - width / 2, rh / 2));
    const perimeter = 2 * (rw + rh) - (8 - 2 * Math.PI) * r;
    if (perimeter <= 4) return;
    const beam = Math.min(isBar ? 260 : 64, Math.max(14, perimeter * (isBar ? 0.14 : 0.3)));
    const travel = (isBar ? 360 : 120) * fx.speed;
    const period = isBar ? 560 : 420;
    const id = `tbfx${++uid}`;
    const grad = S('linearGradient', { id, gradientUnits: 'userSpaceOnUse', x1: -x0, y1: 0, x2: period - x0, y2: 0, spreadMethod: 'repeat' }, defs);
    fx.colors.forEach((c, i) => stop(grad, i / fx.colors.length, c, 1));
    stop(grad, 1, fx.colors[0], 1);
    const shape = (attrs) => S('rect', Object.assign({
      x: box.x + width / 2, y: box.y + width / 2, width: rw, height: rh, rx: r, ry: r, fill: 'none', stroke: `url(#${id})`
    }, attrs), g);
    shape({ 'stroke-width': width, opacity: still ? 0.75 : 0.2 });
    if (still) return;
    [[width + 3, 0.32], [width, 1]].forEach(([lineWidth, opacity]) => {
      const dash = shape({ 'stroke-width': lineWidth, opacity, 'stroke-linecap': 'round', 'stroke-dasharray': `${beam.toFixed(2)} ${(perimeter - beam).toFixed(2)}` });
      loop(dash, [{ strokeDashoffset: '0px' }, { strokeDashoffset: `${(-perimeter).toFixed(2)}px` }], perimeter / travel, { offset: x0 / travel });
    });
  }

  /* The moving colour of an effect, filling `size`. Ripple and Reactive return the layer that flashes. */
  function content(defs, g, fx, size, x0, still, isBar) {
    const sp = fx.speed;
    const n = fx.colors.length;
    switch (fx.kind) {
      case 'spectrum': band(defs, g, fx.colors, size, x0, still, isBar ? 560 : 420, false, 70 * sp); return null;
      case 'wave': band(defs, g, fx.colors, size, x0, still, n * 150, true, 150 * sp); return null;
      case 'chase': band(defs, g, fx.colors, size, x0, still, n * 460, true, 300 * sp, 0.18); return null;
      case 'breathing': breathing(defs, g, fx, size, still, isBar); return null;
      case 'aurora': aurora(defs, g, fx, size, x0, still, isBar); return null;
      case 'starlight': starlight(defs, g, fx, size, x0, still); return null;
      default: return S('rect', { x: 0, y: 0, width: size.w, height: size.h, fill: fx.colors[0], opacity: 0 }, g);
    }
  }

  function ringMask(defs, size, radius, width) {
    const id = `tbfx${++uid}`;
    const mask = S('mask', { id, maskUnits: 'userSpaceOnUse', x: 0, y: 0, width: size.w, height: size.h }, defs);
    S('rect', {
      x: width / 2, y: width / 2, width: Math.max(0, size.w - width), height: Math.max(0, size.h - width),
      rx: Math.max(0, radius - width / 2), fill: 'none', stroke: '#FFFFFF', 'stroke-width': width
    }, mask);
    return id;
  }

  function measure() {
    const ptPx = tb.clientWidth / 1004 || 1;
    return fxButtons.map((btn) => ({ btn, x: btn.offsetLeft / ptPx, w: btn.offsetWidth / ptPx }));
  }

  function clearEffects() {
    FX.anims.forEach((a) => a.cancel());
    FX.anims = [];
    fxLayer.replaceChildren();
    fxLayer.style.opacity = '';
    $$('.tb-fxh', tb).forEach((n) => n.remove());
    FX.hosts = [];
    FX.barDefs = null;
    FX.barG = null;
    FX.textEls = [];
    delete tb.dataset.fx;
  }

  function buildEffects(R) {
    const fx = R.effect && R.effect.kind !== 'none' && R.effect.intensity > 0 ? R.effect : null;
    const still = reduceMotion.matches;
    const palco = R.body.mode === 'palco';
    const geo = fx ? measure() : [];
    const sig = JSON.stringify([fx, palco, R.body.iy, R.body.ix, R.body.r, R.body.ring, R.text, R.icon, still,
      geo.map((g) => [Math.round(g.x * 2), Math.round(g.w * 2)])]);
    FX.R = R;
    FX.fx = fx;
    if (sig === FX.sig) return;
    FX.sig = sig;
    clearEffects();
    if (!fx || (palco && fx.target !== 'background')) return;
    FX.epoch = document.timeline && document.timeline.currentTime != null ? document.timeline.currentTime : performance.now();
    tb.dataset.fx = fx.kind;

    if (fx.target === 'background') {
      fxLayer.style.opacity = String(fx.intensity);
      FX.barDefs = S('defs', null, fxLayer);
      FX.barG = S('g', null, fxLayer);
      if (fx.kind === 'chase') chaseRing(FX.barDefs, FX.barG, fx, 0, still, { x: 0.75, y: 0.75, w: BAR.w - 1.5, h: BAR.h - 1.5 }, 6, 1.5, true);
      else content(FX.barDefs, FX.barG, fx, BAR, 0, still, true);
      return;
    }

    if (fx.target === 'text') {
      textEffect(fx, geo, still);
      return;
    }

    geo.forEach((g) => {
      const body = $(':scope > .tb-body', g.btn);
      if (!body) return;
      const size = { w: g.w - 2 * R.body.ix, h: 30 - 2 * R.body.iy };
      const x0 = g.x + R.body.ix;
      const r = Math.min(R.body.r, size.h / 2, size.w / 2);
      const svg = S('svg', { class: 'tb-fxh', viewBox: `0 0 ${size.w.toFixed(2)} ${size.h}`, preserveAspectRatio: 'none', 'aria-hidden': 'true', focusable: 'false' });
      svg.style.opacity = String(fx.intensity);
      const defs = S('defs', null, svg);
      const layer = S('g', null, svg);
      let flash = null;
      if (fx.target === 'borders' && fx.kind === 'chase') {
        chaseRing(defs, layer, fx, x0, still, { x: 0, y: 0, w: size.w, h: size.h }, r, R.body.ring, false);
      } else {
        if (fx.target === 'borders') layer.setAttribute('mask', `url(#${ringMask(defs, size, r, R.body.ring)})`);
        flash = content(defs, layer, fx, size, x0, still, false);
      }
      body.append(svg);
      FX.hosts.push({ mid: x0 + size.w / 2, btn: g.btn, flash });
    });
  }

  /* Text and icons: the colour itself moves, mixed into the theme's ink by the intensity */
  function textEffect(fx, geo, still) {
    const k = fx.intensity;
    const n = fx.colors.length;
    const sp = fx.speed;
    geo.forEach((g, gi) => {
      $$(':scope > .tb-t, :scope > .tb-ic', g.btn).forEach((el) => {
        const base = parseCss(getComputedStyle(el).color);
        const m = (c) => mix(c, base, k);
        const baseCss = css(base);
        FX.textEls.push({ el, btn: g.btn, base: baseCss, mix: m });
        if (['ripple', 'reactive'].includes(fx.kind)) return;
        const rnd = seeded(Math.round(g.x * 7) + gi);
        if (still) {
          const c = fx.colors[Math.floor((g.x / 1004) * n) % n];
          loopStill(el, fx.kind === 'starlight' ? (rnd() > 0.5 ? m(c) : baseCss) : m(c));
          return;
        }
        let frames;
        let duration;
        let offset = 0;
        const reverse = [0, ...Array.from({ length: n - 1 }, (_, j) => n - 1 - j)];
        if (fx.kind === 'spectrum' || fx.kind === 'aurora') {
          const pps = (fx.kind === 'aurora' ? 30 : 70) * sp;
          duration = 420 / pps;
          frames = reverse.map((ci, j) => ({ color: m(fx.colors[ci]), offset: j / n }));
          frames.push({ color: m(fx.colors[0]), offset: 1 });
          offset = duration - ((g.x / pps) % duration);
          frames = ease(frames, fx.kind === 'aurora' ? 'ease-in-out' : 'linear');
        } else if (fx.kind === 'wave' || fx.kind === 'chase') {
          const chase = fx.kind === 'chase';
          const pps = (chase ? 300 : 150) * sp;
          duration = (n * (chase ? 460 : 150)) / pps;
          const half = chase ? 0.09 : 0.25;
          frames = [];
          reverse.forEach((ci, j) => {
            frames.push({ color: baseCss, offset: j / n }, { color: baseCss, offset: (j + 0.5 - half) / n },
              { color: m(fx.colors[ci]), offset: (j + 0.5) / n }, { color: baseCss, offset: (j + 0.5 + half) / n });
          });
          frames.push({ color: baseCss, offset: 1 });
          offset = duration - ((g.x / pps) % duration);
        } else if (fx.kind === 'breathing') {
          duration = (3.2 / sp) * n;
          frames = [];
          fx.colors.forEach((c, i) => frames.push({ color: baseCss, offset: i / n }, { color: m(c), offset: (i + 0.5) / n }));
          frames.push({ color: baseCss, offset: 1 });
          frames = ease(frames, 'ease-in-out');
        } else {
          duration = ((2.4 + 1.8 * rnd()) * 3) / sp;
          offset = rnd() * 5;
          frames = [];
          for (let c = 0; c < 3; c++) {
            const start = c / 3;
            const peak = start + (1 / 3) * (0.2 + 0.5 * rnd());
            frames.push({ color: baseCss, offset: start }, { color: baseCss, offset: peak - 0.05 },
              { color: m(fx.colors[(gi + c) % n]), offset: peak }, { color: baseCss, offset: Math.min(start + 1 / 3, peak + 0.14) });
          }
          frames.push({ color: baseCss, offset: 1 });
        }
        loop(el, frames, duration, { offset });
      });
    });
  }
  function loopStill(el, value) {
    const anim = el.animate([{ color: value }, { color: value }], { duration: 1000, iterations: Infinity });
    FX.anims.push(anim);
  }

  /* Ripple and Reactive answer a press, on the bar behind and on the keys */
  function nextColor(fx) {
    const c = fx.colors[FX.colorIndex % fx.colors.length];
    FX.colorIndex += 1;
    return c;
  }
  function flashFrames(reactive) {
    return [
      { opacity: 0, easing: 'ease-out' },
      { opacity: 1, offset: reactive ? 0.04 : 0.18, easing: 'linear' },
      { opacity: 1, offset: reactive ? 0.12 : 0.3, easing: 'cubic-bezier(.2,0,.2,1)' },
      { opacity: 0 }
    ];
  }
  function touchEffects(btn, event) {
    const fx = FX.fx;
    if (!fx || !['ripple', 'reactive'].includes(fx.kind)) return;
    const still = reduceMotion.matches;
    const ptPx = tb.clientWidth / 1004 || 1;
    const box = tb.getBoundingClientRect();
    const point = { x: (event.clientX - box.left) / ptPx, y: (event.clientY - box.top) / ptPx };
    const item = { x: btn.offsetLeft / ptPx, w: btn.offsetWidth / ptPx };
    const reactive = fx.kind === 'reactive' || still;

    if (fx.target === 'background' && FX.barG) {
      const c = nextColor(fx);
      const life = (fx.kind === 'reactive' ? 1.1 : 0.9) / fx.speed;
      const ripple = fx.kind === 'ripple' && !still;
      const id = `tbfx${++uid}`;
      const rg = S('radialGradient', { id }, FX.barDefs);
      stop(rg, 0, c, 1);
      stop(rg, 0.35, c, 0.35);
      stop(rg, 1, c, 0);
      const center = fx.kind === 'reactive' ? { x: item.x + item.w / 2, y: 15 } : point;
      const gw = ripple ? 70 : Math.max(90, item.w * 1.9);
      const gh = ripple ? 70 : 84;
      const spawned = [rg];
      const glow = S('ellipse', { cx: center.x, cy: center.y, rx: gw / 2, ry: gh / 2, fill: `url(#${id})`, opacity: 0 }, FX.barG);
      spawned.push(glow);
      glow.animate([{ opacity: 0, easing: 'ease-out' }, { opacity: 1, offset: 0.08, easing: 'cubic-bezier(.2,0,.2,1)' }, { opacity: 0 }], { duration: life * 1000 });
      if (ripple) {
        [[9, 0.32, 0.1], [1.5, 1, 0]].forEach(([w, a, f]) => {
          const holder = S('g', { transform: `translate(${point.x} ${point.y})` }, FX.barG);
          const ring = S('circle', {
            cx: 0, cy: 0, r: 300, fill: c, 'fill-opacity': f, stroke: c, 'stroke-opacity': a,
            'stroke-width': (w * ptPx).toFixed(2), 'vector-effect': 'non-scaling-stroke', opacity: 0
          }, holder);
          spawned.push(holder);
          ring.animate([{ transform: 'scale(0.02)' }, { transform: 'scale(1)' }], { duration: life * 1000, easing: 'cubic-bezier(.1,.6,.3,1)' });
          ring.animate([{ opacity: 0 }, { opacity: 1, offset: 0.06 }, { opacity: 0 }], { duration: life * 1000 });
        });
      }
      setTimeout(() => spawned.forEach((n) => n.remove()), life * 1000 + 100);
      return;
    }

    if (fx.target === 'text') {
      const c = nextColor(fx);
      FX.textEls.forEach((t) => {
        const near = t.btn === btn;
        if (reactive && !near) return;
        const mid = t.btn.offsetLeft / ptPx + t.btn.offsetWidth / ptPx / 2;
        const delay = reactive ? 0 : Math.abs(mid - point.x) / (520 * fx.speed);
        const frames = flashFrames(reactive).map(({ opacity, ...f }) => ({ ...f, color: opacity ? t.mix(c) : t.base }));
        t.el.animate(frames, { duration: ((reactive ? 1.1 : 0.6) / fx.speed) * 1000, delay: delay * 1000 });
      });
      return;
    }

    const c = nextColor(fx);
    FX.hosts.forEach((h) => {
      if (!h.flash) return;
      if (reactive && h.btn !== btn) return;
      h.flash.setAttribute('fill', c);
      const delay = reactive ? 0 : Math.abs(h.mid - point.x) / (520 * fx.speed);
      h.flash.animate(flashFrames(reactive), { duration: ((reactive ? 1.1 : 0.6) / fx.speed) * 1000, delay: delay * 1000, fill: 'backwards' });
    });
  }

  /* Effects stop while the bar is off screen, as Toque's stop while the bar is hidden */
  if ('IntersectionObserver' in window) {
    new IntersectionObserver(([entry]) => {
      FX.visible = entry.isIntersecting;
      FX.anims.forEach((a) => (FX.visible ? a.play() : a.pause()));
    }).observe(tb);
  }
  reduceMotion.addEventListener?.('change', () => applyTheme(lastGood));

  /* Palco: every 6.5 seconds the name shouts, and the shout runs through its letters like jelly */
  let shoutTimer = 0;
  let shoutSoon = 0;
  function shout() {
    if (!FX.visible || document.hidden || reduceMotion.matches || tb.dataset.motion !== 'palco') return;
    const pt = tb.clientWidth / 1004;
    letters.forEach((l, i) => {
      l.animate(
        [
          { transform: 'translateY(0) scale(1, 1)' },
          { transform: `translateY(${-3.5 * pt}px) scale(0.94, 1.14)`, offset: 0.32 },
          { transform: `translateY(${0.8 * pt}px) scale(1.06, 0.92)`, offset: 0.66 },
          { transform: 'translateY(0) scale(1, 1)' }
        ],
        { duration: 560, delay: i * 55, easing: 'cubic-bezier(.2,.8,.3,1)' }
      );
    });
  }
  function palcoShout(on) {
    if (on === palcoShout.on) return;
    palcoShout.on = on;
    clearInterval(shoutTimer);
    clearTimeout(shoutSoon);
    if (!on) return;
    shoutSoon = setTimeout(shout, 900);
    shoutTimer = setInterval(shout, 6500);
  }

  /* Formatting: one key per line, short lists on one line */
  function format(v, indent = '') {
    if (Array.isArray(v)) {
      if (v.every((x) => x === null || typeof x !== 'object')) return `[${v.map((x) => JSON.stringify(x)).join(', ')}]`;
      return `[\n${v.map((x) => `${indent}  ${format(x, `${indent}  `)}`).join(',\n')}\n${indent}]`;
    }
    if (v && typeof v === 'object') {
      const keys = Object.keys(v);
      if (!keys.length) return '{}';
      return `{\n${keys.map((k) => `${indent}  ${JSON.stringify(k)}: ${format(v[k], `${indent}  `)}`).join(',\n')}\n${indent}}`;
    }
    return JSON.stringify(v);
  }

  /* Lines that were not in the previous text flash once */
  function renderEditor(text, previousText) {
    const seen = previousText == null ? null : new Set(previousText.split('\n').map((l) => l.trim().replace(/,$/, '')));
    hl.innerHTML = text.split('\n').map((line) => {
      const key = line.trim().replace(/,$/, '');
      const fresh = seen && key && !/^[{}[\]]$/.test(key) && !seen.has(key);
      return `<span class="ln${fresh ? ' is-new' : ''}">${hlJsonLine(line) || ' '}</span>`;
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

  /* Switching themes: the panel relights, like an OLED waking */
  function relight() {
    if (reduceMotion.matches) return;
    tb.animate([{ filter: 'brightness(1.3) saturate(0.75)' }, { filter: 'brightness(1) saturate(1)' }], { duration: 420, easing: 'cubic-bezier(.22,1,.36,1)' });
  }

  function loadTheme(id, animate) {
    const before = input.value;
    currentId = id;
    lastGood = THEMES[id];
    const text = format(lastGood);
    input.value = text;
    renderEditor(text, animate ? before : null);
    fileLabel.textContent = `themes/${id}.json`;
    if (noteTry) noteTry.innerHTML = META[id].try;
    tb.classList.add('is-switching');
    applyTheme(lastGood);
    requestAnimationFrame(() => requestAnimationFrame(() => tb.classList.remove('is-switching')));
    setStatus(true, 'Valid JSON. The preview is up to date.');
    if (animate) { relight(); wave(); }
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

  /* Effect buttons: write an "effect" into the file, with a target that suits it */
  function effectFor(type, t) {
    const palco = t.motion === 'palco';
    const outline = materialKind(t.material) === 'outline';
    let target = 'background';
    if (!palco) {
      if (type === 'chase') target = 'borders';
      else if (type === 'reactive') target = 'buttons';
      else if ((type === 'spectrum' || type === 'wave') && outline) target = 'borders';
    }
    const old = t.effect && typeof t.effect === 'object' && !Array.isArray(t.effect) ? t.effect : null;
    const e = { type };
    /* Aurora starts from the colours, speed and strength of the built-in Aurora theme; the others keep
       the file's own colours and speed, except those that came from that preset */
    const keep = old && (old.type === 'aurora') === (type === 'aurora') ? old : null;
    const aurora = type === 'aurora' && !keep;
    if (keep && Array.isArray(keep.colors) && keep.colors.length) e.colors = keep.colors;
    else if (aurora) e.colors = ['#00E5A0', '#00A8FF', '#7A4DFF', '#00D1C1'];
    e.speed = aurora ? 0.6 : keep && num(keep.speed) != null ? keep.speed : 1;
    e.intensity = aurora ? 0.6 : keep && num(keep.intensity) != null && keep.target === target ? keep.intensity : (target === 'borders' ? 1 : 0.7);
    e.target = target;
    return e;
  }
  if (fxPick && fxPills) {
    [['spectrum', 'Spectrum'], ['wave', 'Wave'], ['chase', 'Chase'], ['aurora', 'Aurora'], ['starlight', 'Starlight'],
      ['breathing', 'Breathing'], ['ripple', 'Ripple'], ['reactive', 'Reactive'], ['none', 'Off']].forEach(([type, label]) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'fx-pill';
      b.dataset.fx = type;
      b.setAttribute('aria-pressed', 'false');
      b.textContent = label;
      fxPills.append(b);
    });
    fxPick.hidden = false;
    fxPills.addEventListener('click', (e) => {
      const b = e.target.closest('[data-fx]');
      if (!b) return;
      let t = lastGood;
      try {
        const parsed = JSON.parse(input.value);
        if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) t = parsed;
      } catch (_) { /* keep the last version that worked */ }
      const type = b.dataset.fx;
      const next = {};
      let placed = false;
      Object.keys(t).forEach((k) => {
        if (k === 'effect') {
          if (type !== 'none') next.effect = effectFor(type, t);
          placed = true;
          return;
        }
        if (k === 'motion' && !placed && type !== 'none') { next.effect = effectFor(type, t); placed = true; }
        next[k] = t[k];
      });
      if (!placed && type !== 'none') next.effect = effectFor(type, t);
      const before = input.value;
      const text = format(next);
      input.value = text;
      renderEditor(text, before);
      lastGood = next;
      applyTheme(next);
      setStatus(true, 'Valid JSON. The preview is up to date.');
      /* On a phone the notes sit below the editor: bring the bar back into view to show the effect */
      const box = tb.getBoundingClientRect();
      if (box.bottom < 0 || box.top > window.innerHeight) {
        tb.scrollIntoView({ block: 'center', inline: 'nearest', behavior: reduceMotion.matches ? 'auto' : 'smooth' });
      }
    });
  }

  /* Pressing the bar */
  function press(btn, event) {
    btn.classList.add('is-down');
    btn._downAt = performance.now();
    touchEffects(btn, event);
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
      press(btn, e);
    });
    ['pointerup', 'pointerleave', 'pointercancel'].forEach((type) => btn.addEventListener(type, () => release(btn)));
  });

  loadTheme(currentId, false);
})();
