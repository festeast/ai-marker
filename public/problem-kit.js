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
      if (/IndentationError|TabError/.test(e)) return t('pmx_indent');
      if (/SyntaxError/.test(e)) return t('pmx_syntax');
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

  // ---------- этап 3: игра на Python, которую команда пишет вручную ----------
  const indentOf = (l) => l.match(/^[ \t]*/)[0].replace(/\t/g, '    ').length;
  const blank = (l) => !l.trim() || /^\s*#/.test(l);

  // Найти метод cls.method в файле ученика. Возвращает { code } (без отступа класса) или { error, where }.
  function extractMethod(file, cls, method) {
    const lines = String(file || '').replace(/\r\n?/g, '\n').split('\n');
    const defRe = new RegExp('^(\\s*)def\\s+' + method + '\\s*\\(');
    // Где ещё встречается def method — чтобы подсказать, если написали не в том классе.
    const elsewhere = () => {
      let owner = null;
      for (const l of lines) {
        const c = l.match(/^class\s+(\w+)/);
        if (c) owner = c[1];
        else if (!blank(l) && indentOf(l) === 0) owner = null;
        const d = l.match(defRe);
        if (d && owner !== cls) return owner;
      }
      return undefined;
    };
    const start = lines.findIndex((l) => new RegExp('^class\\s+' + cls + '\\b').test(l));
    if (start < 0) return { error: 'no_class' };
    let end = start + 1;
    while (end < lines.length && (blank(lines[end]) || indentOf(lines[end]) > 0)) end++;
    let found = -1;
    for (let i = start + 1; i < end; i++) {
      const d = lines[i].match(defRe);
      if (d && indentOf(lines[i]) === 4) { found = i; break; }
      if (d && found < 0) found = -2 - i; // def с неверным отступом
    }
    if (found === -1) { const w = elsewhere(); return { error: w === undefined ? 'no_method' : w === null ? 'outside' : 'other_class', where: w }; }
    if (found < -1) return { error: 'bad_indent' };
    let stop = found + 1;
    while (stop < end && (blank(lines[stop]) || indentOf(lines[stop]) > 4)) stop++;
    while (stop > found + 1 && !lines[stop - 1].trim()) stop--;
    const body = lines.slice(found, stop).map((l) => (l.startsWith('    ') ? l.slice(4) : l.replace(/^\s+/, '')));
    const real = body.slice(1).filter((l) => l.trim() && !/^\s*#/.test(l) && !/^\s*pass\s*(#.*)?$/.test(l));
    if (!real.length) return { error: 'empty' };
    return { code: body.join('\n') + '\n' };
  }

  // Файл игры по частям: обычный код и места методов-проблем (как в game.logic, с ошибкой).
  // [{ text }, { key, text }] — text метода без отступа класса.
  function parts(game) {
    const lines = game.logic.replace(/^\n+/, '').split('\n');
    const spots = [];
    for (const key of game.problems) {
      const p = PROBLEM_GAMES.problems[key];
      const start = lines.findIndex((l) => new RegExp('^class\\s+' + p.cls + '\\b').test(l));
      if (start < 0) continue;
      let i = start + 1;
      while (i < lines.length && (blank(lines[i]) || indentOf(lines[i]) > 0)) {
        if (new RegExp('^    def\\s+' + p.method + '\\s*\\(').test(lines[i])) break;
        i++;
      }
      if (i >= lines.length || indentOf(lines[i]) === 0) {
        // Метода в классе нет (наследник ещё не переопределил его) — место в конце класса, пустой метод.
        let end = i;
        while (end > start + 1 && !lines[end - 1].trim()) end--;
        spots.push({ key, from: end, to: end, stub: `def ${p.method}(${['self'].concat(p.params || []).join(', ')}):\n    pass  # TODO\n` });
        continue;
      }
      let stop = i + 1;
      while (stop < lines.length && (blank(lines[stop]) || indentOf(lines[stop]) > 4)) stop++;
      while (stop > i + 1 && !lines[stop - 1].trim()) stop--;
      spots.push({ key, from: i, to: stop });
    }
    spots.sort((x, y) => x.from - y.from);
    const out = [];
    let at = 0;
    for (const sp of spots) {
      const plain = lines.slice(at, sp.from).join('\n').replace(/^\n+|\n+$/g, '');
      if (plain) out.push({ text: plain });
      out.push({ key: sp.key, text: sp.stub || lines.slice(sp.from, sp.to).map((l) => l.slice(4)).join('\n') + '\n' });
      at = sp.to;
    }
    const tail = lines.slice(at).join('\n').replace(/^\n+|\n+$/g, '');
    if (tail) out.push({ text: tail });
    return out;
  }
  // Метод проблемы, как он стоит в игре (с ошибкой) — с него ученик начинает.
  function buggyMethod(game, key) {
    const part = parts(game).find((x) => x.key === key);
    return part ? part.text : '';
  }
  // Пустое место для метода: только первая строка def — весь код ученик пишет сам.
  function emptyMethod(key, withPass) {
    const p = PROBLEM_GAMES.problems[key];
    return `def ${p.method}(${['self'].concat(p.params || []).join(', ')}):\n    ${withPass ? 'pass  # TODO\n' : ''}`;
  }
  // Проверить, что ученик не сломал заголовок метода: первая строка — def method(...):
  function checkHeader(code, p) {
    const first = String(code || '').replace(/^\s*\n/, '').split('\n')[0] || '';
    if (/^\s/.test(first)) return 'bad_indent';
    if (!new RegExp('^def\\s+' + p.method + '\\s*\\(.*\\)\\s*:').test(first)) return 'header';
    const body = String(code).split('\n').slice(1).filter((l) => l.trim() && !/^\s*#/.test(l));
    if (!body.length || body.every((l) => /^\s*pass\s*(#.*)?$/.test(l))) return 'empty';
    return '';
  }

  // Логика игры, где все 7 методов-проблем пустые (pass). Ученик сам ищет нужный класс и метод.
  function skeleton(game) {
    let lines = game.logic.split('\n');
    for (const key of game.problems) {
      const p = PROBLEM_GAMES.problems[key];
      const start = lines.findIndex((l) => new RegExp('^class\\s+' + p.cls + '\\b').test(l));
      if (start < 0) continue;
      let i = start + 1;
      while (i < lines.length && (blank(lines[i]) || indentOf(lines[i]) > 0)) {
        if (new RegExp('^    def\\s+' + p.method + '\\s*\\(').test(lines[i])) break;
        i++;
      }
      if (i >= lines.length || indentOf(lines[i]) === 0) continue;
      let stop = i + 1;
      while (stop < lines.length && (blank(lines[stop]) || indentOf(lines[stop]) > 4)) stop++;
      while (stop > i + 1 && !lines[stop - 1].trim()) stop--;
      lines = lines.slice(0, i).concat([`    def ${p.method}(${['self'].concat(p.params || []).join(', ')}):`, '        pass  # TODO'], lines.slice(stop));
    }
    return lines.join('\n').replace(/^\n+/, '').replace(/\n{4,}/g, '\n\n\n');
  }

  // Все методы-проблемы игры, написанные в файле (для «Играть с моим файлом»).
  function fileFixes(game, file) {
    const out = {};
    for (const key of game.problems) {
      const p = PROBLEM_GAMES.problems[key];
      const r = extractMethod(file, p.cls, p.method);
      if (r.code) out[key] = r.code;
    }
    return out;
  }

  // Редактор кода в textarea: Tab — отступ, Enter сохраняет отступ (и добавляет после «:»).
  function codeEditor(area) {
    area.spellcheck = false;
    for (const a of ['autocapitalize', 'autocomplete', 'autocorrect']) area.setAttribute(a, 'off');
    area.addEventListener('keydown', (e) => {
      if (e.ctrlKey || e.metaKey || e.altKey) return;
      if (e.key === 'Tab' && !e.shiftKey) {
        e.preventDefault();
        document.execCommand('insertText', false, '    ') || area.setRangeText('    ', area.selectionStart, area.selectionEnd, 'end');
        area.dispatchEvent(new Event('input'));
      } else if (e.key === 'Enter' && !e.shiftKey) {
        const before = area.value.slice(0, area.selectionStart);
        const line = before.slice(before.lastIndexOf('\n') + 1);
        let ind = line.match(/^[ \t]*/)[0];
        if (/:\s*(#.*)?$/.test(line)) ind += '    ';
        if (!ind) return;
        e.preventDefault();
        document.execCommand('insertText', false, '\n' + ind) || area.setRangeText('\n' + ind, area.selectionStart, area.selectionEnd, 'end');
        area.dispatchEvent(new Event('input'));
      }
    });
    return area;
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

  return { gameCode, check, resultsView, explain, fixCode, skeleton, extractMethod, fileFixes, codeEditor, parts, buggyMethod, checkHeader, emptyMethod };
})();
