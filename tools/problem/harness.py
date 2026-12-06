# Headless runner for public/game-engine.py: fake browser canvas drawn with PIL.
# Used to (1) check that every code example in the deck really runs and (2) render screenshots.
import sys, types, json, math, io, contextlib
from PIL import Image, ImageDraw, ImageFont

HERE = __file__.rsplit('/', 1)[0]
ENGINE = HERE + '/../../public/game-engine.py'
SCALE = 2
SPRITES = json.load(open(HERE + '/sprites.json'))
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf'


def color(c):
    from PIL import ImageColor
    return ImageColor.getrgb(c) if isinstance(c, str) else (255, 255, 255)


class Sheet:
    def __init__(self, d):
        n = len(d['frames'])
        im = Image.new('RGBA', (8 * n, 8), (0, 0, 0, 0))
        for f, rows in enumerate(d['frames']):
            for y, row in enumerate(rows):
                for x, ch in enumerate(row):
                    col = d['pal'].get(ch)
                    if col:
                        im.putpixel((f * 8 + x, y), color(col) + (255,))
        self.img = im
        self.fw = 8; self.fh = 8; self.cols = n; self.frames = n


SHEETS = {k: Sheet(v) for k, v in SPRITES.items()}


class Ctx:
    def __init__(self, canvas):
        self.canvas = canvas
        self.fillStyle = 'white'; self.strokeStyle = 'white'; self.lineWidth = 1
        self.font = '10px monospace'; self.textAlign = 'left'; self.textBaseline = 'top'
        self.imageSmoothingEnabled = False
        self._path = []; self._tf = [(0, 0, 1)]

    @property
    def im(self):
        return self.canvas.im

    def _d(self):
        return ImageDraw.Draw(self.im)

    def _pt(self, x, y):
        tx, ty, sx = self._tf[-1]
        return (tx + x * sx) * SCALE, (ty + y) * SCALE

    def fillRect(self, x, y, w, h):
        if w <= 0 or h <= 0:
            return
        x1, y1 = self._pt(x, y); x2, y2 = self._pt(x + w, y + h)
        if abs(x2 - x1) < 1 or y2 - y1 < 1:
            return
        self._d().rectangle([min(x1, x2), y1, max(x1, x2) - 1, y2 - 1], fill=color(self.fillStyle))

    def beginPath(self):
        self._path = []

    def arc(self, x, y, r, a, b):
        self._path.append(('arc', x, y, r))

    def moveTo(self, x, y):
        self._path.append(('m', x, y))

    def lineTo(self, x, y):
        self._path.append(('l', x, y))

    def fill(self):
        for p in self._path:
            if p[0] == 'arc':
                cx, cy = self._pt(p[1], p[2]); r = p[3] * SCALE
                self._d().ellipse([cx - r, cy - r, cx + r, cy + r], fill=color(self.fillStyle))

    def stroke(self):
        pts = [self._pt(p[1], p[2]) for p in self._path if p[0] in 'ml']
        if len(pts) > 1:
            self._d().line(pts, fill=color(self.strokeStyle), width=int(self.lineWidth * SCALE))

    def fillText(self, s, x, y):
        size = int(self.font.split('px')[0].split()[-1])
        f = ImageFont.truetype(FONT, size * SCALE)
        px, py = self._pt(x, y)
        w = self._d().textlength(s, font=f)
        if self.textAlign == 'center':
            px -= w / 2
        elif self.textAlign == 'right':
            px -= w
        self._d().text((px, py), s, font=f, fill=color(self.fillStyle))

    def save(self):
        self._tf.append(self._tf[-1])

    def restore(self):
        self._tf.pop()

    def translate(self, x, y):
        tx, ty, sx = self._tf[-1]
        self._tf[-1] = (tx + x * sx, ty + y, sx)

    def scale(self, a, b):
        tx, ty, sx = self._tf[-1]
        self._tf[-1] = (tx, ty, sx * a)

    def drawImage(self, img, sx, sy, sw, sh, dx, dy, dw, dh):
        crop = img.crop((sx, sy, sx + sw, sy + sh))
        flip = self._tf[-1][2] < 0
        x1, y1 = self._pt(dx, dy); x2, _ = self._pt(dx + dw, dy)
        W = int(round(abs(x2 - x1))); H = int(round(dh * SCALE))
        if W <= 0 or H <= 0:
            return
        crop = crop.resize((W, H), Image.NEAREST)
        if flip:
            crop = crop.transpose(Image.FLIP_LEFT_RIGHT)
        self.im.alpha_composite(crop, (int(min(x1, x2)), int(y1)))


