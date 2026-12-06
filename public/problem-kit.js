// Общее для режима «Решение проблемы» (problem.html, problem-edit.html).
// ProblemKit.gameCode(game, fixes)              → Python всей игры: логика со «сломанными» методами,
//                                                  поверх — исправления { key: код метода } и экран игры
// ProblemKit.check(task, problem, code, onStatus) → результаты тестов [{ output, error, timeout }]
// ProblemKit.resultsView(problem, task, res, chk) → список тестов: что проверяли, что ждали, что получилось, почему
// ProblemKit.explain(r, expected)                 → объяснение ошибки простыми словами
// Нужны game-runtime.js (GameKit), problem-games.js, i18n.js.
const ProblemKit = (() => {
  const tr = (x) => (x && (x[LANG] || (LANG === 'tr' && x.en) || x.ru)) || '';
  const indent = (code) => code.split('\n').map((l) => (l.trim() ? '    ' + l : l)).join('\n');

  // Исправление метода оборачиваем в функцию: у каждой проблемы свои переменные (best, e…) и свой import.
  function fixCode(key, code) {
    const p = PROBLEM_GAMES.problems[key];
    return `\ndef _pm_fix_${key}():\n${indent(code.trim())}\n    return ${p.method}\n${p.cls}.${p.method} = _pm_fix_${key}()\n`;
  }

  function gameCode(game, fixes = {}) {
    let fixed = '';
    for (const key of game.problems) if (fixes[key]) fixed += fixCode(key, fixes[key]);
    return 'from engine import *\n\n' + game.logic + fixed + '\n' + game.view;
  }

  function driver(task, p, testCode) {
    const game = PROBLEM_GAMES.games.find((g) => g.id === p.game);
    return game.logic + `\n${p.cls}.${p.method} = ${p.method}\n` + (task.deps || '') + testCode + '\n';
  }

  async function check(task, p, code, onStatus) {
    const tests = (task.tests || []).map((x) => ({ code: driver(task, p, x.code), input: '' }));
    const res = await GameKit.runTests(code, tests, onStatus);
    return res.results;
  }

  const norm = (s) => String(s || '').replace(/\r\n?/g, '\n').split('\n').map((l) => l.replace(/\s+$/, '')).join('\n').replace(/\n+$/, '');
  const lastLine = (err) => String(err || '').trim().split('\n').filter(Boolean).pop() || '';
  const isNum = (s) => /^-?\d+(\.\d+)?$/.test(s);

  function explain(r, expected) {
    if (r.timeout) return t('pmx_timeout');
    if (r.error) {
      const e = lastLine(r.error);
      let m;
      if (/NoneType/.test(e)) return t('pmx_none_error');
      if ((m = e.match(/AttributeError: '(\w+)' object has no attribute '(\w+)'/))) return t('pmx_attr').replace('{o}', m[1]).replace('{a}', m[2]);
      if (/unsupported operand|can only concatenate|not supported between/.test(e)) return t('pmx_types');
      if (/ZeroDivisionError/.test(e)) return t('pmx_zero');
      if (/IndexError/.test(e)) return t('pmx_index');
      if (/ValueError: list.remove/.test(e)) return t('pmx_remove');
      if (/NameError/.test(e)) return t('pmx_name');
      if (/RecursionError/.test(e)) return t('pmx_recursion');
      return t('pmx_error');
    }
    const got = norm(r.output).split(/\s+/);
    const want = norm(expected).split(/\s+/);
    if (got.join(' ') === 'None' && want.join(' ') !== 'None') return t('pmx_no_return');
    for (let i = 0; i < Math.max(got.length, want.length); i++) {
      const a = got[i], b = want[i];
      if (a === b) continue;
      const pos = want.length > 1 ? t('pmx_value_n').replace('{n}', i + 1) + ' ' : '';
      if (a === undefined || b === undefined) return t('pmx_diff');
      if ((a === 'True' && b === 'False') || (a === 'False' && b === 'True')) return pos + t('pmx_bool');
      if (a === 'None') return pos + t('pmx_none_value');
      if (isNum(a) && isNum(b)) {
        const x = Number(a), y = Number(b);
        if (x === y) return pos + t('pmx_float');
        if (x < 0 && y >= 0) return pos + t('pmx_negative');
        return pos + t(x > y ? 'pmx_more' : 'pmx_less').replace('{a}', a).replace('{b}', b);
      }
      return pos + t('pmx_other').replace('{a}', a).replace('{b}', b);
    }
    return t('pmx_diff');
  }

  function resultsView(p, task, res, chk, opts = {}) {
    const box = el('div', {});
    box.append(el('p', { class: chk.solved ? 'pm-sum ok' : 'pm-sum' }, (chk.solved ? '✅ ' : '❌ ') +
      t('pm_passed').replace('{p}', chk.passed).replace('{n}', chk.total)));
    (task.tests || []).forEach((x, i) => {
      const r = res[i] || {};
      const ok = chk.tests && chk.tests[i] ? chk.tests[i].ok : false;
      const name = tr((p.tests || [])[i]) || t('cw_example').replace('{i}', i + 1);
      const row = el('details', { class: 'pm-test ' + (ok ? 'ok' : 'bad'), open: !ok && res.findIndex((y, j) => !(chk.tests[j] || {}).ok) === i },
        el('summary', {}, el('span', { class: 'pm-mark' }, ok ? '✓' : '✗'), ' ', name),
        el('div', { class: 'pm-test-body' },
          opts.hideCode ? null : el('div', {}, el('span', { class: 'muted small' }, t('pm_test_code')), el('pre', { class: 'code-view' }, x.code)),
          el('div', { class: 'pm-two' },
            el('div', {}, el('span', { class: 'muted small' }, t('pm_expected')), el('pre', { class: 'code-view' }, x.output || ' ')),
            el('div', {}, el('span', { class: 'muted small' }, t('pm_got')),
              el('pre', { class: 'code-view' + (ok ? '' : ' bad') }, r.timeout ? '⏱' : r.error ? lastLine(r.error) : norm(r.output) || ' '))),
          ok ? null : el('p', { class: 'pm-why' }, '🤔 ', explain(r, x.output))));
      box.append(row);
    });
    return box;
  }

  return { gameCode, check, resultsView, explain, fixCode };
})();
