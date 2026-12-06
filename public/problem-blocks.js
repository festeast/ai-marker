// Блоки (Blockly) для режима «Решение проблемы»: ученик чинит метод класса игры только блоками.
// Свои блоки: pm_method — шапка метода (не удаляется), pm_get — self.поле или параметр, pm_attr — поле
// объекта (e.x), pm_set / pm_change — присвоить / изменить на, pm_call0/1 и pm_do0/1 — вызвать метод
// (со значением / командой), pm_return — вернуть. Списки вариантов в блоках берутся из проблемы,
// которую страница кладёт в рабочую область (workspace.pmProblem), — так блоки разных проблем
// живут на одной странице (решения одноклассников в чате).
//
// ProblemBlocks.load()                          → Promise: Blockly загружен
// ProblemBlocks.mount(host, problem, opts)       → { ws, code(), state(), set(state), resize(), dispose() }
//    opts: { state, readOnly, onChange }
// ProblemBlocks.toCode(problem, state)           → Python-код метода (без экрана)
// ProblemBlocks.setDialogs({ prompt, alert, confirm }) — свои окна вместо window.prompt/alert/confirm
//    (окна браузера уводят фокус со страницы, и контроль засчитал бы это как уход).
// Подключается после i18n.js и app.js (нужен t).
const ProblemBlocks = (() => {
  const VERSION = '13.5.0';
  const BASE = window.BLOCKLY_BASE || `https://cdn.jsdelivr.net/npm/blockly@${VERSION}/`;
  let loading = null;

  function script(src) {
    return new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = src;
      s.onload = resolve;
      s.onerror = () => reject(new Error(t('err_code_load_failed') + ' (Blockly)'));
      document.head.append(s);
    });
  }

  function load() {
    if (!loading) {
      loading = (async () => {
        await script(BASE + 'blockly_compressed.js');
        await script(BASE + 'blocks_compressed.js');
        await script(BASE + 'python_compressed.js');
        // У Blockly нет казахского перевода — для kk берём русский.
        const msg = { ru: 'ru', kk: 'ru', en: 'en', tr: 'tr' }[LANG] || 'ru';
        await script(BASE + 'msg/' + msg + '.js');
        define();
      })();
      loading.catch(() => { loading = null; });
    }
    return loading;
  }

  // ---------- свои блоки ----------
  const C_OBJ = 210, C_ACT = 20, C_METHOD = 290;
  const prob = (block) => (block.workspace && block.workspace.pmProblem) || { values: [], sets: [], attrs: [], calls: [], params: [] };
  const opts = (list) => (list && list.length ? list.map((x) => [String(x), String(x)]) : [['?', '?']]);

  function define() {
    const B = Blockly.Blocks;
    const py = python.pythonGenerator;
    const O = python.Order;

    B.pm_method = {
      init() {
        const p = prob(this);
        this.appendDummyInput()
          .appendField(t(p.override ? 'pmb_override' : 'pmb_method'))
          .appendField(new Blockly.FieldLabelSerializable(`${p.cls || '?'}.${p.method || '?'}(${['self'].concat(p.params || []).join(', ')})`), 'SIG');
        this.appendStatementInput('BODY');
        this.setColour(C_METHOD);
        this.setDeletable(false);
        this.setTooltip(t('pmb_method_tip'));
      },
    };
    py.forBlock.pm_method = (block, gen) => {
      const p = prob(block);
      const body = gen.statementToCode(block, 'BODY') || gen.INDENT + 'pass\n';
      return `def ${p.method}(${['self'].concat(p.params || []).join(', ')}):\n${body}`;
    };

    B.pm_get = {
      init() {
        this.appendDummyInput().appendField(new Blockly.FieldDropdown(() => opts(prob(this).values)), 'V');
        this.setOutput(true);
        this.setColour(C_OBJ);
        this.setTooltip(t('pmb_get_tip'));
      },
    };
    py.forBlock.pm_get = (block) => [block.getFieldValue('V'), O.MEMBER];

    B.pm_attr = {
      init() {
        this.appendValueInput('OBJ');
        this.appendDummyInput().appendField('.').appendField(new Blockly.FieldDropdown(() => opts(prob(this).attrs)), 'A');
        this.setInputsInline(true);
        this.setOutput(true);
        this.setColour(C_OBJ);
        this.setTooltip(t('pmb_attr_tip'));
      },
    };
    py.forBlock.pm_attr = (block, gen) => [`${gen.valueToCode(block, 'OBJ', O.MEMBER) || 'None'}.${block.getFieldValue('A')}`, O.MEMBER];

    function setLike(name, label, op, tip) {
      B[name] = {
        init() {
          this.appendValueInput('VALUE')
            .appendField(t(label))
            .appendField(new Blockly.FieldDropdown(() => opts(prob(this).sets)), 'V')
            .appendField(op);
          this.setInputsInline(true);
          this.setPreviousStatement(true);
          this.setNextStatement(true);
          this.setColour(C_ACT);
          this.setTooltip(t(tip));
        },
      };
    }
    setLike('pm_set', 'pmb_set', '=', 'pmb_set_tip');
    setLike('pm_change', 'pmb_change', '+=', 'pmb_change_tip');
    py.forBlock.pm_set = (block, gen) => `${block.getFieldValue('V')} = ${gen.valueToCode(block, 'VALUE', O.NONE) || 'None'}\n`;
    py.forBlock.pm_change = (block, gen) => `${block.getFieldValue('V')} += ${gen.valueToCode(block, 'VALUE', O.ADDITIVE) || '0'}\n`;

    // Вызов метода: (объект).метод(аргумент). 0 или 1 аргумент; список методов — из проблемы.
    for (const n of [0, 1]) {
      for (const stmt of [false, true]) {
        const name = (stmt ? 'pm_do' : 'pm_call') + n;
        B[name] = {
          init() {
            if (stmt) this.appendDummyInput().appendField(t('pmb_do'));
            this.appendValueInput('OBJ');
            this.appendDummyInput().appendField('.').appendField(new Blockly.FieldDropdown(() =>
              opts((prob(this).calls || []).filter((c) => c[1] === n).map((c) => c[0]))), 'M').appendField('(');
            if (n) this.appendValueInput('ARG0');
            this.appendDummyInput().appendField(')');
            this.setInputsInline(true);
            if (stmt) { this.setPreviousStatement(true); this.setNextStatement(true); this.setColour(C_ACT); } else { this.setOutput(true); this.setColour(C_OBJ); }
            this.setTooltip(t('pmb_call_tip'));
          },
        };
        py.forBlock[name] = (block, gen) => {
          const obj = gen.valueToCode(block, 'OBJ', O.MEMBER) || 'self';
          const args = n ? gen.valueToCode(block, 'ARG0', O.NONE) || 'None' : '';
          const code = `${obj}.${block.getFieldValue('M')}(${args})`;
          return stmt ? code + '\n' : [code, O.FUNCTION_CALL];
        };
      }
    }

    B.pm_return = {
      init() {
        this.appendValueInput('VALUE').appendField(t('pmb_return'));
        this.setPreviousStatement(true);
        this.setColour(C_METHOD);
        this.setTooltip(t('pmb_return_tip'));
      },
    };
    py.forBlock.pm_return = (block, gen) => `return ${gen.valueToCode(block, 'VALUE', O.NONE) || 'None'}\n`;

    if (Blockly.dialog) {
      if (dialogs.prompt) Blockly.dialog.setPrompt(dialogs.prompt);
      if (dialogs.alert) Blockly.dialog.setAlert(dialogs.alert);
      if (dialogs.confirm) Blockly.dialog.setConfirm(dialogs.confirm);
    }
  }

  const dialogs = {};
  function setDialogs(d) {
    Object.assign(dialogs, d);
    if (window.Blockly && Blockly.dialog) {
      if (d.prompt) Blockly.dialog.setPrompt(d.prompt);
      if (d.alert) Blockly.dialog.setAlert(d.alert);
      if (d.confirm) Blockly.dialog.setConfirm(d.confirm);
    }
  }

  // ---------- панель блоков для проблемы ----------
  function toolbox(p) {
    const blk = (type, fields, extra) => Object.assign({ kind: 'block', type }, fields ? { fields } : {}, extra || {});
    const objects = [];
    for (const v of p.values || []) objects.push(blk('pm_get', { V: v }));
    for (const a of p.attrs || []) objects.push(blk('pm_attr', { A: a }));
    for (const [m, n] of p.calls || []) {
      objects.push(blk('pm_call' + n, { M: m }));
      objects.push(blk('pm_do' + n, { M: m }));
    }
    const actions = [];
    for (const v of p.sets || []) actions.push(blk('pm_set', { V: v }), blk('pm_change', { V: v }));
    actions.push(blk('pm_return'));
    const cats = [
      { kind: 'category', name: t('pmb_cat_objects'), colour: C_OBJ, contents: objects },
      { kind: 'category', name: t('pmb_cat_actions'), colour: C_ACT, contents: actions },
      { kind: 'category', name: t('pmb_cat_logic'), categorystyle: 'logic_category', contents: [
        blk('controls_if'), blk('controls_if', null, { extraState: { hasElse: true } }),
        blk('logic_compare'), blk('logic_operation'), blk('logic_negate'), blk('logic_boolean'), blk('logic_null')] },
      { kind: 'category', name: t('pmb_cat_math'), categorystyle: 'math_category', contents: [
        blk('math_number', { NUM: 0 }), blk('math_number', { NUM: 1 }), blk('math_number', { NUM: 2 }),
        blk('math_arithmetic', { OP: 'ADD' }), blk('math_arithmetic', { OP: 'MINUS' }), blk('math_arithmetic', { OP: 'MULTIPLY' }),
        blk('math_arithmetic', { OP: 'DIVIDE' }), blk('math_arithmetic', { OP: 'POWER' }), blk('math_single', { OP: 'ABS' })] },
    ];
    const lists = [blk('controls_forEach'), blk('lists_length'), blk('lists_getIndex', { MODE: 'GET', WHERE: 'FIRST' })];
    cats.push({ kind: 'category', name: t('pmb_cat_lists'), categorystyle: 'loop_category', contents: lists });
    cats.push({ kind: 'category', name: t('pmb_cat_vars'), categorystyle: 'variable_category', custom: 'VARIABLE' });
    return { kind: 'categoryToolbox', contents: cats };
  }

  function generate(ws) {
    const gen = python.pythonGenerator;
    gen.init(ws);
    const root = ws.getTopBlocks(false).find((b) => b.type === 'pm_method');
    let code = root ? gen.blockToCode(root) : '';
    if (Array.isArray(code)) code = code[0];
    code = gen.finish(code);
    return code.replace(/\n{3,}/g, '\n\n').trim() + '\n';
  }

  function emptyState() {
    return { blocks: { languageVersion: 0, blocks: [{ type: 'pm_method', x: 20, y: 20, deletable: false }] } };
  }

  function loadState(ws, state) {
    Blockly.Events.disable();
    try {
      ws.clear();
      Blockly.serialization.workspaces.load(state && state.blocks ? state : emptyState(), ws);
      if (!ws.getTopBlocks(false).some((b) => b.type === 'pm_method')) {
        Blockly.serialization.blocks.append({ type: 'pm_method', x: 20, y: 20, deletable: false }, ws);
      }
    } finally { Blockly.Events.enable(); }
  }

  function mount(host, problem, o = {}) {
    const ws = Blockly.inject(host, {
      toolbox: o.readOnly ? undefined : toolbox(problem),
      readOnly: !!o.readOnly,
      trashcan: !o.readOnly,
      scrollbars: true,
      sounds: false,
      renderer: 'zelos',
      media: BASE + 'media/',
      zoom: { controls: true, wheel: false, startScale: o.readOnly ? 0.7 : 0.85, maxScale: 2, minScale: 0.4 },
      move: { scrollbars: true, drag: true, wheel: true },
      grid: o.readOnly ? undefined : { spacing: 24, length: 2, colour: '#e5e7eb', snap: true },
    });
    ws.pmProblem = problem;
    loadState(ws, o.state);
    if (!o.readOnly) ws.addChangeListener(Blockly.Events.disableOrphans);
    if (o.onChange) {
      ws.addChangeListener((e) => {
        if (e.isUiEvent || e.type === Blockly.Events.FINISHED_LOADING) return;
        o.onChange();
      });
    }
    return {
      ws,
      code: () => generate(ws),
      state: () => Blockly.serialization.workspaces.save(ws),
      set: (state) => loadState(ws, state),
      resize: () => Blockly.svgResize(ws),
      dispose: () => ws.dispose(),
    };
  }

  function toCode(problem, state) {
    const ws = new Blockly.Workspace();
    ws.pmProblem = problem;
    try {
      loadState(ws, state);
      return generate(ws);
    } finally { ws.dispose(); }
  }

  return { load, mount, toCode, setDialogs, toolbox, VERSION, _define: define };
})();
