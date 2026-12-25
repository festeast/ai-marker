// ИИ-ученик: перед выдачей экзамена ИИ сдаёт его как слабый, средний и сильный ученик
// и показывает непонятные вопросы, возможные ошибки в ключах и сколько нужно времени.
// Вызывает функцию grade { action: "simulate" }. Последний отчёт хранится в этом браузере (localStorage).

const SIM_LEVELS = ['weak', 'medium', 'strong'];

function simStoreKey(examId) { return 'sim:' + examId; }
function simLoad(examId) {
  try { return JSON.parse(localStorage.getItem(simStoreKey(examId)) || 'null'); } catch { return null; }
}
function simSave(examId, report) {
  try { localStorage.setItem(simStoreKey(examId), JSON.stringify(report)); } catch {}
}

const simPct = (a, b) => (b ? Math.round((a / b) * 100) : 0);
const simNum = (x) => String(Math.round(x * 10) / 10);
const simShort = (s, n = 90) => { s = String(s || '').replace(/\s+/g, ' ').trim(); return s.length > n ? s.slice(0, n - 1) + '…' : s; };

// box — куда рисовать; exam — экзамен из get_exam; save — сохраняет вопросы перед проверкой (как «Сохранить»).
function renderSimulator(box, exam, save) {
  const minutes = el('input', { type: 'number', min: 5, max: 600, step: 5, style: 'width:90px' });
  let savedMin = 40;
  try { savedMin = Number(localStorage.getItem('simMinutes')) || 40; } catch {}
  minutes.value = savedMin;
  const model = el('select', {}, el('option', { value: 'free' }, t('ai_model_free')), el('option', { value: 'paid' }, t('ai_model_paid')),
    el('option', { value: 'paid:gpt' }, t('ai_model_paid_gpt')));
  let quality = 'free';
  try { quality = localStorage.getItem('aiQuality') || 'free'; } catch {}
  if (quality === 'paid' || quality === 'paid:gpt') model.value = quality;
  const btn = el('button', { type: 'button' }, t('sim_btn'));
  const msg = el('span', { class: 'muted' });
  const out = el('div', { id: 'sim-report' });

  const show = (report) => {
    out.replaceChildren(...(report ? simReport(report, Number(minutes.value) || 40) : []));
  };
  minutes.addEventListener('change', () => {
    try { localStorage.setItem('simMinutes', String(Number(minutes.value) || 40)); } catch {}
    show(simLoad(exam.id));
  });

  btn.addEventListener('click', async () => {
    msg.className = 'muted'; msg.textContent = '';
    btn.disabled = true;
    try {
      await save();
      if (!exam.questions.some((q) => (q.text || '').trim())) throw new Error(t('err_no_questions'));
      msg.textContent = t('sim_running');
      const report = await callFunction('grade', {
        action: 'simulate', examId: exam.id, lang: LANG,
        quality: model.value !== 'free' ? model.value : (quality.startsWith('free:') ? quality : 'free'),
      });
      simSave(exam.id, report);
      show(report);
      msg.className = 'ok'; msg.textContent = t('sim_done');
      out.scrollIntoView({ behavior: 'smooth', block: 'start' });
    } catch (err) {
      msg.className = 'error'; msg.textContent = err.message;
    } finally { btn.disabled = false; }
  });

  box.replaceChildren(
    el('div', { class: 'row', style: 'margin-top:8px' },
      el('label', { class: 'row', style: 'margin:0' }, t('sim_minutes'), minutes),
      el('label', { class: 'row', style: 'margin:0' }, t('ai_model'), model)),
    el('p', { class: 'muted small' }, t('sim_minutes_hint')),
    el('div', { class: 'row', style: 'margin-top:8px' }, btn, msg),
    out);
  show(simLoad(exam.id));
}

