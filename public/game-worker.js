// Отдельный поток для игр учеников (задачи «Игра (ООП)» в классной работе).
// Здесь живут Pyodide, движок game-engine.py и сама игра; страница передаёт сюда холст
// (OffscreenCanvas), нажатия клавиш и мышь. Если игра зависнет, страница просто перезапустит поток.
// Используется из game-runtime.js.
let py = null;
let assets = {};
let keys = new Set();
let pressed = new Set();
let beatCount = 0;
const post = (m) => postMessage(m);

// ---------- встроенные пиксельные картинки: game-sprites.js (те же, что в панели «Спрайты») ----------
importScripts('game-sprites.js' + self.location.search);
function builtinAssets() {
  const out = {};
  for (const name in GAME_SPRITES) out[name] = makeSpriteSheet(GAME_SPRITES[name], (w, h) => new OffscreenCanvas(w, h));
  return out;
}

// Проверка тестами (хакатон): код ученика выполняется с __name__ = 'solution', Game.run() ничего
// не запускает, затем код проверки вызывает классы ученика. Холст — невидимый OffscreenCanvas.
const TEST_PY = `
import sys, io, traceback, engine
def _am_game_test(code, driver, inp):
    engine.stop_all()
    out = io.StringIO()
    saved = sys.stdout, sys.stderr, sys.stdin
    sys.stdout = sys.stderr = out
    sys.stdin = io.StringIO(inp)
    orig_run = engine.Game.run
    engine.Game.run = lambda self: None
    err = ""
    try:
        ns = {"__name__": "solution"}
        exec(compile(code, "game.py", "exec"), ns)
        ns["__name__"] = "__main__"
        exec(compile(driver, "test.py", "exec"), ns)
    except BaseException:
        et, ev, tb = sys.exc_info()
        err = et.__name__ + ": " + str(ev)
    finally:
        engine.Game.run = orig_run
        sys.stdout, sys.stderr, sys.stdin = saved
        engine.stop_all()
    return [out.getvalue(), err]
`;

// ---------- то, что движок вызывает через js.globalThis ----------
self.getAsset = (name) => assets[name];
self.getAssetText = () => undefined;
self.keyDown = (n) => keys.has(n);
self.keyPressed = (n) => pressed.has(n);
self.endFrame = () => {
  pressed.clear();
  self.MOUSE.clicked = false;
  beatCount++;
  if (beatCount % 20 === 0) post({ type: 'beat' });
};
self.MOUSE = { x: 0, y: 0, down: false, clicked: false };
self.onGameSize = (w, h) => post({ type: 'size', w, h });
self.onGameScore = (n) => post({ type: 'score', n: Number(n) });
self.gameError = (line, msg) => post({ type: 'error', line, msg });
if (!self.requestAnimationFrame) {
  self.requestAnimationFrame = (cb) => setTimeout(() => cb(performance.now()), 16);
  self.cancelAnimationFrame = (id) => clearTimeout(id);
}

// Маленькая картинка игры (JPEG) для галереи.
async function snapshot() {
  const c = self.GAME_CANVAS;
  if (!c) { post({ type: 'thumb', dataUrl: null }); return; }
  const w = 192;
  const h = Math.max(1, Math.round((w * c.height) / c.width));
  const tc = new OffscreenCanvas(w, h);
  tc.getContext('2d').drawImage(c, 0, 0, w, h);
  const blob = await tc.convertToBlob({ type: 'image/jpeg', quality: 0.7 });
  const fr = new FileReader();
  fr.onload = () => post({ type: 'thumb', dataUrl: fr.result });
  fr.readAsDataURL(blob);
}

self.onmessage = async (ev) => {
  const m = ev.data;
  try {
    if (m.type === 'init') {
      importScripts(m.indexURL + 'pyodide.js');
      py = await loadPyodide({ indexURL: m.indexURL });
      py.setStdout({ batched: (s) => post({ type: 'log', text: s }) });
      py.setStderr({ batched: (s) => post({ type: 'log', text: s }) });
      const engine = await (await fetch(m.engineUrl)).text();
      py.globals.set('ENGINE_SRC', engine);
      py.runPython(
        'import sys, types\n' +
          'mod = types.ModuleType("engine")\n' +
          'exec(compile(ENGINE_SRC, "engine.py", "exec"), mod.__dict__)\n' +
          'sys.modules["engine"] = mod\n'
      );
      post({ type: 'ready' });
    } else if (m.type === 'run') {
      self.GAME_CANVAS = m.canvas;
      keys = new Set();
      pressed = new Set();
      assets = builtinAssets();
      py.globals.set('USER_CODE', m.code);
      post({ type: 'started' });
      py.runPython('import engine\nengine.run_user_code(USER_CODE)');
      const loop = py.runPython('import engine\nbool(engine._current is not None and engine._current._running)');
      if (!loop) post({ type: 'noloop' });
    } else if (m.type === 'test') {
      // Один тест: { id, code, driver, input } → { type: 'testResult', id, output, error }
      self.GAME_CANVAS = new OffscreenCanvas(640, 360);
      keys = new Set();
      pressed = new Set();
      assets = builtinAssets();
      if (!self._testReady) { py.runPython(TEST_PY); self._testReady = true; }
      const res = py.globals.get('_am_game_test')(m.code, m.driver || '', m.input || '');
      const [output, error] = res.toJs();
      res.destroy();
      post({ type: 'testResult', id: m.id, output, error });
    } else if (m.type === 'stop') {
      if (py) py.runPython('import engine\nengine.stop_all()');
    } else if (m.type === 'key') {
      if (m.down) {
        if (!keys.has(m.name)) pressed.add(m.name);
        keys.add(m.name);
      } else keys.delete(m.name);
    } else if (m.type === 'mouse') {
      self.MOUSE.x = m.x;
      self.MOUSE.y = m.y;
      self.MOUSE.down = m.down;
      if (m.click) self.MOUSE.clicked = true;
    } else if (m.type === 'snap') {
      await snapshot();
    }
  } catch (e) {
    post({ type: m.type === 'init' ? 'fatal' : 'error', line: 0, msg: String(e && e.message ? e.message : e) });
  }
};
