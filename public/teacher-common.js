// Общее для страниц учителя: проверка входа и шапка.
async function requireLogin() {
  ensureHeader();
  if (!db) throw appError('not_configured');
  const { data } = await db.auth.getSession();
  if (!data.session) {
    location.href = 'login.html';
    return new Promise(() => {});
  }
  const user = data.session.user;
  document.getElementById('me').textContent = (user.user_metadata && user.user_metadata.name) || user.email;
  sessionCache.user = user.id;
  refreshAiUsage({ cached: true });
  showAdminLink();
  return user;
}

function teacherHeader() {
  const page = location.pathname.split('/').pop();
  const link = (href, key) => `<a href="${href}"${page === href ? ' class="active"' : ''}>${t(key)}</a>`;
  return `<header><div class="wrap"><a class="brand" href="index.html">${t('app_name')}</a>
    <nav class="nav">${link('teacher.html', 'my_exams')}${link('classworks.html', 'nav_classwork')}${link('library.html', 'library')}${link('profile.html', 'profile')}</nav>
    <span class="row"><span class="badge" id="ai-usage" hidden></span><span class="muted" id="me"></span><button class="secondary small" id="logout">${t('logout')}</button></span></div></header>`;
}

// Небольшой кэш на время вкладки (sessionStorage): шапка не ждёт сервер на каждой странице.
const sessionCache = {
  user: '',
  get(key, maxAgeMs) {
    try {
      const v = JSON.parse(sessionStorage.getItem('cache:' + key) || 'null');
      if (v && v.user === this.user && Date.now() - v.at < maxAgeMs) return v.data;
    } catch {}
    return undefined;
  },
  set(key, data) {
    try { sessionStorage.setItem('cache:' + key, JSON.stringify({ user: this.user, at: Date.now(), data })); } catch {}
  },
};

// Ссылка «Админ» в шапке — только администраторам сайта и админам организаций.
async function showAdminLink() {
  let role = sessionCache.get('admin_role', 10 * 60 * 1000);
  if (role === undefined) {
    try { role = await rpc('admin_role'); } catch { return; }
    sessionCache.set('admin_role', role || null);
  }
  if (!role) return;
  const nav = document.querySelector('header .nav');
  if (!nav || nav.querySelector('[href="admin.html"]')) return;
  const a = el('a', { href: 'admin.html' }, t('admin'));
  if (location.pathname.endsWith('/admin.html')) a.className = 'active';
  nav.appendChild(a);
}

function ensureHeader() {
  if (document.getElementById('me')) return;
  document.body.insertAdjacentHTML('afterbegin', teacherHeader());
  document.getElementById('logout').addEventListener('click', async () => {
    if (db) await db.auth.signOut().catch(() => {});
    location.href = 'login.html';
  });
  addLangSwitch();
}

document.addEventListener('DOMContentLoaded', ensureHeader);

// Расходы на ИИ (OpenRouter) в шапке. Если функция grade не настроена — ничего не показываем.
function money(x) { return '$' + Number(x).toFixed(2); }
// Доступ к общему ключу сайта (ai_status) → короткий текст и подсказка.
function aiAccessText(s) {
  if (s.access === 'admin') return [t('ai_shared_allowed'), t('ai_admin_access')];
  if (s.access === 'allowed') return [t('ai_shared_allowed'), t('ai_shared_hint')];
  if (s.access === 'trial') {
    const date = new Date(s.trialEndsAt).toLocaleDateString(LOCALE);
    return [`${t('ai_trial').replace('{date}', date)} · ${t('ai_trial_left').replace('{spent}', money(s.spent)).replace('{limit}', money(s.trialLimit))}`, t('ai_trial_hint')];
  }
  return [t('ai_trial_ended'), t('ai_trial_ended_hint')];
}
// { cached: true } — при открытии страницы: свежий (до 2 минут) ответ берём из кэша вкладки,
// не вызывая функцию grade. После проверки ИИ страницы вызывают без него, чтобы обновить сумму.
async function refreshAiUsage(opts = {}) {
  const box = document.getElementById('ai-usage');
  try {
    let u = opts.cached ? sessionCache.get('ai_usage', 2 * 60 * 1000) : undefined;
    if (u === undefined) {
      u = await callFunction('grade', { action: 'usage' });
      sessionCache.set('ai_usage', u);
    }
    box.classList.remove('away');
    // Учитель на общем ключе сайта: пробный период, разрешение администратора или пробный период закончился.
    if (u.mode === 'shared' && u.access) {
      const [text, hint] = aiAccessText(u);
      box.textContent = `${t('ai_label')}: ${text}`;
      box.title = hint;
      if (u.access === 'ended') box.classList.add('away');
      box.hidden = false;
      return;
    }
    if (u.provider !== 'openrouter' || u.error) { box.hidden = true; return; }
    const parts = [t('ai_spent') + ' ' + money(u.spent ?? 0)];
    if (u.balance != null) parts.push(t('ai_balance') + ' ' + money(u.balance));
    else if (u.freeTier) parts.push(t('ai_free_tier'));
    box.textContent = (u.mode === 'own' ? t('ai_label_own') : t('ai_label')) + ': ' + parts.join(' · ');
    // Расход за сегодня — в подсказке, чтобы шапка помещалась в одну строку.
    box.title = (u.mode === 'own' ? t('ai_own_hint') : t('ai_usage_hint')) + (u.spentToday ? ` (${t('ai_today')} ${money(u.spentToday)})` : '');
    box.hidden = false;
  } catch { box.hidden = true; }
}

