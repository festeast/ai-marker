#!/usr/bin/env python3
# Генератор режима «Решение проблемы»: из content.py делает
#   public/problem-games.js — игры (логика со «сломанными» методами + экран на движке), тексты проблем,
#                             стартовые блоки, названия тестов (без решений);
#   supabase/schema.sql     — функция _problem_set() между метками @problem-set: тесты с ожидаемым
#                             выводом, решения учителя (Python и блоки). Решения ученикам не уходят.
# Проверяет: решение учителя проходит все тесты, «сломанная» версия падает хотя бы на одном;
# игра запускается на движке (headless, harness.py) и со всеми ошибками, и со всеми решениями.
# Запуск: python3 tools/problem/build.py
import io, json, os, re, sys, contextlib, random

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
from content import GAMES  # noqa: E402
from blocks import workspace  # noqa: E402


def indent(code, n=4):
    return ''.join((' ' * n + l if l.strip() else l) for l in code.splitlines(True))


def logic_with(game, fixes=None):
    """Логика игры: на месте #@key — сломанный метод (или решение из fixes)."""
    src = game['logic']
    for p in game['problems']:
        key = game['id'] + str(p['n'])
        code = (fixes or {}).get(key, p['bug'])
        src = src.replace('#@' + key + '\n', indent(code) + '\n' if code else '')
    assert '#@' not in src, src
    return src.strip('\n') + '\n'


def patch_line(p):
    return '%s.%s = %s\n' % (p['cls'], p['method'], p['method'])


def run(code):
    out = io.StringIO()
    ns = {'__name__': '__main__'}
    try:
        with contextlib.redirect_stdout(out):
            exec(compile(code, 'test.py', 'exec'), ns)
        return out.getvalue(), ''
    except BaseException as e:  # noqa
        return out.getvalue(), type(e).__name__ + ': ' + str(e)


def empty_method(p):
    return 'def %s(%s):\n    pass\n' % (p['method'], ', '.join(['self'] + p['params']))


def norm(s):
    return '\n'.join(l.rstrip() for l in s.replace('\r\n', '\n').split('\n')).rstrip()


def build():
    js_games, js_problems, sql_tasks = [], {}, []
    for g in GAMES:
        base = logic_with(g)
        js_games.append({'id': g['id'], 'title': g['title'], 'about': g['about'], 'sprite': g['sprite'],
                         'logic': base, 'view': g['view'].strip('\n') + '\n',
                         'problems': [g['id'] + str(p['n']) for p in g['problems']]})
        for p in g['problems']:
            key = g['id'] + str(p['n'])
            tests = []
            bug_code = p['bug'] or empty_method(p)
            failed = 0
            for name, code in p['tests']:
                driver = base + patch_line(p) + p['deps'] + code + '\n'
                out, err = run(p['ref'] + '\n' + driver)
                assert not err, (key, name['ru'], err)
                bout, berr = run(bug_code + '\n' + driver)
                if berr or norm(bout) != norm(out):
                    failed += 1
                tests.append({'code': code, 'output': norm(out), 'visible': True})
            assert failed, (key, 'сломанная версия проходит все тесты')
            js_problems[key] = {
                'game': g['id'], 'n': p['n'], 'cls': p['cls'], 'method': p['method'], 'params': p['params'],
                'override': bool(p.get('override')), 'title': p['title'], 'story': p['story'], 'goal': p['goal'],
                'hint': p['hint'], 'values': p['values'], 'sets': p['sets'], 'attrs': p['attrs'],
                'calls': [[m, n] for m, n in p['calls']], 'loops': bool(p.get('loops')),
                'start': workspace(p['bug_b']), 'tests': [name for name, _ in p['tests']],
            }
            sql_tasks.append({'key': key, 'game': g['id'], 'n': p['n'], 'title': p['title']['ru'],
                              'deps': p['deps'], 'tests': tests,
                              'reference': json.dumps({'py': p['ref'], 'blocks': workspace(p['ref_b'])}, ensure_ascii=False)})
            print('%-4s %-28s тестов %d, сломанная падает на %d' % (key, p['cls'] + '.' + p['method'], len(tests), failed))
    check_games()
    write_js(js_games, js_problems)
    write_sql(sql_tasks)
    if len(sys.argv) > 2 and sys.argv[1] == '--blocks':
        check_blocks(sys.argv[2])