class Canvas:
    def __init__(self):
        self._w = 640; self._h = 360; self.im = Image.new('RGBA', (self._w * SCALE, self._h * SCALE))
        self.ctx = Ctx(self)

    def _resize(self):
        self.im = Image.new('RGBA', (self._w * SCALE, self._h * SCALE))

    @property
    def width(self): return self._w

    @width.setter
    def width(self, v): self._w = int(v); self._resize()

    @property
    def height(self): return self._h

    @height.setter
    def height(self, v): self._h = int(v); self._resize()

    def getContext(self, kind): return self.ctx


class Mouse:
    x = 0; y = 0; clicked = False; down = False


class Win:
    def __init__(self):
        self.GAME_CANVAS = Canvas(); self.MOUSE = Mouse()
        self.held = set(); self.pressed_now = set(); self.errors = []; self.scores = []

    def getAsset(self, name): return SHEETS.get(name)
    def getAssetText(self, name): return None
    def keyDown(self, n): return n in self.held
    def keyPressed(self, n): return n in self.pressed_now
    def endFrame(self): self.pressed_now = set()
    def onGameSize(self, w, h): pass
    def onGameScore(self, n): self.scores.append(n)
    def gameError(self, line, msg): self.errors.append((line, msg))
    def requestAnimationFrame(self, cb): return 1
    def cancelAnimationFrame(self, i): pass


WIN = Win()
js = types.ModuleType('js'); js.globalThis = WIN
pyodide = types.ModuleType('pyodide'); ffi = types.ModuleType('pyodide.ffi'); ffi.create_proxy = lambda f: f
pyodide.ffi = ffi
sys.modules.update({'js': js, 'pyodide': pyodide, 'pyodide.ffi': ffi})
engine = types.ModuleType('engine')
exec(compile(open(ENGINE).read(), 'engine.py', 'exec'), engine.__dict__)
sys.modules['engine'] = engine


def play(code, frames=60, script=None, png=None, dt=1 / 60):
    """Run the student's code, then the game loop for `frames` frames.
    script(i) -> (held_keys, pressed_keys) for frame i. Returns (game, namespace, printed text)."""
    global WIN
    WIN.errors = []; WIN.scores = []
    ran = []
    orig = engine.Game.run
    engine.Game.run = lambda self: ran.append(self)
    ns = {'__name__': '__main__'}
    out = io.StringIO()
    try:
        with contextlib.redirect_stdout(out):
            exec(compile(code, 'game.py', 'exec'), ns)
    finally:
        engine.Game.run = orig
    g = ran[-1] if ran else None
    if g is not None:
        for i in range(frames):
            held, pr = script(i) if script else (set(), set())
            WIN.held = set(held); WIN.pressed_now = set(pr)
            with contextlib.redirect_stdout(out):
                g.update(dt)
                g.draw()
            WIN.endFrame()
        if png:
            WIN.GAME_CANVAS.im.convert('RGB').save(png)
    if WIN.errors:
        raise RuntimeError(WIN.errors)
    return g, ns, out.getvalue()


def sprite_png(name, path, px=256, frame=0):
    im = SHEETS[name].img.crop((frame * 8, 0, frame * 8 + 8, 8)).resize((px, px), Image.NEAREST)
    im.save(path)
