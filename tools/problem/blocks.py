# Короткая запись программ Blockly (JSON сохранения рабочей области) для режима «Решение проблемы».
# Свои блоки (public/problem-blocks.js): pm_method (метод-шапка), pm_get (self.x / параметр),
# pm_set / pm_change (присвоить / изменить на), pm_attr (поле объекта: e.x), pm_call0/1 (вызов метода
# со значением), pm_do0/1 (вызов метода как команда), pm_return. Остальные — стандартные блоки Blockly.

_VARS = {}


def vid(name):
    return 'v_' + name


def B(type_, fields=None, inputs=None, extra=None):
    b = {'type': type_}
    if extra:
        b['extraState'] = extra
    if fields:
        b['fields'] = fields
    if inputs:
        b['inputs'] = {k: ({'block': v} if not isinstance(v, list) else {'block': chain(v)}) for k, v in inputs.items() if v is not None}
    return b


def chain(stmts):
    if not stmts:
        return None
    head = dict(stmts[0])
    if len(stmts) > 1:
        head['next'] = {'block': chain(stmts[1:])}
    return head


def num(n):
    return B('math_number', {'NUM': n})


TRUE = B('logic_boolean', {'BOOL': 'TRUE'})
FALSE = B('logic_boolean', {'BOOL': 'FALSE'})
NONE = B('logic_null')


def get(expr):
    return B('pm_get', {'V': expr})


def setx(expr, value):
    return B('pm_set', {'V': expr}, {'VALUE': value})


def change(expr, value):
    return B('pm_change', {'V': expr}, {'VALUE': value})


def attr(name, obj):
    return B('pm_attr', {'A': name}, {'OBJ': obj})


def call(method, obj, args):
    return B('pm_call%d' % len(args), {'M': method}, dict({'OBJ': obj}, **{'ARG%d' % i: a for i, a in enumerate(args)}))


def do(method, obj, args):
    return B('pm_do%d' % len(args), {'M': method}, dict({'OBJ': obj}, **{'ARG%d' % i: a for i, a in enumerate(args)}))


def ret(value):
    return B('pm_return', inputs={'VALUE': value})


def var(name):
    _VARS[name] = 1
    return B('variables_get', {'VAR': {'id': vid(name)}})


def setv(name, value):
    _VARS[name] = 1
    return B('variables_set', {'VAR': {'id': vid(name)}}, {'VALUE': value})


def changev(name, value):
    return setv(name, arith('ADD', var(name), value))


def cmp(op, a, b):
    return B('logic_compare', {'OP': op}, {'A': a, 'B': b})


def arith(op, a, b):
    return B('math_arithmetic', {'OP': op}, {'A': a, 'B': b})


def logic(op, a, b):
    return B('logic_operation', {'OP': op}, {'A': a, 'B': b})


def absv(a):
    return B('math_single', {'OP': 'ABS'}, {'NUM': a})


def length(a):
    return B('lists_length', inputs={'VALUE': a})


def first(a):
    return B('lists_getIndex', {'MODE': 'GET', 'WHERE': 'FIRST'}, {'VALUE': a}, extra={'isStatement': False})


def if_(cond, then, else_=None):
    extra = {'hasElse': True} if else_ is not None else None
    return B('controls_if', inputs={'IF0': cond, 'DO0': then, 'ELSE': else_}, extra=extra)


def foreach(name, lst, body):
    _VARS[name] = 1
    return B('controls_forEach', {'VAR': {'id': vid(name)}}, {'LIST': lst, 'DO': body})


def workspace(body):
    """Полная рабочая область: шапка метода с телом + переменные, которые встретились в теле."""
    names = set()

    def walk(x):
        if isinstance(x, dict):
            f = x.get('fields', {})
            v = f.get('VAR')
            if isinstance(v, dict) and 'id' in v:
                names.add(v['id'][2:])
            for val in x.values():
                walk(val)
        elif isinstance(x, list):
            for val in x:
                walk(val)

    walk(body or [])
    root = {'type': 'pm_method', 'x': 20, 'y': 20, 'deletable': False}
    if body:
        root['inputs'] = {'BODY': {'block': chain(body)}}
    ws = {'blocks': {'languageVersion': 0, 'blocks': [root]}}
    if names:
        ws['variables'] = [{'name': n, 'id': vid(n)} for n in sorted(names)]
    return ws
