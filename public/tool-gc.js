// Графический калькулятор с клавиатурой (GC-1) для экзамена: свой дизайн, порядок кнопок и меню
// похож на привычные школьные графические калькуляторы, чтобы ученикам было легко.
// Y1–Y6, WINDOW/ZOOM, TRACE и CALC (значение, ноль, минимум, максимум, пересечение), таблица значений,
// списки L1–L3, статистика и регрессии, решатель уравнений. Состояние хранится у ученика (localStorage).
// Подключается после exam-tools.js и calc-engine.js. Клавиатура компьютера работает, только когда фокус в калькуляторе.
ExamTools.BUILD.gc = function gc() {
  const store = ExamTools.store();
  const COLORS = ['#2a5bd7', '#d64545', '#1e8a4c', '#8a3fd1', '#d9822b', '#222'];
  const TOKRE = /sin⁻¹\(|cos⁻¹\(|tan⁻¹\(|sin\(|cos\(|tan\(|log\(|ln\(|abs\(|√\(|∛\(|10\^\(|e\^\(|Ans|L[123]|mean\(|median\(|round\(|floor\(|ceil\(|min\(|max\(|nCr\(|nPr\(|⁻¹|./gu;
  const tok = (s) => String(s).match(TOKRE) || [];
  const ed = (s = '') => { const b = tok(s); return { buf: b, caret: b.length }; };
  const text = (e) => e.buf.join('');

  // ---------------- состояние ----------------
  const S = {
    screen: 'home', second: false, deg: false, menu: null,
    home: { hist: [], e: ed(), ans: 0, last: '' },
    Y: ['', '', '', '', '', ''].map((s) => ed(s)), ySel: 0, plot: true,
    win: { xmin: -10, xmax: 10, xscl: 1, ymin: -10, ymax: 10, yscl: 1 }, wSel: 0, wEd: null,
    tbl: { start: 0, step: 1, row: 0, col: 0 }, tsSel: 0, tsEd: null,
    L: [[], [], []], st: { c: 0, r: 0, e: ed() },
    trace: { on: false, fn: 0, x: 0, entry: null, msg: '' },
    res: null, resTop: 0,
    sol: { e: ed(), x: ed('0'), sel: 0, msg: '', solved: false },
  };
  try {
    const saved = JSON.parse(store.get('gc') || 'null');
    if (saved) {
      if (Array.isArray(saved.Y)) S.Y = S.Y.map((e, i) => ed(saved.Y[i] || ''));
      if (saved.win) Object.assign(S.win, saved.win);
      if (saved.tbl) Object.assign(S.tbl, saved.tbl);
      if (Array.isArray(saved.L)) S.L = [0, 1, 2].map((i) => (saved.L[i] || []).filter(Number.isFinite));
      S.deg = !!saved.deg; S.plot = saved.plot !== false;
      if (Array.isArray(saved.hist)) S.home.hist = saved.hist.slice(-20);
      if (Number.isFinite(saved.ans)) S.home.ans = saved.ans;
      if (saved.eq) S.sol.e = ed(saved.eq);
    }
  } catch {}
  function save() {
    store.set('gc', JSON.stringify({
      Y: S.Y.map(text), win: S.win, tbl: { start: S.tbl.start, step: S.tbl.step }, L: S.L, deg: S.deg, plot: S.plot,
      hist: S.home.hist.slice(-20), ans: S.home.ans, eq: text(S.sol.e),
    }));
  }

  // ---------------- вычисления ----------------
  function toEngine(s) {
    return s.replace(/sin⁻¹\(/g, 'asin(').replace(/cos⁻¹\(/g, 'acos(').replace(/tan⁻¹\(/g, 'atan(')
      .replace(/⁻¹/g, '^(-1)').replace(/∛\(/g, 'cbrt(')
      .replace(/L([123])/g, (m, i) => { const l = S.L[i - 1]; if (!l.length) throw new Error('empty list'); return l.join(','); });
  }
  const compile = (s) => { const f = CalcEngine.compile(toEngine(s), { deg: S.deg }); return (x) => f(x, S.home.ans); };
  const fmt = (v) => { const r = CalcEngine.format(v); return r === null ? 'ERR' : r.replace('-', '−'); };
  const plain = (v) => fmt(v).replace('−', '-');
  function yFns() {
    return S.Y.map((e) => { const s = text(e).trim(); if (!s) return null; try { const f = compile(s); f(1); return f; } catch { return 'bad'; } });
  }
  const activeFns = (fs) => fs.map((f, i) => (typeof f === 'function' ? i : -1)).filter((i) => i >= 0);
  const val = (f, x) => { const y = f(x); return Number.isFinite(y) ? y : NaN; };
  function bisect(h, a, b) {
    let fa = h(a);
    for (let i = 0; i < 80; i++) { const m = (a + b) / 2, fm = h(m); if (fa * fm <= 0) b = m; else { a = m; fa = fm; } }
    return (a + b) / 2;
  }
  function roots(h, a, b, n = 600) {
    const out = []; let px = a, py = h(a);
    for (let i = 1; i <= n; i++) {
      const x = a + (b - a) * i / n, y = h(x);
      if (Number.isFinite(py) && Number.isFinite(y)) {
        if (py === 0) out.push(px);
        else if (py * y < 0) { const r = bisect(h, px, x); if (Math.abs(h(r)) < 1e-6 * (1 + Math.abs(py) + Math.abs(y))) out.push(r); }
      }
      px = x; py = y;
    }
    return out;
  }
  function extrema(f, a, b, max, n = 600) {
    const out = [], g = max ? (x) => -f(x) : f, xs = [];
    for (let i = 0; i <= n; i++) xs.push(a + (b - a) * i / n);
    for (let i = 1; i < n; i++) {
      const y0 = g(xs[i - 1]), y1 = g(xs[i]), y2 = g(xs[i + 1]);
      if ([y0, y1, y2].every(Number.isFinite) && y1 <= y0 && y1 < y2) {
        let lo = xs[i - 1], hi = xs[i + 1];
        for (let k = 0; k < 100; k++) { const m1 = lo + (hi - lo) / 3, m2 = hi - (hi - lo) / 3; if (g(m1) < g(m2)) hi = m2; else lo = m1; }
        out.push((lo + hi) / 2);
      }
    }
    return out;
  }
  const nearest = (arr, x) => arr.reduce((b, v) => (b === null || Math.abs(v - x) < Math.abs(b - x) ? v : b), null);

  // статистика
  function oneVar(l) {
    const n = l.length, sum = l.reduce((a, b) => a + b, 0), m = sum / n;
    const ss = l.reduce((a, b) => a + (b - m) ** 2, 0), s = l.slice().sort((a, b) => a - b);
    const med = (a) => (a.length % 2 ? a[a.length >> 1] : (a[a.length / 2 - 1] + a[a.length / 2]) / 2);
    const h = n >> 1;
    return [['x̄', m], ['Σx', sum], ['Σx²', l.reduce((a, b) => a + b * b, 0)], ['Sx', Math.sqrt(ss / (n - 1))], ['σx', Math.sqrt(ss / n)], ['n', n],
      ['minX', s[0]], ['Q1', med(s.slice(0, h))], ['Med', med(s)], ['Q3', med(s.slice(n - h))], ['maxX', s[n - 1]]];
  }
  function linfit(x, y) {
    const n = x.length, mx = x.reduce((a, b) => a + b, 0) / n, my = y.reduce((a, b) => a + b, 0) / n;
    let sxy = 0, sxx = 0, syy = 0;
    for (let i = 0; i < n; i++) { sxy += (x[i] - mx) * (y[i] - my); sxx += (x[i] - mx) ** 2; syy += (y[i] - my) ** 2; }
    const a = sxy / sxx; return { a, b: my - a * mx, r: sxy / Math.sqrt(sxx * syy) };
  }
  function solve3(M, v) { // метод Гаусса 3×3
    const A = M.map((r, i) => [...r, v[i]]);
    for (let c = 0; c < 3; c++) {
      let p = c; for (let r = c + 1; r < 3; r++) if (Math.abs(A[r][c]) > Math.abs(A[p][c])) p = r;
      [A[c], A[p]] = [A[p], A[c]];
      for (let r = 0; r < 3; r++) if (r !== c) { const k = A[r][c] / A[c][c]; for (let j = c; j < 4; j++) A[r][j] -= k * A[c][j]; }
    }
    return A.map((r, i) => r[3] / r[i]);
  }
  function regression(kind) {
    const x = S.L[0], y = S.L[1];
    if (x.length < 2 || x.length !== y.length) return { err: 'ERR: DIM MISMATCH', hint: t('gc_dim_hint') };
    const r2of = (f) => { const my = y.reduce((a, b) => a + b, 0) / y.length; let se = 0, st = 0; y.forEach((v, i) => { se += (v - f(x[i])) ** 2; st += (v - my) ** 2; }); return 1 - se / st; };
    let title, rows, eq;
    if (kind === 'lin') {
      const { a, b, r } = linfit(x, y);
      title = 'LinReg'; eq = `${fmt(a)}X+${fmt(b)}`; rows = [['y=ax+b'], ['a', a], ['b', b], ['r²', r * r], ['r', r]];
    } else if (kind === 'quad') {
      if (x.length < 3) return { err: 'ERR: DIM MISMATCH', hint: t('gc_dim_hint') };
      const s = (p) => x.reduce((acc, v) => acc + v ** p, 0), sy = (p) => x.reduce((acc, v, i) => acc + v ** p * y[i], 0);
      const [c, b, a] = solve3([[x.length, s(1), s(2)], [s(1), s(2), s(3)], [s(2), s(3), s(4)]], [sy(0), sy(1), sy(2)]);
      title = 'QuadReg'; eq = `${fmt(a)}X²+${fmt(b)}X+${fmt(c)}`;
      rows = [['y=ax²+bx+c'], ['a', a], ['b', b], ['c', c], ['R²', r2of((v) => a * v * v + b * v + c)]];
    } else if (kind === 'exp') {
      if (y.some((v) => v <= 0)) return { err: 'ERR: DOMAIN', hint: t('gc_dom_exp') };
      const { a, b, r } = linfit(x, y.map(Math.log)); const A = Math.exp(b), B = Math.exp(a);
      title = 'ExpReg'; eq = `${fmt(A)}×${fmt(B)}^X`; rows = [['y=a×b^x'], ['a', A], ['b', B], ['r²', r * r], ['r', r]];
    } else if (kind === 'ln') {
      if (x.some((v) => v <= 0)) return { err: 'ERR: DOMAIN', hint: t('gc_dom_ln') };
      const { a, b, r } = linfit(x.map(Math.log), y);
      title = 'LnReg'; eq = `${fmt(b)}+${fmt(a)}ln(X)`; rows = [['y=a+b×ln(x)'], ['a', b], ['b', a], ['r²', r * r], ['r', r]];
    } else {
      if (x.some((v) => v <= 0) || y.some((v) => v <= 0)) return { err: 'ERR: DOMAIN', hint: t('gc_dom_pwr') };
      const { a, b, r } = linfit(x.map(Math.log), y.map(Math.log)); const A = Math.exp(b);
      title = 'PwrReg'; eq = `${fmt(A)}X^(${fmt(a)})`; rows = [['y=a×x^b'], ['a', A], ['b', a], ['r²', r * r], ['r', r]];
    }
    // «ERR» в коэффициентах (деление на ноль, все X одинаковые) — уравнение не сохраняем
    if (/ERR/.test(eq)) return { err: 'ERR: STAT', hint: t('gc_dim_hint') };
    eq = eq.replace(/\+−/g, '−');
    let slot = S.Y.findIndex((e) => !text(e).trim()); if (slot < 0) slot = 5;
    S.Y[slot] = ed(eq);
    rows.push([`RegEQ → Y${slot + 1}`]);
    return { title, rows };
  }

  // ---------------- клавиши ----------------
  const KEYS = [
    ['yeq', 'Y=', 'STAT PLOT', 'fn'], ['window', 'WINDOW', 'TBLSET', 'fn'], ['zoom', 'ZOOM', '', 'fn'], ['trace', 'TRACE', 'CALC', 'fn'], ['graph', 'GRAPH', 'TABLE', 'fn'],
    ['2nd', '2ND', '', 'second'], ['mode', 'MODE', 'QUIT'], ['del', 'DEL'],
    ['stat', 'STAT'], ['math', 'MATH'], ['clear', 'CLEAR'],
    ['X', 'X', '=', 'op'], ['sq', 'x²', '√'], ['inv', 'x⁻¹', 'abs'], ['pow', '^', 'π'], ['div', '÷', 'e', 'op'],
    ['sin', 'sin', 'sin⁻¹'], ['cos', 'cos', 'cos⁻¹'], ['tan', 'tan', 'tan⁻¹'], ['lp', '('], ['rp', ')'],
    ['log', 'log', '10ˣ'], ['7', '7', '', 'num'], ['8', '8', '', 'num'], ['9', '9', '', 'num'], ['mul', '×', '', 'op'],
    ['ln', 'ln', 'eˣ'], ['4', '4', '', 'num'], ['5', '5', '', 'num'], ['6', '6', '', 'num'], ['sub', '−', '', 'op'],
    ['comma', ','], ['1', '1', 'L1', 'num'], ['2', '2', 'L2', 'num'], ['3', '3', 'L3', 'num'], ['add', '+', '', 'op'],
    ['ans', 'Ans'], ['0', '0', '', 'num'], ['dot', '.', '', 'num'], ['neg', '(−)', '', 'num'], ['enter', 'ENTER', 'SOLVE', 'enter'],
  ];
  const TOK = { X: 'X', sq: '²', inv: '⁻¹', pow: '^', div: '÷', sin: 'sin(', cos: 'cos(', tan: 'tan(', lp: '(', rp: ')', log: 'log(', ln: 'ln(', mul: '×', sub: '−', add: '+', comma: ',', ans: 'Ans', dot: '.', neg: '−' };
  const TOK2 = { X: '=', sq: '√(', inv: 'abs(', pow: 'π', div: 'e', sin: 'sin⁻¹(', cos: 'cos⁻¹(', tan: 'tan⁻¹(', log: '10^(', ln: 'e^(', 1: 'L1', 2: 'L2', 3: 'L3' };
  for (let d = 0; d <= 9; d++) TOK[d] = String(d);
  const tokenFor = (id, sec) => (sec ? TOK2[id] : TOK[id]);

  const screenEl = el('div', { class: 'gc-screen', 'aria-live': 'polite' });
  const keysEl = el('div', { class: 'gc-keys' },
    KEYS.map(([id, label, sec, cls]) => el('div', { class: 'gc-k ' + (cls ? 'gc-' + cls : '') },
      el('span', { class: 'gc-s' }, sec || ''), el('button', { type: 'button', 'data-k': id }, label))),
    el('div', { class: 'gc-pad' }, [['u', 'up', '▲'], ['l', 'left', '◄'], ['rt', 'right', '►'], ['d', 'down', '▼']]
      .map(([c, k, s]) => el('button', { type: 'button', class: 'gc-' + c, 'data-k': k, 'aria-label': k }, s))));
  const body = el('div', { class: 'gc-body', tabindex: '0' },
    el('div', { class: 'gc-brand' }, el('span', {}, el('b', {}, 'AI-Marker'), ' GC-1'), el('span', {}, 'graphing')),
    el('div', { class: 'gc-bezel' }, screenEl), keysEl);
  const root = el('div', { class: 'gc' }, body, el('p', { class: 'muted small', style: 'margin:8px 0 0' }, t('gc_hint')));
  // кнопка не забирает фокус — клавиатура компьютера продолжает работать
  keysEl.addEventListener('mousedown', (e) => { if (e.target.closest('button')) { e.preventDefault(); body.focus({ preventScroll: true }); } });
  keysEl.addEventListener('click', (ev) => { const b = ev.target.closest('button[data-k]'); if (b) press(b.dataset.k); });

  // редактор строки
  function edKey(e, id, sec) {
    const tk = tokenFor(id, sec);
    if (tk !== undefined) { e.buf.splice(e.caret, 0, tk); e.caret++; return true; }
    if (id === 'left') { if (e.caret > 0) e.caret--; return true; }
    if (id === 'right') { if (e.caret < e.buf.length) e.caret++; return true; }
    if (id === 'del') { if (e.caret < e.buf.length) e.buf.splice(e.caret, 1); else if (e.caret > 0) e.buf.splice(--e.caret, 1); return true; }
    if (id === 'clear') { e.buf = []; e.caret = 0; return true; }
    return false;
  }
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const showEd = (e, cur) => { const b = e.buf.map(esc); if (cur) b.splice(e.caret, 0, '<span class="gc-cur"></span>'); return b.join(''); };
  function insertText(s) { const e = activeEditor(); if (e) { const tk = tok(s); e.buf.splice(e.caret, 0, ...tk); e.caret += tk.length; } }
  function activeEditor() {
    switch (S.screen) {
      case 'home': return S.home.e;
      case 'yeq': return S.Y[S.ySel];
      case 'solver': return S.sol.sel === 0 ? S.sol.e : S.sol.x;
      case 'stat': return S.st.e;
      default: return null;
    }
  }

  // меню
  const MENUS = {
    zoom: () => ({ tabs: [['ZOOM', [
      ['ZStandard', () => setWin(-10, 10, 1, -10, 10, 1)],
      ['Zoom In', () => zoomBy(0.5)], ['Zoom Out', () => zoomBy(2)],
      ['ZDecimal', () => setWin(-6.6, 6.6, 1, -4.1, 4.1, 1)],
      ['ZSquare', () => { const w = S.win, cy = (w.ymin + w.ymax) / 2, h = (w.xmax - w.xmin) * 225 / 320 / 2; w.ymin = cy - h; w.ymax = cy + h; }],
      ['ZTrig', () => { const k = S.deg ? 180 / Math.PI : 1; setWin(-2 * Math.PI * k, 2 * Math.PI * k, S.deg ? 90 : Math.PI / 2, -4, 4, 1); }],
      ['ZInteger', () => { const w = S.win, cx = (w.xmin + w.xmax) / 2, cy = (w.ymin + w.ymax) / 2; setWin(cx - 50, cx + 50, 10, cy - 35, cy + 35, 10); }],
      ['ZoomFit', zoomFit], ['ZoomStat', zoomStat],
    ]]], after: () => go('graph') }),
    stat: () => ({ tabs: [
      ['EDIT', [['Edit…', () => go('stat')], ['ClrList L1,L2,L3', () => { S.L = [[], [], []]; S.st.r = 0; go('stat'); }], ['SortA(L1, L2)', sortA]]],
      ['CALC', [['1-Var Stats L1', () => (S.L[0].length ? showRes('1-Var Stats', oneVar(S.L[0])) : showErr('ERR: EMPTY LIST', t('gc_empty_hint')))],
        ['2-Var Stats L1,L2', twoVar],
        ['LinReg(ax+b)', () => reg('lin')], ['QuadReg', () => reg('quad')], ['ExpReg', () => reg('exp')], ['LnReg', () => reg('ln')], ['PwrReg', () => reg('pwr')]]],
    ] }),
    math: () => ({ tabs: [
      ['MATH', [['abs(', 'abs('], ['∛(', '∛('], ['!', '!'], ['mean(', 'mean('], ['median(', 'median('], ['Solver…', () => go('solver')]]],
      ['NUM', [['round(', 'round('], ['floor(', 'floor('], ['ceil(', 'ceil('], ['min(', 'min('], ['max(', 'max(']]],
      ['PROB', [['nCr(', 'nCr('], ['nPr(', 'nPr('], ['!', '!']]],
    ] }),
    calc: () => ({ tabs: [['CALCULATE', [['value', () => calcGo('value')], ['zero', () => calcGo('zero')], ['minimum', () => calcGo('min')], ['maximum', () => calcGo('max')], ['intersect', () => calcGo('isect')]]]] }),
  };
  function openMenu(name) { S.menu = { name, ...MENUS[name](), tab: 0, sel: 0, back: S.screen }; }
  function menuKey(id) {
    const m = S.menu, items = m.tabs[m.tab][1];
    const pick = (i) => {
      const it = items[i]; if (!it) return; S.menu = null; S.screen = m.back;
      if (typeof it[1] === 'string') { if (!activeEditor()) go('home'); insertText(it[1]); } else it[1]();
      if (m.after) m.after();
    };
    if (id === 'up') m.sel = (m.sel + items.length - 1) % items.length;
    else if (id === 'down') m.sel = (m.sel + 1) % items.length;
    else if (id === 'left') { m.tab = (m.tab + m.tabs.length - 1) % m.tabs.length; m.sel = 0; }
    else if (id === 'right') { m.tab = (m.tab + 1) % m.tabs.length; m.sel = 0; }
    else if (id === 'enter') pick(m.sel);
    else if (/^\d$/.test(id)) pick(id === '0' ? 9 : +id - 1);
    else if (id === 'clear' || id === 'mode') S.menu = null;
    else { S.menu = null; press(id, true); return; }
    render();
  }

  function setWin(a, b, c, d, e, f) { Object.assign(S.win, { xmin: a, xmax: b, xscl: c, ymin: d, ymax: e, yscl: f }); }
  function zoomBy(k) {
    const w = S.win, cx = S.trace.on ? S.trace.x : (w.xmin + w.xmax) / 2, cy = (w.ymin + w.ymax) / 2;
    const hx = (w.xmax - w.xmin) * k / 2, hy = (w.ymax - w.ymin) * k / 2;
    Object.assign(w, { xmin: cx - hx, xmax: cx + hx, ymin: cy - hy, ymax: cy + hy });
  }
  function zoomFit() {
    const fs = yFns().filter((f) => typeof f === 'function'); let lo = Infinity, hi = -Infinity;
    for (const f of fs) for (let i = 0; i <= 200; i++) { const y = val(f, S.win.xmin + (S.win.xmax - S.win.xmin) * i / 200); if (Number.isFinite(y)) { lo = Math.min(lo, y); hi = Math.max(hi, y); } }
    if (lo < hi) { const p = (hi - lo) * 0.08; S.win.ymin = lo - p; S.win.ymax = hi + p; }
  }
  function niceStep(r) { if (!(r > 0)) return 1; const p = 10 ** Math.floor(Math.log10(r / 8)); const m = r / 8 / p; return (m < 2 ? 1 : m < 5 ? 2 : 5) * p; }
  function zoomStat() {
    const x = S.L[0], y = S.L[1]; if (!x.length || !y.length) return;
    const ax = Math.min(...x), bx = Math.max(...x), ay = Math.min(...y), by = Math.max(...y);
    const px = (bx - ax) * 0.1 || 1, py = (by - ay) * 0.1 || 1;
    setWin(ax - px, bx + px, niceStep(bx - ax), ay - py, by + py, niceStep(by - ay));
  }
  function sortA() {
    const n = S.L[0].length, idx = S.L[0].map((_, i) => i).sort((a, b) => S.L[0][a] - S.L[0][b]);
    S.L = S.L.map((l, k) => (k === 0 || (k === 1 && l.length === n) ? idx.map((i) => l[i]) : l)); go('stat');
  }
  function twoVar() {
    const x = S.L[0], y = S.L[1];
    if (x.length !== y.length || !x.length) return showErr('ERR: DIM MISMATCH', t('gc_dim_hint'));
    const a = oneVar(x), b = oneVar(y).map(([k, v]) => [k.replace('x', 'y').replace('X', 'Y'), v]);
    showRes('2-Var Stats', [...a.slice(0, 6), ...b.slice(0, 5), ['Σxy', x.reduce((s, v, i) => s + v * y[i], 0)]]);
  }
  function reg(kind) { const r = regression(kind); if (r.err) showErr(r.err, r.hint); else showRes(r.title, r.rows); }
  function showRes(title, rows) { S.res = { title, rows }; S.resTop = 0; S.screen = 'res'; }
  function showErr(title, hint) { S.res = { title, rows: [[hint || ''], [''], [t('gc_clear_exit')]], err: true }; S.resTop = 0; S.screen = 'res'; }

  function calcGo(kind) {
    S.screen = 'graph'; const tr = S.trace; tr.on = true; tr.msg = ''; tr.entry = null;
    const fs = yFns(), act = activeFns(fs);
    if (!act.length) { tr.on = false; tr.msg = t('gc_no_fns'); return; }
    if (!act.includes(tr.fn)) tr.fn = act[0];
    if (kind === 'value') { tr.entry = ed(); return; }
    const f = fs[tr.fn], a = S.win.xmin, b = S.win.xmax;
    let xs, label;
    if (kind === 'zero') { xs = roots((x) => val(f, x), a, b); label = 'Zero'; }
    else if (kind === 'min') { xs = extrema((x) => val(f, x), a, b, false); label = 'Minimum'; }
    else if (kind === 'max') { xs = extrema((x) => val(f, x), a, b, true); label = 'Maximum'; }
    else {
      const j = act.find((i) => i !== tr.fn); if (j === undefined) { tr.msg = t('gc_need2'); return; }
      const g = fs[j]; xs = roots((x) => val(f, x) - val(g, x), a, b); label = `Intersection Y${tr.fn + 1}∩Y${j + 1}`;
    }
    const x = nearest(xs, tr.x);
    if (x === null) { tr.msg = `${label}: ${t('gc_not_in_window')}`; return; }
    tr.x = Math.abs(x) < 1e-10 ? 0 : x; tr.msg = label;
  }

  function solve() {
    const s = text(S.sol.e); if (!s.trim()) return;
    const parts = s.split('=');
    if (parts.length > 2) { S.sol.msg = 'ERR: SYNTAX'; return; }
    const [l, r = '0'] = parts;
    let g; try { const fl = compile(l), fr = compile(r); g = (x) => fl(x) - fr(x); g(1); } catch { S.sol.msg = 'ERR: SYNTAX'; S.sol.solved = false; return; }
    let x0; try { x0 = compile(text(S.sol.x) || '0')(0); } catch { x0 = 0; }
    if (!Number.isFinite(x0)) x0 = 0;
    let x = x0;
    for (let i = 0; i < 60; i++) {
      const h = 1e-6 * (1 + Math.abs(x)), d = (g(x + h) - g(x - h)) / (2 * h), y = g(x);
      if (!Number.isFinite(d) || d === 0) break;
      const nx = x - y / d; if (Math.abs(nx - x) < 1e-13 * (1 + Math.abs(x))) { x = nx; break; } x = nx;
    }
    if (!(Number.isFinite(g(x)) && Math.abs(g(x)) < 1e-9)) {
      x = null; for (let R = 1; R <= 1e6 && x === null; R *= 4) x = nearest(roots(g, x0 - R, x0 + R, 800), x0);
    }
    if (x === null) { S.sol.msg = 'ERR: NO SIGN CHANGE'; S.sol.solved = false; return; }
    if (Math.abs(x) < 1e-12) x = 0;
    const gx = g(x);
    S.sol.x = ed(plain(x)); S.sol.msg = 'left−rt=' + fmt(Math.abs(gx) < 1e-12 ? 0 : gx); S.sol.solved = true;
  }

  // ---------------- обработка нажатий ----------------
  function go(scr) { S.screen = scr; S.menu = null; if (scr !== 'graph') { S.trace.on = false; S.trace.entry = null; } }
  const snap = (x) => { const st = (S.win.xmax - S.win.xmin) / 100; return Math.round(x / st) * st; };
  const WF = [['Xmin', 'xmin'], ['Xmax', 'xmax'], ['Xscl', 'xscl'], ['Ymin', 'ymin'], ['Ymax', 'ymax'], ['Yscl', 'yscl']];
  function commitWin() {
    if (!S.wEd) return;
    try {
      const v = compile(text(S.wEd))(0), k = WF[S.wSel][1], w = { ...S.win, [k]: v };
      if (Number.isFinite(v) && w.xmin < w.xmax && w.ymin < w.ymax && w.xscl >= 0 && w.yscl >= 0) S.win[k] = v;
    } catch {}
    S.wEd = null;
  }
  const TF = [['TblStart', 'start'], ['ΔTbl', 'step']];
  function commitTs() { if (!S.tsEd) return; try { const v = compile(text(S.tsEd))(0); if (Number.isFinite(v) && (S.tsSel === 0 || v !== 0)) S.tbl[TF[S.tsSel][1]] = v; } catch {} S.tsEd = null; }

  function press(id, fromMenu) {
    if (!fromMenu) flashKey(id);
    const sec = S.second; S.second = false;
    if (id === '2nd') { S.second = !sec; return render(); }
    if (S.menu) return menuKey(id);
    const nav = sec ? {
      mode: () => go('home'), window: () => go('tblset'), graph: () => go('table'), yeq: () => { S.plot = !S.plot; go('yeq'); },
      trace: () => { if (S.screen !== 'graph') go('graph'); openMenu('calc'); },
      enter: S.screen === 'solver' ? () => solve() : null,
    }[id] : {
      yeq: () => go('yeq'), window: () => go('window'), graph: () => go('graph'), mode: () => go('mode'),
      trace: () => {
        go('graph'); const tr = S.trace; tr.on = true; tr.msg = '';
        const act = activeFns(yFns()); if (!act.includes(tr.fn)) tr.fn = act[0] ?? 0;
        if (!(tr.x >= S.win.xmin && tr.x <= S.win.xmax)) tr.x = snap((S.win.xmin + S.win.xmax) / 2);
      },
      zoom: () => openMenu('zoom'), stat: () => openMenu('stat'), math: () => openMenu('math'),
    }[id];
    if (nav) { commitWin(); commitTs(); nav(); }
    else (SCREENS[S.screen].key || (() => {}))(id, sec);
    save();
    render();
  }

  const line = (html, cls = '') => `<div class="gc-line ${cls}">${html}</div>`;
  const title = (s, err) => line(`<span class="${err ? 'gc-err' : 'gc-hl'}"> ${esc(s)} </span>`);
  const SCREENS = {
    home: {
      key(id, sec) {
        const h = S.home;
        if (id === 'enter') {
          let s = text(h.e); if (!s.trim()) s = h.last; if (!s) return;
          if (/^[×÷+^²⁻]/.test(s) && h.hist.length) s = 'Ans' + s;
          let out, err = false;
          try {
            const v = compile(s)(0); out = fmt(v);
            if (out === 'ERR') { out = 'ERR: DOMAIN'; err = true; } else h.ans = v;
          } catch (e) { out = e.message === 'empty list' ? 'ERR: EMPTY LIST' : 'ERR: SYNTAX'; err = true; }
          h.hist.push({ s, out, err }); if (h.hist.length > 20) h.hist.shift();
          h.last = s; h.e = ed(); return;
        }
        if (id === 'clear' && !h.e.buf.length) { h.hist = []; return; }
        if (id === 'up' && !h.e.buf.length && h.last) { h.e = ed(h.last); return; }
        edKey(h.e, id, sec);
      },
      draw() {
        const lines = [];
        for (const it of S.home.hist) { lines.push(line(esc(it.s))); lines.push(line(esc(it.out), 'gc-r' + (it.err ? ' gc-err' : ''))); }
        lines.push(line(showEd(S.home.e, true), 'gc-wrap'));
        return lines.slice(-12).join('');
      },
    },
    yeq: {
      key(id, sec) {
        if (id === 'up' || id === 'down' || id === 'enter') {
          S.ySel = (S.ySel + (id === 'up' ? 5 : 1)) % 6; S.Y[S.ySel].caret = S.Y[S.ySel].buf.length; return;
        }
        edKey(S.Y[S.ySel], id, sec);
      },
      draw() {
        const fs = yFns();
        return line(`<span class="${S.plot ? 'gc-hl' : 'gc-dim'}"> Plot1 </span> <span class="gc-dim">L1,L2 · ${esc(t('gc_plot_hint'))}</span>`)
          + S.Y.map((e, i) => line(`<span class="gc-sw" style="background:${COLORS[i]}"></span><span style="color:${COLORS[i]}">Y${i + 1}</span>=${showEd(e, i === S.ySel)}${fs[i] === 'bad' && i !== S.ySel ? ' <span class="gc-err">⚠</span>' : ''}`, 'gc-wrap')).join('');
      },
    },
    window: {
      key(id, sec) {
        if (id === 'up' || id === 'down' || id === 'enter') { commitWin(); S.wSel = (S.wSel + (id === 'up' ? 5 : 1)) % 6; return; }
        if (!S.wEd) S.wEd = ['left', 'right', 'del'].includes(id) ? ed(plain(S.win[WF[S.wSel][1]])) : ed();
        edKey(S.wEd, id, sec);
      },
      draw() {
        return title('WINDOW') + WF.map(([n, k], i) => line(`${n}=${i === S.wSel && S.wEd ? showEd(S.wEd, true) : esc(fmt(S.win[k])) + (i === S.wSel ? '<span class="gc-cur"></span>' : '')}`)).join('');
      },
    },
    tblset: {
      key(id, sec) {
        if (id === 'up' || id === 'down' || id === 'enter') { commitTs(); S.tsSel = 1 - S.tsSel; return; }
        if (!S.tsEd) S.tsEd = ed();
        edKey(S.tsEd, id, sec);
      },
      draw() {
        return title('TABLE SETUP') + TF.map(([n, k], i) => line(`${n}=${i === S.tsSel && S.tsEd ? showEd(S.tsEd, true) : esc(fmt(S.tbl[k])) + (i === S.tsSel ? '<span class="gc-cur"></span>' : '')}`)).join('')
          + line(esc(t('gc_tblset_hint')), 'gc-dim');
      },
    },
    table: {
      key(id) {
        const tb = S.tbl, act = activeFns(yFns());
        if (id === 'down') { if (tb.row < 9) tb.row++; else tb.start += tb.step; }
        if (id === 'up') { if (tb.row > 0) tb.row--; else tb.start -= tb.step; }
        if (id === 'right') tb.col = Math.min(tb.col + 1, Math.max(0, act.length - 2));
        if (id === 'left') tb.col = Math.max(0, tb.col - 1);
        if (id === 'clear') go('home');
      },
      draw() {
        const tb = S.tbl, fs = yFns(), act = activeFns(fs), cols = act.slice(tb.col, tb.col + 2);
        if (!cols.length) return line(esc(t('gc_no_fns')));
        let h = `<table class="gc-tb"><tr><th>X</th>${cols.map((i) => `<th style="color:${COLORS[i]}">Y${i + 1}</th>`).join('')}</tr>`, sel = '';
        for (let r = 0; r < 10; r++) {
          const x = tb.start + r * tb.step, cells = cols.map((i) => fmt(val(fs[i], x)).replace('ERR', 'ERROR'));
          h += `<tr><td class="${r === tb.row ? 'gc-sel' : ''}">${esc(fmt(x))}</td>${cells.map((c) => `<td>${esc(c)}</td>`).join('')}</tr>`;
          if (r === tb.row) sel = `X=${fmt(x)}  Y${cols[0] + 1}=${cells[0]}`;
        }
        return h + `</table><div class="gc-bar">${esc(sel)}   ${act.length > 2 ? '◄► Y' : ''}</div>`;
      },
    },
    stat: {
      key(id, sec) {
        const st = S.st, l = S.L[st.c];
        if (id === 'up') { st.r = Math.max(0, st.r - 1); st.e = ed(); return; }
        if (id === 'down') { st.r = Math.min(l.length, st.r + 1); st.e = ed(); return; }
        if ((id === 'left' || id === 'right') && !st.e.buf.length) { st.c = (st.c + (id === 'left' ? 2 : 1)) % 3; st.r = Math.min(st.r, S.L[st.c].length); return; }
        if (id === 'enter') {
          if (!st.e.buf.length) { st.r = Math.min(l.length, st.r + 1); return; }
          try { const v = compile(text(st.e))(0); if (Number.isFinite(v) && l.length < 999) { l[st.r] = v; st.r++; } } catch {}
          st.e = ed(); return;
        }
        if (id === 'del' && !st.e.buf.length) { if (st.r < l.length) l.splice(st.r, 1); return; }
        edKey(st.e, id, sec);
      },
      draw() {
        const st = S.st, top = Math.max(0, st.r - 9);
        let h = '<table class="gc-tb"><tr><th>L1</th><th>L2</th><th>L3</th></tr>';
        for (let r = top; r < top + 10; r++) h += '<tr>' + [0, 1, 2].map((c) => `<td class="${c === st.c && r === st.r ? 'gc-sel' : ''}">${S.L[c][r] !== undefined ? esc(fmt(S.L[c][r])) : ''}</td>`).join('') + '</tr>';
        const cur = S.L[st.c][st.r];
        return h + `</table><div class="gc-bar">L${st.c + 1}(${st.r + 1})=${st.e.buf.length ? showEd(st.e, true) : (cur !== undefined ? esc(fmt(cur)) : '') + '<span class="gc-cur"></span>'}</div>`;
      },
    },
    res: {
      key(id) {
        if (id === 'down') S.resTop = Math.min(S.resTop + 1, Math.max(0, S.res.rows.length - 11));
        if (id === 'up') S.resTop = Math.max(0, S.resTop - 1);
        if (id === 'clear' || id === 'enter') go('home');
      },
      draw() {
        const r = S.res;
        return title(r.title, r.err) + r.rows.slice(S.resTop, S.resTop + 11).map(([k, v]) => line(v === undefined ? esc(k) : `${esc(k)}=${esc(fmt(v))}`)).join('');
      },
    },
    solver: {
      key(id, sec) {
        const s = S.sol;
        if (id === 'up' || id === 'down') { s.sel = 1 - s.sel; return; }
        if (id === 'enter') { if (s.sel === 0) s.sel = 1; else solve(); return; }
        if (s.sel === 1 && s.solved && tokenFor(id, sec) !== undefined) s.x = ed();
        s.solved = false; s.msg = ''; edKey(s.sel === 0 ? s.e : s.x, id, sec);
      },
      draw() {
        const s = S.sol, bad = /^ERR/.test(s.msg);
        return title('EQUATION SOLVER') + line(esc(t('gc_solver_eq')), 'gc-dim')
          + line(showEd(s.e, s.sel === 0), 'gc-wrap') + line(' ')
          + line(`${s.solved ? '■' : ' '}X=${showEd(s.x, s.sel === 1)}`)
          + line(' bound={−1E99,1E99}', 'gc-dim')
          + line(`${s.solved ? '■' : ' '}${esc(s.msg)}`, bad ? 'gc-err' : '')
          + `<div class="gc-bar">${esc(t('gc_solver_bar'))}</div>`;
      },
    },
    mode: {
      key(id) {
        if (id === 'left') S.deg = false;
        if (id === 'right') S.deg = true;
        if (id === 'enter') S.deg = !S.deg;
        if (id === 'clear') go('home');
      },
      draw() {
        return title('MODE')
          + line(`${esc(t('gc_mode_angle'))} <span class="${!S.deg ? 'gc-hl' : ''}">RADIAN</span> <span class="${S.deg ? 'gc-hl' : ''}">DEGREE</span>`)
          + line(`${esc(t('gc_mode_graph'))} <span class="gc-hl">FUNCTION</span>`)
          + line(esc(t('gc_mode_hint')), 'gc-dim');
      },
    },
    graph: {
      key(id, sec) {
        const tr = S.trace;
        if (tr.entry) {
          if (id === 'enter') { try { const v = compile(text(tr.entry))(0); if (Number.isFinite(v)) { tr.x = v; tr.on = true; } } catch {} tr.entry = null; tr.msg = ''; }
          else if (id === 'clear') tr.entry = null;
          else edKey(tr.entry, id, sec);
        } else if (id === 'clear') { if (tr.on) { tr.on = false; tr.msg = ''; } else go('home'); return; }
        else {
          const act = activeFns(yFns()), step = (S.win.xmax - S.win.xmin) / 100;
          if (!tr.on && ['left', 'right', 'up', 'down'].includes(id)) {
            tr.on = true; tr.x = snap((S.win.xmin + S.win.xmax) / 2); if (!act.includes(tr.fn)) tr.fn = act[0] ?? 0; return;
          }
          if (id === 'left') { tr.x = snap(tr.x - step); tr.msg = ''; }
          if (id === 'right') { tr.x = snap(tr.x + step); tr.msg = ''; }
          if ((id === 'up' || id === 'down') && act.length) { const k = act.indexOf(tr.fn); tr.fn = act[(k + (id === 'up' ? act.length - 1 : 1)) % act.length]; tr.msg = ''; }
          if (tr.on && /^\d$|^neg$|^sub$|^dot$/.test(id)) { tr.entry = ed(); edKey(tr.entry, id, sec); }
        }
        // курсор у края — окно сдвигается за ним
        const w = S.win;
        if (tr.on && (tr.x < w.xmin || tr.x > w.xmax)) { const d = tr.x < w.xmin ? tr.x - w.xmin : tr.x - w.xmax; w.xmin += d; w.xmax += d; }
      },
      draw() {
        const tr = S.trace, fs = yFns(); let top = '', bot = '';
        if (tr.entry) bot = `<div class="gc-gbot"><span>X=${showEd(tr.entry, true)}</span><span class="gc-dim">ENTER</span></div>`;
        else if (tr.on && typeof fs[tr.fn] === 'function') {
          top = `<div class="gc-gtext"><span style="color:${COLORS[tr.fn]}">Y${tr.fn + 1}=</span>${esc(text(S.Y[tr.fn]))}</div>`;
          bot = (tr.msg ? `<div class="gc-gbot" style="bottom:17px"><b>${esc(tr.msg)}</b></div>` : '')
            + `<div class="gc-gbot"><span>X=${esc(fmt(tr.x))}</span><span>Y=${esc(fmt(val(fs[tr.fn], tr.x)))}</span></div>`;
        } else if (tr.msg) bot = `<div class="gc-gbot"><span>${esc(tr.msg)}</span></div>`;
        return `<canvas class="gc-canvas"></canvas>${top}${bot}`;
      },
      after: drawGraph,
    },
  };

  function drawGraph() {
    const c = screenEl.querySelector('.gc-canvas'); if (!c) return;
    const W = 320, H = 225, dpr = window.devicePixelRatio || 1;
    c.width = W * dpr; c.height = H * dpr; c.style.width = W + 'px'; c.style.height = H + 'px';
    const g = c.getContext('2d'); g.scale(dpr, dpr);
    const w = S.win, px = (x) => (x - w.xmin) / (w.xmax - w.xmin) * W, py = (y) => H - (y - w.ymin) / (w.ymax - w.ymin) * H;
    g.fillStyle = '#fbfcfd'; g.fillRect(0, 0, W, H);
    const xt = w.xscl > 0 && (w.xmax - w.xmin) / w.xscl < 80, yt = w.yscl > 0 && (w.ymax - w.ymin) / w.yscl < 80;
    g.strokeStyle = '#e8edf2'; g.lineWidth = 1;
    if (xt) for (let x = Math.ceil(w.xmin / w.xscl) * w.xscl; x <= w.xmax; x += w.xscl) { g.beginPath(); g.moveTo(px(x) + 0.5, 0); g.lineTo(px(x) + 0.5, H); g.stroke(); }
    if (yt) for (let y = Math.ceil(w.ymin / w.yscl) * w.yscl; y <= w.ymax; y += w.yscl) { g.beginPath(); g.moveTo(0, py(y) + 0.5); g.lineTo(W, py(y) + 0.5); g.stroke(); }
    g.strokeStyle = '#444'; g.beginPath();
    if (w.ymin <= 0 && w.ymax >= 0) { g.moveTo(0, py(0) + 0.5); g.lineTo(W, py(0) + 0.5); }
    if (w.xmin <= 0 && w.xmax >= 0) { g.moveTo(px(0) + 0.5, 0); g.lineTo(px(0) + 0.5, H); }
    g.stroke();
    g.fillStyle = '#444';
    if (xt && w.ymin <= 0 && w.ymax >= 0) for (let x = Math.ceil(w.xmin / w.xscl) * w.xscl; x <= w.xmax; x += w.xscl) g.fillRect(px(x), py(0) - 2, 1, 5);
    if (yt && w.xmin <= 0 && w.xmax >= 0) for (let y = Math.ceil(w.ymin / w.yscl) * w.yscl; y <= w.ymax; y += w.yscl) g.fillRect(px(0) - 2, py(y), 5, 1);
    if (S.plot) {
      const x = S.L[0], y = S.L[1]; g.strokeStyle = '#111'; g.lineWidth = 1.3;
      for (let i = 0; i < Math.min(x.length, y.length); i++) g.strokeRect(px(x[i]) - 2.5, py(y[i]) - 2.5, 5, 5);
    }
    const fs = yFns();
    fs.forEach((f, i) => {
      if (typeof f !== 'function') return;
      g.strokeStyle = COLORS[i]; g.lineWidth = 2; g.beginPath(); let pen = false, prev = null;
      for (let k = 0; k <= W * 2; k++) {
        const x = w.xmin + (w.xmax - w.xmin) * k / (W * 2), y = val(f, x);
        if (!Number.isFinite(y) || (prev !== null && Math.abs(py(y) - py(prev)) > H * 1.5)) { pen = false; prev = Number.isFinite(y) ? y : null; continue; }
        const Y = Math.max(-1e4, Math.min(1e4, py(y)));
        if (pen) g.lineTo(px(x), Y); else g.moveTo(px(x), Y);
        pen = true; prev = y;
      }
      g.stroke();
    });
    const tr = S.trace;
    if (tr.on && typeof fs[tr.fn] === 'function') {
      const y = val(fs[tr.fn], tr.x);
      if (Number.isFinite(y)) {
        const X = px(tr.x), Y = py(y);
        g.strokeStyle = '#111'; g.lineWidth = 1; g.setLineDash([3, 3]); g.beginPath(); g.moveTo(X, 0); g.lineTo(X, H); g.moveTo(0, Y); g.lineTo(W, Y); g.stroke(); g.setLineDash([]);
        g.fillStyle = '#fff'; g.strokeStyle = COLORS[tr.fn]; g.lineWidth = 2.5; g.beginPath(); g.arc(X, Y, 5, 0, 7); g.fill(); g.stroke();
      }
    }
  }

  // ---------------- экран ----------------
  const NAMES = { home: 'HOME', yeq: 'Y=', window: 'WINDOW', tblset: 'TBLSET', table: 'TABLE', stat: 'STAT EDIT', res: 'STAT', solver: 'SOLVER', mode: 'MODE' };
  function render() {
    const scr = SCREENS[S.screen];
    let html;
    if (S.menu) {
      const m = S.menu, items = m.tabs[m.tab][1];
      html = line(m.tabs.map(([n], i) => `<span class="${i === m.tab ? 'gc-hl' : ''}"> ${n} </span>`).join(' '))
        + items.map(([n], i) => line(`<span class="${i === m.sel ? 'gc-hl' : ''}">${i === 9 ? 0 : i + 1}:</span>${esc(n)}`)).join('');
    } else html = scr.draw();
    const name = S.menu ? S.menu.name.toUpperCase() : S.screen === 'graph' ? (S.trace.on ? 'TRACE' : 'GRAPH') : NAMES[S.screen];
    screenEl.innerHTML = `<div class="gc-status"><span>${S.deg ? 'DEG' : 'RAD'}</span><span>FUNC</span><span class="gc-sp"></span>${S.second ? '<span class="gc-m2">2ND</span>' : ''}<span>${name}</span></div>`
      + `<div class="gc-sbody${S.screen === 'graph' && !S.menu ? ' gc-full' : ''}">${html}</div>`;
    if (!S.menu && scr.after) scr.after();
  }
  function flashKey(id) {
    const b = keysEl.querySelector(`[data-k="${id}"]`);
    if (b) { b.classList.add('gc-pressed'); setTimeout(() => b.classList.remove('gc-pressed'), 110); }
  }

  // клавиатура компьютера — только когда фокус в калькуляторе (не мешает писать ответы)
  const KB = { Enter: 'enter', Backspace: 'del', Delete: 'clear', ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', '+': 'add', '-': 'sub', '*': 'mul', '/': 'div', '^': 'pow', '(': 'lp', ')': 'rp', '.': 'dot', ',': 'comma', x: 'X', X: 'X' };
  body.addEventListener('keydown', (e) => {
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    if (e.key === '=') { e.preventDefault(); S.second = true; press('X'); return; }
    const id = /^\d$/.test(e.key) ? e.key : KB[e.key];
    if (id) { e.preventDefault(); press(id); }
  });

  // на узком экране калькулятор уменьшается целиком
  function fit() {
    const avail = root.clientWidth;
    if (avail) body.style.zoom = String(Math.min(1, avail / 372));
  }
  window.addEventListener('resize', () => { if (root.isConnected) fit(); });

  render();
  return { node: root, onShow: () => { fit(); render(); body.focus({ preventScroll: true }); } };
};