function simReport(r, limit) {
  const parts = [];
  parts.push(el('p', { class: 'warn small' }, '⚠ ', t('sim_disclaimer')));
  if (r.createdAt) parts.push(el('p', { class: 'muted small' }, t('sim_when').replace('{d}', new Date(r.createdAt).toLocaleString(LOCALE))));
  if (r.summary) parts.push(el('p', { class: 'q-text' }, r.summary));

  // Баллы трёх учеников.
  parts.push(el('div', { class: 'stats' }, r.levels.map((lv) => el('div', { class: 'stat' },
    el('div', { class: 'muted' }, t('sim_level_' + lv.level)),
    el('div', { class: 'num' }, lv.missing ? '—' : simPct(lv.total, lv.max) + '%'),
    el('div', { class: 'muted' }, lv.missing ? t('sim_missing') : `${simNum(lv.total)} / ${lv.max}`)))));

  // Время.
  const need = r.minutes || 0;
  const weak = Math.round(need * 1.4);
  let timeClass = 'ok', timeText = t('sim_time_ok');
  if (need > limit) { timeClass = 'error'; timeText = t('sim_time_short'); }
  else if (weak > limit) { timeClass = 'warn'; timeText = t('sim_time_tight'); }
  else if (need && need < limit * 0.4) { timeClass = 'muted'; timeText = t('sim_time_much'); }
  parts.push(el('p', {}, '⏱ ', t('sim_time').replace('{n}', need).replace('{w}', weak).replace('{m}', limit), ' ',
    el('b', { class: timeClass }, timeText)));

  // Что поправить.
  const issues = r.questions.filter((q) => !q.clear || !q.keyOk || q.strongDisagrees);
  parts.push(el('h3', {}, t('sim_issues')));
  if (!issues.length) parts.push(el('p', { class: 'ok' }, t('sim_no_issues')));
  else {
    parts.push(el('ul', {}, issues.map((q) => el('li', { style: 'margin-bottom:8px' },
      el('a', { href: '#q' + q.questionId, onclick: (e) => simGo(e, q.questionId) }, `${t('question')} ${q.n}`), ': ',
      !q.clear ? el('span', { class: 'badge away' }, t('sim_unclear')) : null, ' ',
      !q.keyOk ? el('span', { class: 'badge flag' }, t('sim_key')) : null, ' ',
      q.strongDisagrees ? el('span', { class: 'badge flag' }, t('sim_strong_other')) : null,
      el('div', { class: 'muted small' }, simShort(q.text)),
      q.note ? el('div', {}, q.note) : null))));
  }

  // Все вопросы: уровень, время и баллы трёх учеников; ответы раскрываются.
  parts.push(el('h3', {}, t('sim_by_question')));
  const rows = r.questions.map((q, i) => {
    const answers = r.levels.map((lv) => lv.answers[i] || { score: 0, answer: '' });
    const cell = (a) => {
      const full = a.score >= q.points, zero = !a.score;
      return el('td', { class: full ? 'ok' : zero ? 'error' : 'warn', style: 'white-space:nowrap' }, `${simNum(a.score)}/${q.points}`);
    };
    const detail = el('details', {},
      el('summary', { class: 'small' }, t('sim_answers')),
      r.levels.map((lv, k) => el('div', { class: 'small', style: 'margin:6px 0' },
        el('b', {}, t('sim_level_' + lv.level) + ': '),
        el('span', { class: 'q-text' }, answers[k].answer ? answers[k].answer : t('sim_no_answer')),
        answers[k].note ? el('div', { class: 'muted' }, answers[k].note) : null)));
    return el('tr', {},
      el('td', {}, el('a', { href: '#q' + q.questionId, onclick: (e) => simGo(e, q.questionId) }, String(q.n))),
      el('td', {}, el('div', {}, simShort(q.text, 70)), detail),
      el('td', {}, t('sim_diff_' + q.level)),
      el('td', { style: 'white-space:nowrap' }, `${simNum(q.minutes)} ${t('min_short')}`),
      answers.map(cell));
  });
  parts.push(el('div', { style: 'overflow-x:auto' }, el('table', {},
    el('thead', {}, el('tr', {}, el('th', {}, '№'), el('th', {}, t('question')), el('th', {}, t('sim_difficulty')), el('th', {}, t('sim_time_col')),
      SIM_LEVELS.map((l) => el('th', {}, t('sim_level_' + l))))),
    el('tbody', {}, rows))));
  if (r.skipped) parts.push(el('p', { class: 'muted small' }, t('sim_skipped').replace('{n}', r.skipped)));
  return parts;
}

// Переход к вопросу в редакторе с подсветкой.
function simGo(e, questionId) {
  const target = document.getElementById('q' + questionId);
  if (!target) return;
  e.preventDefault();
  target.scrollIntoView({ behavior: 'smooth', block: 'center' });
  target.classList.add('sim-flash');
  setTimeout(() => target.classList.remove('sim-flash'), 1600);
}