// Ошибки загрузки страницы показываем в #err.
function showPageError(err) {
  const box = document.getElementById('err');
  if (box) box.textContent = err.message;
}

// Процент → оценка по 5-балльной шкале (критериальное оценивание: 85 / 65 / 40 %).
function gradeFor(pct) {
  if (pct === null || pct === undefined) return null;
  return pct >= 85 ? 5 : pct >= 65 ? 4 : pct >= 40 ? 3 : 2;
}
function pctClass(pct) {
  return pct === null || pct === undefined ? 'muted' : pct >= 65 ? 'pct-good' : pct >= 40 ? 'pct-mid' : 'pct-bad';
}
function fmtPct(pct) {
  return pct === null || pct === undefined ? '—' : Math.round(Number(pct)) + '%';
}

// Блок «Класс и материалы для ИИ» экзамена. Сохраняется сразу при изменении.
async function renderExamMeta(box, exam) {
  const [classes, materials] = await Promise.all([rpc('list_classes'), rpc('list_materials')]);
  const selected = new Set(exam.materialIds || []);
  const msg = el('span', { class: 'muted' });
  const listId = 'classes-' + exam.id;
  const cls = el('input', { type: 'text', list: listId, maxlength: 50, placeholder: t('class_placeholder'), style: 'max-width:240px' });
  cls.value = exam.className || '';

  async function save() {
    msg.className = 'muted'; msg.textContent = '';
    try {
      const res = await rpc('update_exam_meta', { p_exam_id: exam.id, p_class_name: cls.value, p_material_ids: [...selected] });
      exam.className = res.className; exam.materialIds = res.materialIds;
      msg.className = 'ok'; msg.textContent = t('saved');
      setTimeout(() => { if (msg.textContent === t('saved')) msg.textContent = ''; }, 2000);
    } catch (err) { msg.className = 'error'; msg.textContent = err.message; }
  }
  cls.addEventListener('change', save);

  const checks = materials.length
    ? el('div', { class: 'check-list' }, materials.map((m) => {
        const cb = el('input', { type: 'checkbox' });
        cb.checked = selected.has(m.id);
        cb.addEventListener('change', () => { if (cb.checked) selected.add(m.id); else selected.delete(m.id); save(); });
        return el('label', {}, cb, el('span', {}, m.title, m.topic ? el('span', { class: 'muted' }, ' · ' + m.topic) : null,
          !m.content ? el('span', { class: 'muted' }, ' · ' + t('material_file_only')) : null));
      }))
    : el('p', { class: 'muted' }, t('library_empty_hint'), ' ', el('a', { href: 'library.html' }, t('library')));

  box.replaceChildren(
    el('label', {}, t('class_name')), el('div', { class: 'row' }, cls, msg),
    el('datalist', { id: listId }, classes.map((c) => el('option', { value: c }))),
    el('label', {}, t('exam_materials')), el('p', { class: 'muted', style: 'margin:0 0 6px' }, t('exam_materials_hint')), checks);
}