# ---------- блоки: Blockly делает из блоков Python, он проходит (решение) / не проходит (старт) тесты ----------
def check_blocks(node_modules):
    import subprocess
    res = subprocess.run(['node', os.path.join(HERE, 'verify-blocks.js'), node_modules], capture_output=True, text=True, check=True)
    codes = json.loads(res.stdout)
    for g in GAMES:
        base = logic_with(g)
        for p in g['problems']:
            key = g['id'] + str(p['n'])
            ok_ref, ok_bug = 0, 0
            for name, code in p['tests']:
                driver = base + patch_line(p) + p['deps'] + code + '\n'
                want, _ = run(p['ref'] + '\n' + driver)
                out, err = run(codes[key]['ref'] + '\n' + driver)
                ok_ref += (not err and norm(out) == norm(want))
                out, err = run(codes[key]['bug'] + '\n' + driver)
                ok_bug += (not err and norm(out) == norm(want))
            n = len(p['tests'])
            assert ok_ref == n, (key, 'блоки решения не проходят тесты', codes[key]['ref'])
            assert ok_bug < n, (key, 'стартовые блоки проходят все тесты')
    print('блоки: решения учителя проходят все тесты, стартовые блоки — нет (21 проблема)')


# ---------- игры на движке (headless) ----------
def check_games():
    try:
        import harness
    except Exception as e:  # PIL нет — пропускаем
        print('harness недоступен, игры не проверены:', e)
        return
    for g in GAMES:
        fixes = {g['id'] + str(p['n']): p['ref'] for p in g['problems']}
        for label, logic in (('ошибки', logic_with(g)), ('решения', logic_with(g, fixes))):
            code = 'from engine import *\n\n' + logic + '\n' + g['view']
            rnd = random.Random(1)

            def script(i):
                harness.WIN.MOUSE.clicked = False
                held, pressed = set(), set()
                if g['id'] == 'td' and i % 40 == 5:
                    harness.WIN.MOUSE.x = rnd.choice([60, 140, 220, 300, 380, 460])
                    harness.WIN.MOUSE.y = rnd.choice([80, 110, 250, 280])
                    harness.WIN.MOUSE.clicked = True
                    pressed.add(rnd.choice(['1', '2']))
                if g['id'] == 'rc':
                    held.add('up' if i % 300 < 250 else 'down')
                if g['id'] == 'fm' and i % 30 == 3:
                    harness.WIN.MOUSE.x = rnd.choice([100, 300, 500])
                    harness.WIN.MOUSE.y = rnd.choice([120, 240])
                    harness.WIN.MOUSE.clicked = True
                    pressed.add(rnd.choice(['1', '2', '3', '3', '4']))
                return held, pressed
            game, ns, _ = harness.play(code, frames=2400, script=script,
                                       png=os.path.join('/tmp', 'pm-%s-%s.png' % (g['id'], 'bug' if label == 'ошибки' else 'ref')))
            extra = ''
            if g['id'] == 'td':
                extra = 'волна %d, золото %s, башен %d' % (game.wave, game.player.gold, len(game.towers))
            elif g['id'] == 'rc':
                extra = 'круги %s' % [c.lap for c in game.race.cars]
            else:
                extra = 'день %d, монеты %s' % (game.farm.day, game.farm.coins)
            print('игра %s (%s): %s, состояние %s' % (g['id'], label, extra, game.state))


def write_js(games, problems):
    path = os.path.join(ROOT, 'public', 'problem-games.js')
    sandbox = open(os.path.join(HERE, 'treasure-hunter.py')).read()
    from tour import build_tour
    data = json.dumps({'games': games, 'problems': problems, 'sandbox': sandbox, 'tour': build_tour(sandbox)}, ensure_ascii=False, indent=1)
    with open(path, 'w') as f:
        f.write('// Создано tools/problem/build.py из tools/problem/content.py — не править вручную.\n')
        f.write('// Режим «Решение проблемы»: 3 игры × 7 проблем. Здесь игры со «сломанными» методами,\n')
        f.write('// тексты проблем, стартовые блоки и названия тестов. Решений учителя здесь нет (они в базе).\n')
        f.write('const PROBLEM_GAMES = ' + data + ';\n')
    print('записано', path, os.path.getsize(path), 'байт')


def write_sql(tasks):
    path = os.path.join(ROOT, 'supabase', 'schema.sql')
    src = open(path).read()
    data = json.dumps(tasks, ensure_ascii=False)
    tag = '$pset$'
    assert tag not in data
    body = ('-- @problem-set:begin (создано tools/problem/build.py — не править вручную)\n'
            'create or replace function public._problem_set() returns jsonb\n'
            'language sql immutable set search_path = public as ' + tag + '\n  select ' + tag[:-1] + 'j' + tag[-1:] + data + tag[:-1] + 'j' + tag[-1:] + '::jsonb\n' + tag + ';\n'
            'revoke execute on function public._problem_set() from public, anon, authenticated;\n'
            '-- @problem-set:end')
    pat = re.compile(r'-- @problem-set:begin.*?-- @problem-set:end', re.S)
    assert pat.search(src), 'в schema.sql нет меток @problem-set'
    src = pat.sub(lambda m: body, src)
    with open(path, 'w') as f:
        f.write(src)
    print('обновлено', path, '(_problem_set:', len(data), 'байт)')


if __name__ == '__main__':
    build()
