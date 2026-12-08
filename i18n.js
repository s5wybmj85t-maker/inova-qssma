/* iNOVA QSSMA · seletor de idioma (Português, English, Español, Italiano).
   Funciona sem mexer nas telas: lê os textos em português que o sistema escreve na página
   e troca pela tradução do dicionário (i18n-dict.js). Português é o idioma original e padrão.
   Para traduzir um texto novo, basta acrescentar uma linha em i18n-dict.js.
   Uso em qualquer página: <script src="js/i18n.js"></script>. O dicionário só é baixado quando a pessoa
   escolhe um idioma diferente do português, para não pesar no carregamento.
   O botão entra sozinho na barra superior do sistema (#top), na tela de login (#authf)
   e em qualquer elemento marcado com data-langsel. */
(function () {
  'use strict';
  const LANGS = [['pt', 'PT', 'Português', 'pt-BR'], ['en', 'EN', 'English', 'en'], ['es', 'ES', 'Español', 'es'], ['it', 'IT', 'Italiano', 'it']];
  const KEY = 'inova.lang';
  const IDX = { en: 1, es: 2, it: 3 };
  const ATTRS = ['placeholder', 'title', 'aria-label', 'alt'];
  // Áreas que nunca são traduzidas: código, campos de texto, a assinatura (o texto vai para o registro) e respostas do assistente.
  const SKIP_TAGS = new Set(['SCRIPT', 'STYLE', 'TEXTAREA', 'CODE', 'PRE', 'NOSCRIPT', 'SVG', 'svg']);
  const SKIP_SEL = '[data-noi18n],[contenteditable=""],[contenteditable=true],#sigwhat,#sigwho,#aans,.langsel,[data-i18n-html]';

  const SELF = (document.currentScript && document.currentScript.src) || '';
  const DICT_URL = SELF ? SELF.replace(/i18n\.js(\?.*)?$/, 'i18n-dict.js') : 'js/i18n-dict.js';
  let dictP = null;
  function loadDict() {
    if (window.INOVA_I18N) return Promise.resolve();
    if (!dictP) dictP = new Promise(res => { const sc = document.createElement('script'); sc.src = DICT_URL; sc.onload = sc.onerror = () => { MAP = null; res(); }; (document.head || document.documentElement).appendChild(sc); });
    return dictP;
  }
  const ready = () => !!window.INOVA_I18N;

  let lang = 'pt';
  try { const s = localStorage.getItem(KEY); if (IDX[s]) lang = s; } catch (e) { }

  /* ---------- dicionário ---------- */
  const norm = s => s.replace(/\s+/g, ' ').trim();
  let MAP = null; // Map por idioma: texto pt normalizado → tradução
  function maps() {
    if (MAP) return MAP;
    MAP = { en: new Map(), es: new Map(), it: new Map() };
    const rows = window.INOVA_I18N || [];
    for (const r of rows) {
      const k = norm(r[0]); if (!k) continue;
      for (const l in IDX) { const v = r[IDX[l]]; if (v) MAP[l].set(k, v); }
    }
    return MAP;
  }

  // Tenta: texto inteiro; sem pontuação final; partes separadas por " · ", " | ", ": " e " / ".
  function tr(text, depth) {
    const m = maps()[lang]; if (!m) return null;
    const k = norm(text); if (!k) return null;
    let v = m.get(k); if (v != null) return v;
    if (/^[\d\s.,:%/()+\-R$€]+$/.test(k)) return null;
    const p = k.match(/^(.*?)([:.…?!]+|\s\(\d+\))$/);
    if (p && p[1]) { v = m.get(p[1]); if (v != null) return v + p[2]; }
    const c = k.match(/^((?:R\$\s?)?\d[\d.,]*\s)(.+)$/); // "3 pendentes", "R$ 0,00 em implantações pagas"
    if (c) { v = tr(c[2], (depth || 0) + 1); if (v != null) return c[1] + v; }
    // "Nenhum registro em usuários": parte conhecida + parte conhecida (também com inicial maiúscula)
    const w = k.split(' ');
    if (w.length > 1 && w.length <= 8 && (depth || 0) < 2) {
      const look = s => { let r = m.get(s); if (r != null) return r; r = m.get(s.charAt(0).toUpperCase() + s.slice(1)); return r != null && s.charAt(0) !== s.charAt(0).toUpperCase() ? r.charAt(0).toLowerCase() + r.slice(1) : r; };
      for (let i = w.length - 1; i > 0; i--) {
        const a = m.get(w.slice(0, i).join(' ')); if (a == null) continue;
        const b = look(w.slice(i).join(' ')); if (b != null) return a + ' ' + b;
      }
    }
    if ((depth || 0) < 2) {
      for (const sep of [' · ', ' | ', ': ', ' / ', ', ']) {
        if (!k.includes(sep)) continue;
        const parts = k.split(sep); let hit = false;
        const out = parts.map(x => { const t = tr(x, (depth || 0) + 1); if (t != null) { hit = true; return t; } return x; });
        if (hit) return out.join(sep);
      }
    }
    return null;
  }

  /* ---------- aplicação na página ---------- */
  const ORIG = new WeakMap(); // nó de texto → { o: original, a: aplicado }
  const AORIG = new WeakMap(); // elemento → { attr: { o, a } }
  const touched = new Set(); // referências fracas não são iteráveis; guardamos para poder voltar ao português
  function skip(el) { return !el || (el.nodeType === 1 && (SKIP_TAGS.has(el.tagName) || (el.closest && el.closest(SKIP_SEL)))); }

  function doText(n) {
    let rec = ORIG.get(n);
    const cur = n.nodeValue;
    if (rec && cur === rec.a) return; // já traduzido por nós
    if (!rec || cur !== rec.a) rec = { o: cur, a: cur };
    if (lang === 'pt') { if (ORIG.has(n)) { ORIG.delete(n); } return; }
    if (!/[A-Za-zÀ-ú]/.test(cur)) return;
    const t = tr(cur);
    if (t == null) return;
    const lead = cur.match(/^\s*/)[0], tail = cur.match(/\s*$/)[0];
    rec.a = lead + t + tail; ORIG.set(n, rec); touched.add(n);
    if (n.parentNode && n.parentNode.tagName === 'OPTION') keepValue(n.parentNode, rec.o);
    n.nodeValue = rec.a;
  }
  // Opções sem value usam o texto como valor: fixamos o valor em português para não mudar o que é gravado.
  function keepValue(opt, o) { if (!opt.hasAttribute('value')) opt.setAttribute('value', norm(o)); }

  function doAttrs(el) {
    let rec = AORIG.get(el);
    for (const a of ATTRS) {
      if (!el.hasAttribute(a)) continue;
      const cur = el.getAttribute(a);
      const r = rec && rec[a];
      if (r && cur === r.a) continue;
      if (lang === 'pt') continue;
      const t = tr(cur); if (t == null) continue;
      if (!rec) { rec = {}; AORIG.set(el, rec); touched.add(el); }
      rec[a] = { o: cur, a: t }; el.setAttribute(a, t);
    }
    if (el.tagName === 'INPUT' && (el.type === 'button' || el.type === 'submit') && el.value && lang !== 'pt') {
      const r = rec && rec.value; if (!(r && el.value === r.a)) { const t = tr(el.value); if (t != null) { if (!rec) { rec = {}; AORIG.set(el, rec); touched.add(el); } rec.value = { o: el.value, a: t }; el.value = t; } }
    }
  }

  function walk(root) {
    if (!root) return;
    if (root.nodeType === 3) { if (!skip(root.parentElement)) doText(root); return; }
    if (root.nodeType !== 1 && root.nodeType !== 11) return;
    if (root.nodeType === 1) { if (skip(root)) return; doAttrs(root); }
    const tw = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
      acceptNode: n => n.nodeType === 1 ? (skip(n) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT) : NodeFilter.FILTER_ACCEPT
    });
    let n; while ((n = tw.nextNode())) { if (n.nodeType === 3) doText(n); else doAttrs(n); }
  }

  // Blocos com marcação interna (ex.: título com <br> e <span>) são traduzidos inteiros pelo HTML original.
  const HORIG = new WeakMap();
  function doHtml() {
    document.querySelectorAll('[data-i18n-html]').forEach(el => {
      if (!HORIG.has(el)) HORIG.set(el, el.innerHTML);
      const o = HORIG.get(el); const t = lang === 'pt' ? null : tr(o);
      el.innerHTML = t == null ? o : t;
    });
  }

  function restore() {
    for (const n of touched) {
      if (n.nodeType === 3) { const r = ORIG.get(n); if (r && n.nodeValue === r.a) n.nodeValue = r.o; ORIG.delete(n); }
      else { const rec = AORIG.get(n); if (rec) { for (const a in rec) { if (a === 'value') { if (n.value === rec[a].a) n.value = rec[a].o; } else if (n.getAttribute(a) === rec[a].a) n.setAttribute(a, rec[a].o); } AORIG.delete(n); } }
    }
    touched.clear();
  }
  // Remove da lista nós que saíram da página, para não acumular memória.
  function prune() { for (const n of touched) if (!n.isConnected) touched.delete(n); }

  /* ---------- botão de idioma ---------- */
  const GLOBE = '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="12" cy="12" r="9.5"/><path d="M2.5 12h19M12 2.5c2.6 2.8 3.9 6 3.9 9.5s-1.3 6.7-3.9 9.5c-2.6-2.8-3.9-6-3.9-9.5s1.3-6.7 3.9-9.5z"/></svg>';
  function control(extra) {
    const w = document.createElement('label');
    w.className = 'langsel' + (extra ? ' ' + extra : '');
    w.setAttribute('data-noi18n', '');
    w.title = 'Idioma · Language · Idioma · Lingua';
    w.innerHTML = GLOBE + '<select aria-label="Idioma / Language">' + LANGS.map(([k, f, n]) => `<option value="${k}"${k === lang ? ' selected' : ''}>${f} · ${n}</option>`).join('') + '</select><span class="langsel-f">' + LANGS.find(x => x[0] === lang)[1] + '</span>';
    w.querySelector('select').addEventListener('change', e => setLang(e.target.value));
    return w;
  }
  function mount() {
    const top = document.getElementById('top');
    if (top && !top.querySelector('.langsel')) { const th = top.querySelector('.themebtn'); const c = control('btn sm'); if (th) th.before(c); else top.appendChild(c); }
    const au = document.getElementById('authf');
    if (au && !au.querySelector('.langsel')) au.prepend(control('auth-lang'));
    document.querySelectorAll('[data-langsel]').forEach(h => { if (!h.querySelector('.langsel')) h.appendChild(control(h.getAttribute('data-langsel') || '')); });
  }
  function syncControls() {
    document.querySelectorAll('.langsel').forEach(w => { const s = w.querySelector('select'); if (s) s.value = lang; const f = w.querySelector('.langsel-f'); if (f) f.textContent = LANGS.find(x => x[0] === lang)[1]; });
  }

  async function setLang(l) {
    if (!(l === 'pt' || IDX[l])) l = 'pt';
    lang = l;
    try { localStorage.setItem(KEY, l); } catch (e) { }
    document.documentElement.lang = LANGS.find(x => x[0] === l)[3];
    syncControls();
    if (l !== 'pt') await loadDict();
    if (lang !== l) return; // trocou de novo enquanto baixava
    restore();
    if (l !== 'pt') walk(document.body);
    doHtml();
    syncControls();
    try { window.dispatchEvent(new CustomEvent('inova:lang', { detail: l })); } catch (e) { }
  }

  /* ---------- estilo do botão ---------- */
  const css = `.langsel{display:inline-flex;align-items:center;gap:6px;position:relative;cursor:pointer;white-space:nowrap}
.langsel select{position:absolute;inset:0;width:100%;height:100%;opacity:0;cursor:pointer;font-size:16px}
.langsel-f{font-weight:600;font-size:13px;letter-spacing:.02em}
.langsel:focus-within{outline:2px solid var(--p,#2bb3a6);outline-offset:2px}
.langsel.auth-lang{display:inline-flex;flex-direction:row;width:auto;grid-template-columns:none;font-weight:600;align-self:flex-end;justify-self:end;margin:-4px 0 4px auto;padding:5px 10px;border:1px solid var(--line,#d8e1e7);border-radius:999px;color:var(--mut,#566673);background:transparent}
.auth-lang:hover{color:var(--ink,#0f2433)}`;
  function addCss() { if (document.getElementById('langsel-css')) return; const s = document.createElement('style'); s.id = 'langsel-css'; s.textContent = css; (document.head || document.documentElement).appendChild(s); }

  /* ---------- observador ---------- */
  let queue = [], qt = 0;
  function flush() {
    qt = 0; const q = queue; queue = [];
    mount();
    if (lang !== 'pt' && ready()) for (const n of q) if (n.isConnected) walk(n);
    if (touched.size > 5000) prune();
  }
  function start() {
    addCss();
    document.documentElement.lang = LANGS.find(x => x[0] === lang)[3];
    mount();
    if (lang !== 'pt') loadDict().then(() => { if (lang !== 'pt') { walk(document.body); doHtml(); } });
    new MutationObserver(recs => {
      for (const r of recs) {
        if (r.type === 'childList') r.addedNodes.forEach(n => queue.push(n));
        else if (r.type === 'characterData') queue.push(r.target);
        else if (r.type === 'attributes') queue.push(r.target);
      }
      if (!qt) qt = (window.queueMicrotask ? (queueMicrotask(flush), 1) : setTimeout(flush, 0));
    }).observe(document.body, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ATTRS });
  }

  window.inovaI18n = { get lang() { return lang; }, setLang, t: s => (lang === 'pt' ? s : (tr(s) ?? s)), langs: LANGS.map(x => x[0]) };
  if (document.body) start(); else document.addEventListener('DOMContentLoaded', start, { once: true });
})();