// Разрешённые на экзамене инструменты (калькулятор, таблица Менделеева и т. д.) — галочки и справочный лист.
// Сохраняется сразу; ученик видит изменения, когда открывает или перезагружает страницу экзамена.
const EXAM_TOOLS = ['calculator', 'gc', 'graph', 'code', 'periodic', 'sheet'];
function renderToolsEditor(box, exam, { heading = true, onSave } = {}) {
  const chosen = new Set(exam.tools || []);
  const msg = el('span', { class: 'muted' });
  const sheet = el('textarea', { rows: 5, maxlength: 20000, placeholder: t('tool_sheet_placeholder') });
  sheet.value = exam.toolsSheet || '';
  const sheetBox = el('div', {}, sheet);
  sheetBox.hidden = !chosen.has('sheet');

  let timer = null;
  async function save() {
    clearTimeout(timer);
    msg.className = 'muted'; msg.textContent = '';
    try {
      const res = await rpc('set_exam_tools', { p_exam_id: exam.id, p_tools: EXAM_TOOLS.filter((x) => chosen.has(x)), p_sheet: sheet.value });
      exam.tools = res.tools; exam.toolsSheet = res.toolsSheet;
      if (onSave) onSave();
      msg.className = 'ok'; msg.textContent = t('saved');
      setTimeout(() => { if (msg.textContent === t('saved')) msg.textContent = ''; }, 2000);
    } catch (err) { msg.className = 'error'; msg.textContent = err.message; }
  }
  sheet.addEventListener('input', () => { clearTimeout(timer); timer = setTimeout(save, 1000); });
  sheet.addEventListener('change', save);

  box.replaceChildren(...[
    heading ? el('h2', {}, t('tools_title')) : null,
    el('p', { class: 'muted', style: 'margin:0' }, t('tools_hint')),
    ...EXAM_TOOLS.map((k) => {
      const cb = el('input', { type: 'checkbox' });
      cb.checked = chosen.has(k);
      cb.addEventListener('change', () => {
        if (cb.checked) chosen.add(k); else chosen.delete(k);
        sheetBox.hidden = !chosen.has('sheet');
        save();
      });
      return el('label', { class: 'check' }, cb, el('span', {}, t('tool_' + k), el('span', { class: 'muted' }, ' — ' + t('tool_' + k + '_hint'))));
    }),
    sheetBox,
    el('div', { style: 'margin-top:8px' }, msg)].filter(Boolean));
}

// ---------- Общие куски страниц-списков (Мои экзамены, Классная работа, Библиотека) ----------

// Форма создания прячется за кнопкой «＋ …». Возвращает show(open).
function createPanel({ button, card, close, onOpen }) {
  const btn = document.getElementById(button), box = document.getElementById(card);
  function show(open) {
    box.hidden = !open;
    btn.hidden = open;
    btn.setAttribute('aria-expanded', String(open));
    if (open && onOpen) onOpen();
  }
  btn.addEventListener('click', () => show(true));
  if (close) document.getElementById(close).addEventListener('click', () => show(false));
  return show;
}

// Список возможностей [[иконка, ключ i18n], …] → <li>.
function capsItems(caps) {
  return caps.map(([icon, key]) => el('li', {}, el('span', { class: 'cap-icon', 'aria-hidden': 'true' }, icon), el('span', {}, t(key))));
}

// Группы-карточки, которые сворачиваются; свёрнутые запоминаются в браузере под storeKey.
// groups: [{ key, title, items }], body(group) → содержимое карточки.
function groupBoxes(groups, body, storeKey) {
  const read = () => { try { return JSON.parse(localStorage.getItem(storeKey) || '[]'); } catch { return []; } };
  return groups.map((g) => {
    const box = el('details', { class: 'card exam-group', 'data-group': g.key });
    box.open = !read().includes(g.key);
    box.addEventListener('toggle', () => {
      const now = read().filter((k) => k !== g.key);
      if (!box.open) now.push(g.key);
      try { localStorage.setItem(storeKey, JSON.stringify(now)); } catch {}
    });
    box.append(el('summary', {}, el('h2', {}, g.title), el('span', { class: 'badge' }, String(g.items.length))), body(g));
    return box;
  });
}

// Группы по значению поля (класс, тема): по алфавиту, пустое значение в конце.
function groupByField(items, field, titleFor, emptyTitle) {
  const map = new Map();
  for (const x of items) {
    const k = (x[field] || '').trim();
    if (!map.has(k)) map.set(k, []);
    map.get(k).push(x);
  }
  return [...map.entries()]
    .sort(([a], [b]) => (a === '') - (b === '') || a.localeCompare(b, LOCALE, { numeric: true }))
    .map(([k, items]) => ({ key: field + ':' + k, title: k ? titleFor(k) : emptyTitle, items }));
}

// Таблица строк с одинаковыми ширинами столбцов во всех группах.
function groupTable(widths, rows) {
  return el('div', { class: 'table-scroll' }, el('table', { class: 'exam-table' },
    el('colgroup', {}, widths.map((w) => el('col', { style: 'width:' + w }))),
    el('tbody', {}, rows)));
}

// Выбор группировки (<select>) с запоминанием.
function groupSelect(id, storeKey, onChange) {
  const sel = document.getElementById(id);
  try { const v = localStorage.getItem(storeKey); if (v && [...sel.options].some((o) => o.value === v)) sel.value = v; } catch {}
  sel.addEventListener('change', () => { try { localStorage.setItem(storeKey, sel.value); } catch {} onChange(); });
  return sel;
}
