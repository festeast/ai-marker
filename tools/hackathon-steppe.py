# Готовый проект хакатона «Steppe Games»: казахские национальные игры и ценности.
# Одна тема, 4 уровня от лёгкого к сложному. Ученик строит одну игру (интерфейс на движке
# public/game-engine.py) и с каждым уровнем добавляет классы. Скрытые тесты вызывают классы ученика
# и сравнивают напечатанное. У каждого уровня есть платные подсказки (−10 / −20 / −30 баллов).
# Ожидаемый вывод считается здесь по эталонному решению (движок запускается с заглушкой браузера).
# Запуск: python3 tools/hackathon-steppe.py public/hackathon-projects.js
import contextlib, io, json, sys, types

# ---------- заглушка браузера для движка ----------
class _Any:
    def __init__(self, **kw): self.__dict__.update(kw)
    def __getattr__(self, name): return _Any()
    def __call__(self, *a, **k): return _Any()
    def __bool__(self): return False

class _Win:
    def __init__(self):
        self.GAME_CANVAS = _Any(width=640, height=360)
        self.MOUSE = _Any(x=0, y=0, down=False, clicked=False)
    def getAsset(self, name): return _Any(fw=8, fh=8, cols=1, frames=1)
    def keyDown(self, n): return False
    def keyPressed(self, n): return False
    def endFrame(self): pass
    def onGameSize(self, w, h): pass
    def onGameScore(self, n): pass
    def gameError(self, line, msg): print("[error]", line, msg)
    def requestAnimationFrame(self, cb): return 0
    def cancelAnimationFrame(self, i): pass

js = types.ModuleType('js'); js.globalThis = _Win()
pyodide = types.ModuleType('pyodide'); ffi = types.ModuleType('pyodide.ffi'); ffi.create_proxy = lambda f: f
pyodide.ffi = ffi
sys.modules.update({'js': js, 'pyodide': pyodide, 'pyodide.ffi': ffi})
engine = types.ModuleType('engine')
exec(compile(open(sys.argv[2] if len(sys.argv) > 2 else 'public/game-engine.py').read(), 'engine.py', 'exec'), engine.__dict__)
sys.modules['engine'] = engine


BRIEF = """Steppe Games — Kazakh national games and values, built with classes.

It is Nauryz in the aul. A young batyr walks across the steppe between yurts, collects asyks, greets the aksakals (elders), is welcomed at the dastarkhan, and competes fairly with other players in national games: kazakh kuresi (wrestling) and kokpar (horse game).

The game shows our national values:
• Respect for elders (Үлкенді сыйлау) — greeting an aksakal gives a blessing (bata) and respect.
• Hospitality (Қонақжайлық) — the dastarkhan gives the guest energy.
• Honesty and fair play (Адалдық) — a rival who loses a fair contest leaves the game with respect, and is counted only once.
• Hard work and patience (Еңбекқорлық) — stones on the road tire you, but you keep going.
• Unity (Бірлік) — the festival is won only when every contest is finished and the batyr is respected.

The game is won when every rival has lost a fair contest and the batyr has at least 30 respect. It is lost when the batyr has no energy left.

You build ONE program step by step: each level adds new classes to the same game. Start every level from your code of the previous level (button "Continue from level …").

What must be true about the product:
• A real game window (640 × 360) that you can play with the keyboard.
• Everything is built with your own classes: the batyr, gifts and rivals are objects. Data inside objects is private (two underscores) and is read through methods.
• The screen always shows the batyr's energy and respect, and a clear message when the game is won or lost.
• Use the national sprites from the panel on the right: batyr, aksakal, asyk, dastarkhan, yurt, palvan, rider, stone, ornament, steppe.
• Hidden tests create your objects and call your methods, so use exactly the class and method names from each level. End your file with  SteppeGame().run()  — the tests do not start the game loop.
• Hints cost points: each opened hint lowers the maximum you can get for that level.
"""

RULES = """
Names must be exactly as written. Hidden tests create your objects, call the methods and compare what is printed. Do not print anything outside the methods. Your file ends with:  SteppeGame().run()
"""

LEVELS = [
dict(title='Level 1 (easy). The batyr and the steppe', points=100, text="""
Start the project: a game window with a batyr you can move across the steppe.

1. class Batyr(Entity)
   • Batyr(x, y) — a 32×32 entity with the sprite "batyr".
   • Private attributes: __energy = 100 (maximum 100) and __respect = 0.
   • get_energy(), get_respect()
   • tire(n) — lowers energy by n, never below 0.
   • rest(n) — raises energy by n, never above 100.
   • add_respect(n) — adds n respect.
   • can_play() — True while energy > 0.
   • update(game, dt) — arrow keys move the batyr (speed 150 pixels per second); he cannot leave the window.

2. class SteppeGame(Game)
   • SteppeGame() — a 640×360 window titled "Steppe Games".
   • self.batyr — the Batyr at (100, 160), added to the game with self.add(...).
   • draw_ui(screen) — shows  Energy: <energy>   Respect: <respect>  in the top-left corner.

Note: this level has no ending yet — the game keeps running until you press Stop. The first ending comes in level 2.

Why OOP: the batyr's energy and respect are protected — nobody outside the class may change them directly. Respect is earned, not set.
""" + RULES, hints=[
 dict(title='Game loop', cost=10, text='''# The engine runs the game loop for you: about 60 times a second it calls
# game.update(dt) and then game.draw(). Game.update moves every entity
# by calling entity.update(game, dt). You only override the methods:

class SteppeGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Steppe Games")
        self.batyr = self.add(Batyr(100, 160))

    def draw_ui(self, screen):
        ...   # draw the text here

SteppeGame().run()'''),
 dict(title='Moving with the keys', cost=20, text='''def update(self, game, dt):
    speed = 150 * dt
    if game.key("left"):
        self.x = self.x - speed
    # right, up, down the same way
    # keep inside the window:
    self.x = max(0, min(game.width - self.w, self.x))'''),
 dict(title='Private data with limits', cost=30, text='''class Batyr(Entity):
    def __init__(self, x, y):
        super().__init__(x, y, 32, 32, image="batyr")
        self.__energy = 100

    def get_energy(self):
        return self.__energy

    def tire(self, n):
        self.__energy = max(0, self.__energy - n)'''),
]),
dict(title='Level 2 (medium). Gifts of the aul: inheritance and polymorphism', points=150, text="""
Add things the batyr meets on the steppe. Keep everything from level 1.

1. class Gift(Entity) — the parent of everything the batyr can meet.
   • Gift(x, y, image) — a 24×24 entity.
   • on_meet(batyr) — what happens when the batyr meets it. In Gift it does nothing.

2. Four children of Gift. Each one overrides on_meet:
   • Asyk(x, y, value=10) — sprite "asyk"; the batyr gets value respect (a skilled asyk player is respected).
   • Dastarkhan(x, y) — sprite "dastarkhan"; hospitality: the batyr rests by 30.
   • Aksakal(x, y) — sprite "aksakal"; respect for elders: greeting the elder gives a blessing — 20 respect and rest by 10.
   • Stone(x, y) — sprite "stone"; a hard road: tires the batyr by 20.

3. Batyr.meet(gift) — calls gift.on_meet(self) and removes the gift from the game (gift.kill()).

4. SteppeGame
   • places at least 3 asyks, 1 dastarkhan, 1 aksakal and 1 stone at different places;
   • in update(dt): first super().update(dt) (moves everything), then for every Gift that collides with the batyr call self.batyr.meet(gift). The batyr must not check what kind of gift it is — that is polymorphism.

5. The first ending
   • asyks_left() — how many Asyk objects are still in the game (alive).
   • At the end of update(dt): when asyks_left() is 0, set self.state = "win". The engine's Game.update stops moving everything when the state is not "play", so the game stops.
   • When the state is "win", draw_ui shows  ЖЕҢІС! YOU WIN  in the middle of the screen.

Why OOP: a new tradition or gift is added by writing a new class, without changing Batyr.
""" + RULES, hints=[
 dict(title='Placing the gifts (map code)', cost=10, text='''# Positions in a list, then one loop:
for x, y in [(200, 50), (420, 50), (300, 250)]:
    self.add(Asyk(x, y))
self.add(Dastarkhan(70, 260))'''),
 dict(title='One method, many classes', cost=20, text='''class Gift(Entity):
    def on_meet(self, batyr):
        pass

class Dastarkhan(Gift):
    def on_meet(self, batyr):      # same name, own behaviour
        batyr.rest(30)'''),
 dict(title='Meeting loop in update', cost=30, text='''def update(self, dt):
    super().update(dt)
    for e in list(self.entities):
        if isinstance(e, Gift) and e.alive and e.collides(self.batyr):
            self.batyr.meet(e)'''),
]),
dict(title='Level 3 (harder). National games: rivals and a static counter', points=200, text="""
Add rivals for national games. Keep everything from levels 1–2.

1. class Rival(Entity) — the parent of all rivals.
   • Rival(x, y, skill, strength, image) — a 32×32 entity with private __skill and __strength.
   • A static (class) variable count = how many rivals are still in the festival. Creating a rival adds 1.
   • get_skill(), get_strength()
   • lose_round(n) — lowers skill by n. When skill reaches 0 or less the rival honestly accepts the result and leaves: kill() and Rival.count goes down by 1 (only once, even if he loses again — fair play).
   • challenge(batyr) — the contest tires the batyr: batyr.tire(self.get_strength()).

2. Two children:
   • Rider(x, y) — kokpar rider: skill 30, strength 5, sprite "rider".
   • Palvan(x, y) — kazakh kuresi wrestler: skill 50, strength 10, sprite "palvan". His challenge is different: when the batyr has less than 50 energy the wrestling is twice as hard (double).

3. Batyr
   • private __power = 15 and get_power();
   • compete(rival) — rival.lose_round(self.get_power()).

4. SteppeGame places at least 2 riders and 1 palvan. Rivals move slowly (any way you like). Space: the batyr competes with every rival that touches him.

5. The ending now needs the contests too: the state becomes "win" only when asyks_left() is 0 AND Rival.count is 0.

Why OOP: the festival keeps one shared number of rivals (static), and each national game is played in its own way (overriding).
""" + RULES, hints=[
 dict(title='Moving the rivals', cost=10, text='''def update(self, game, dt):
    self.x = self.x + 40 * dt * self.__dir   # __dir is 1 or -1
    if self.x < 0 or self.x > game.width - self.w:
        self.__dir = -self.__dir'''),
 dict(title='Static counter', cost=20, text='''class Rival(Entity):
    count = 0                  # one number for the whole class

    def __init__(self, x, y, skill, strength, image):
        super().__init__(x, y, 32, 32, image=image)
        Rival.count = Rival.count + 1'''),
 dict(title='Fair loss only once + override', cost=30, text='''def lose_round(self, n):
    if not self.alive:
        return                 # already left the festival
    self.__skill = self.__skill - n
    if self.__skill <= 0:
        self.kill()
        Rival.count = Rival.count - 1

class Palvan(Rival):
    def challenge(self, batyr):
        if batyr.get_energy() < 50:
            batyr.tire(self.get_strength() * 2)
        else:
            batyr.tire(self.get_strength())'''),
]),
dict(title='Level 4 (hard). The festival: rules, win and lose', points=250, text="""
Turn it into a complete game. Keep everything from levels 1–3.

1. Contests
   • Space: the batyr competes with every rival that touches him (batyr.compete(rival)).
   • A rival that touches the batyr challenges him at most once per second. Each rival keeps its own private cooldown timer.

2. SteppeGame.check_state() — sets self.state:
   • "lose" when the batyr cannot play;
   • "win" when Rival.count == 0 and the batyr has at least 30 respect;
   • otherwise it stays "play".
   Call check_state() at the end of every update(dt). When the state becomes "win", call self.report_score(respect + energy) once.

3. The screen
   • When the state is "win" show  ЖЕҢІС! YOU WIN , when it is "lose" show  GAME OVER  in the middle of the screen.
   • Use a TileMap: ornament walls (#) and steppe floor (.); add yurts as decoration. The batyr cannot walk through walls.

4. SteppeGame.restart() — starts a new festival: a new batyr, new gifts and rivals (Rival.count is correct again), state "play". Enter calls restart() after a win or a loss.

Why OOP: the rules of the festival live in one class, and every object takes care of its own data.
""" + RULES, hints=[
 dict(title='Game loop with states', cost=10, text='''def update(self, dt):
    if self.state != "play":
        if self.pressed("enter"):
            self.restart()
        return
    super().update(dt)
    # meetings, contests ...
    self.check_state()'''),
 dict(title='Map code (TileMap)', cost=10, text='''LEVEL = """
####################
#..................#
#..####......####..#
#..................#
####################
"""
self.tilemap = TileMap(LEVEL, 32, {"#": "ornament", ".": "steppe"})
# walls: if not game.tilemap.blocked(new_x, self.y, self.w, self.h): self.x = new_x'''),
 dict(title='Cooldown: once per second', cost=20, text='''def ready(self, dt):
    self.__cooldown = max(0, self.__cooldown - dt)
    if self.__cooldown == 0:
        self.__cooldown = 1.0
        return True
    return False'''),
 dict(title='check_state and restart', cost=30, text='''def check_state(self):
    if not self.batyr.can_play():
        self.state = "lose"
    elif Rival.count == 0 and self.batyr.get_respect() >= 30:
        self.state = "win"
        if not self.scored:
            self.scored = True
            self.report_score(self.batyr.get_respect() + self.batyr.get_energy())

def restart(self):
    Rival.count = 0
    self.entities = []
    self.state = "play"
    # create the batyr, gifts and rivals again'''),
]),
]

REFERENCE = '''from engine import *

LEVEL = """
####################
#..................#
#..####......####..#
#..................#
#......##..##......#
#..................#
#..####......####..#
#..................#
#..................#
####################
"""


class Batyr(Entity):
    def __init__(self, x, y):
        super().__init__(x, y, 32, 32, image="batyr")
        self.__energy = 100
        self.__respect = 0
        self.__power = 15

    def get_energy(self):
        return self.__energy

    def get_respect(self):
        return self.__respect

    def get_power(self):
        return self.__power

    def tire(self, n):
        self.__energy = max(0, self.__energy - n)

    def rest(self, n):
        self.__energy = min(100, self.__energy + n)

    def add_respect(self, n):
        self.__respect = self.__respect + n

    def can_play(self):
        return self.__energy > 0

    def meet(self, gift):
        gift.on_meet(self)
        gift.kill()

    def compete(self, rival):
        rival.lose_round(self.get_power())

    def update(self, game, dt):
        speed = 150 * dt
        dx = dy = 0
        if game.key("left"):
            dx = -speed
        if game.key("right"):
            dx = speed
        if game.key("up"):
            dy = -speed
        if game.key("down"):
            dy = speed
        if dx < 0:
            self.flip = True
        if dx > 0:
            self.flip = False
        wall = game.tilemap
        if wall is None or not wall.blocked(self.x + dx, self.y, self.w, self.h):
            self.x = self.x + dx
        if wall is None or not wall.blocked(self.x, self.y + dy, self.w, self.h):
            self.y = self.y + dy
        self.x = max(0, min(game.width - self.w, self.x))
        self.y = max(0, min(game.height - self.h, self.y))


class Gift(Entity):
    def __init__(self, x, y, image):
        super().__init__(x, y, 24, 24, image=image)

    def on_meet(self, batyr):
        pass


class Asyk(Gift):
    def __init__(self, x, y, value=10):
        super().__init__(x, y, "asyk")
        self.__value = value

    def on_meet(self, batyr):
        batyr.add_respect(self.__value)


class Dastarkhan(Gift):
    def __init__(self, x, y):
        super().__init__(x, y, "dastarkhan")

    def on_meet(self, batyr):
        batyr.rest(30)


class Aksakal(Gift):
    def __init__(self, x, y):
        super().__init__(x, y, "aksakal")

    def on_meet(self, batyr):
        batyr.add_respect(20)
        batyr.rest(10)


class Stone(Gift):
    def __init__(self, x, y):
        super().__init__(x, y, "stone")

    def on_meet(self, batyr):
        batyr.tire(20)


class Rival(Entity):
    count = 0

    def __init__(self, x, y, skill, strength, image):
        super().__init__(x, y, 32, 32, image=image)
        self.__skill = skill
        self.__strength = strength
        self.__cooldown = 0
        self.__dir = 1
        Rival.count = Rival.count + 1

    def get_skill(self):
        return self.__skill

    def get_strength(self):
        return self.__strength

    def lose_round(self, n):
        if not self.alive:
            return
        self.__skill = self.__skill - n
        if self.__skill <= 0:
            self.kill()
            Rival.count = Rival.count - 1

    def challenge(self, batyr):
        batyr.tire(self.get_strength())

    def ready(self, dt):
        self.__cooldown = max(0, self.__cooldown - dt)
        if self.__cooldown == 0:
            self.__cooldown = 1.0
            return True
        return False

    def update(self, game, dt):
        nx = self.x + 40 * dt * self.__dir
        if game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h):
            self.__dir = -self.__dir
        else:
            self.x = nx
        self.flip = self.__dir < 0


class Rider(Rival):
    def __init__(self, x, y):
        super().__init__(x, y, 30, 5, "rider")


class Palvan(Rival):
    def __init__(self, x, y):
        super().__init__(x, y, 50, 10, "palvan")

    def challenge(self, batyr):
        if batyr.get_energy() < 50:
            batyr.tire(self.get_strength() * 2)
        else:
            batyr.tire(self.get_strength())


class SteppeGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Steppe Games")
        self.restart()

    def restart(self):
        Rival.count = 0
        self.entities = []
        self.state = "play"
        self.scored = False
        self.tilemap = TileMap(LEVEL, 32, {"#": "ornament", ".": "steppe"})
        self.yurts = [(40, 40), (560, 40), (300, 70)]
        self.batyr = self.add(Batyr(100, 160))
        for x, y in [(200, 50), (420, 50), (300, 250), (560, 220)]:
            self.add(Asyk(x, y))
        self.add(Dastarkhan(70, 260))
        self.add(Aksakal(500, 280))
        self.add(Stone(330, 110))
        self.add(Rider(220, 230))
        self.add(Rider(450, 120))
        self.add(Palvan(400, 250))

    def update(self, dt):
        if self.state != "play":
            if self.pressed("enter"):
                self.restart()
            return
        super().update(dt)
        for e in list(self.entities):
            if isinstance(e, Gift) and e.alive and e.collides(self.batyr):
                self.batyr.meet(e)
            if isinstance(e, Rival) and e.alive and e.collides(self.batyr):
                if self.pressed("space"):
                    self.batyr.compete(e)
                if e.alive and e.ready(dt):
                    e.challenge(self.batyr)
        self.entities = [e for e in self.entities if e.alive]
        self.check_state()

    def asyks_left(self):
        return len([e for e in self.entities if isinstance(e, Asyk) and e.alive])

    def check_state(self):
        if not self.batyr.can_play():
            self.state = "lose"
        elif Rival.count == 0 and self.batyr.get_respect() >= 30:
            self.state = "win"
            if not self.scored:
                self.scored = True
                self.report_score(self.batyr.get_respect() + self.batyr.get_energy())

    def draw_ui(self, screen):
        for x, y in self.yurts:
            screen.image("yurt", x, y, 28, 28)
        screen.rect(0, 0, 330, 30, "#1d3557")
        screen.text("Energy: " + str(self.batyr.get_energy()) + "   Respect: " + str(self.batyr.get_respect()), 10, 8, 16, "#ffd166")
        if self.state == "win":
            screen.text("ЖЕҢІС! YOU WIN", 320, 160, 40, "#ffd166", "center")
        if self.state == "lose":
            screen.text("GAME OVER", 320, 160, 40, "#ef233c", "center")
        if self.state != "play":
            screen.text("Enter — play again", 320, 210, 18, "white", "center")


SteppeGame().run()
'''

# Эталон по уровням: каждый следующий дописывает предыдущий (как ученик). Уровень 4 — REFERENCE выше.
BATYR_L1 = '''class Batyr(Entity):
    def __init__(self, x, y):
        super().__init__(x, y, 32, 32, image="batyr")
        self.__energy = 100
        self.__respect = 0
{power_init}
    def get_energy(self):
        return self.__energy

    def get_respect(self):
        return self.__respect

    def tire(self, n):
        self.__energy = max(0, self.__energy - n)

    def rest(self, n):
        self.__energy = min(100, self.__energy + n)

    def add_respect(self, n):
        self.__respect = self.__respect + n

    def can_play(self):
        return self.__energy > 0
{extra}
    def update(self, game, dt):
        speed = 150 * dt
        if game.key("left"):
            self.x = self.x - speed
            self.flip = True
        if game.key("right"):
            self.x = self.x + speed
            self.flip = False
        if game.key("up"):
            self.y = self.y - speed
        if game.key("down"):
            self.y = self.y + speed
        self.x = max(0, min(game.width - self.w, self.x))
        self.y = max(0, min(game.height - self.h, self.y))
'''

MEET = '''
    def meet(self, gift):
        gift.on_meet(self)
        gift.kill()
'''
COMPETE = '''
    def get_power(self):
        return self.__power

    def compete(self, rival):
        rival.lose_round(self.get_power())
'''

GIFTS = REFERENCE[REFERENCE.index('class Gift(Entity):'):REFERENCE.index('class Rival(Entity):')]

RIVALS_L3 = '''class Rival(Entity):
    count = 0

    def __init__(self, x, y, skill, strength, image):
        super().__init__(x, y, 32, 32, image=image)
        self.__skill = skill
        self.__strength = strength
        self.__dir = 1
        Rival.count = Rival.count + 1

    def get_skill(self):
        return self.__skill

    def get_strength(self):
        return self.__strength

    def lose_round(self, n):
        if not self.alive:
            return
        self.__skill = self.__skill - n
        if self.__skill <= 0:
            self.kill()
            Rival.count = Rival.count - 1

    def challenge(self, batyr):
        batyr.tire(self.get_strength())

    def update(self, game, dt):
        self.x = self.x + 40 * dt * self.__dir
        if self.x < 0 or self.x > game.width - self.w:
            self.__dir = -self.__dir
        self.flip = self.__dir < 0


''' + REFERENCE[REFERENCE.index('class Rider(Rival):'):REFERENCE.index('class SteppeGame(Game):')]

def game_class(gifts, rivals):
    init = '''class SteppeGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Steppe Games")
        self.background = "#4a5d23"
        self.batyr = self.add(Batyr(100, 160))
'''
    if gifts:
        init += '''        for x, y in [(200, 50), (420, 50), (300, 250), (560, 220)]:
            self.add(Asyk(x, y))
        self.add(Dastarkhan(70, 260))
        self.add(Aksakal(500, 280))
        self.add(Stone(330, 110))
'''
    if rivals:
        init += '''        self.add(Rider(220, 230))
        self.add(Rider(450, 120))
        self.add(Palvan(400, 250))
'''
    upd = ''
    if gifts:
        upd = '''
    def update(self, dt):
        super().update(dt)
        for e in list(self.entities):
            if isinstance(e, Gift) and e.alive and e.collides(self.batyr):
                self.batyr.meet(e)
''' + ('''            if isinstance(e, Rival) and e.alive and e.collides(self.batyr) and self.pressed("space"):
                self.batyr.compete(e)
''' if rivals else '') + '''        self.entities = [e for e in self.entities if e.alive]
        if self.asyks_left() == 0''' + (' and Rival.count == 0' if rivals else '') + ''':
            self.state = "win"

    def asyks_left(self):
        return len([e for e in self.entities if isinstance(e, Asyk) and e.alive])
'''
    ui = '''
    def draw_ui(self, screen):
        screen.rect(0, 0, 330, 30, "#1d3557")
        screen.text("Energy: " + str(self.batyr.get_energy()) + "   Respect: " + str(self.batyr.get_respect()), 10, 8, 16, "#ffd166")
''' + ('''        if self.state == "win":
            screen.text("ЖЕҢІС! YOU WIN", 320, 160, 40, "#ffd166", "center")
''' if gifts else '')
    return init + upd + ui + '''

SteppeGame().run()
'''

def level_ref(n):
    batyr = BATYR_L1.format(power_init='        self.__power = 15\n' if n >= 3 else '',
                            extra=(MEET if n >= 2 else '') + (COMPETE if n >= 3 else ''))
    parts = ['from engine import *\n\n', batyr, '\n']
    if n >= 2:
        parts.append('\n' + GIFTS)
    if n >= 3:
        parts.append(RIVALS_L3)
    parts.append(('\n' if n < 2 else '') + game_class(n >= 2, n >= 3))
    return ''.join(parts)

REFS = [level_ref(1), level_ref(2), level_ref(3), REFERENCE]

TESTS = [
# ---------- уровень 1 ----------
['''
b = Batyr(10, 20)
print(b.get_energy(), b.get_respect(), b.can_play())
b.tire(30)
b.add_respect(5)
print(b.get_energy(), b.get_respect())
''', '''
b = Batyr(0, 0)
b.tire(250)
print(b.get_energy(), b.can_play())
b.rest(500)
print(b.get_energy())
''', '''
b = Batyr(0, 0)
b.tire(40)
b.rest(15)
print(b.get_energy())
print(hasattr(b, "_Batyr__energy"), hasattr(b, "_Batyr__respect"), hasattr(b, "energy"), hasattr(b, "respect"))
''', '''
print(issubclass(Batyr, Entity), issubclass(SteppeGame, Game))
g = SteppeGame()
print(isinstance(g.batyr, Batyr), g.batyr in g.entities)
print(g.batyr.x, g.batyr.y, g.width, g.height, g.title)
g.update(0.016)
g.draw()
print("frame ok")
'''],
# ---------- уровень 2 ----------
['''
print(issubclass(Asyk, Gift), issubclass(Dastarkhan, Gift), issubclass(Aksakal, Gift), issubclass(Stone, Gift), issubclass(Gift, Entity))
b = Batyr(0, 0)
for it in [Asyk(0, 0), Asyk(0, 0, 25), Stone(0, 0), Dastarkhan(0, 0), Stone(0, 0), Aksakal(0, 0)]:
    b.meet(it)
    print(b.get_energy(), b.get_respect(), it.alive)
''', '''
b = Batyr(0, 0)
Gift(0, 0, "asyk").on_meet(b)
print(b.get_energy(), b.get_respect())
b.tire(90)
Dastarkhan(0, 0).on_meet(b)
Aksakal(0, 0).on_meet(b)
Stone(0, 0).on_meet(b)
print(b.get_energy(), b.get_respect())
''', '''
g = SteppeGame()
kinds = {}
for e in g.entities:
    if isinstance(e, Gift):
        kinds[type(e).__name__] = kinds.get(type(e).__name__, 0) + 1
print(kinds.get("Asyk", 0) >= 3, kinds.get("Dastarkhan", 0) >= 1, kinds.get("Aksakal", 0) >= 1, kinds.get("Stone", 0) >= 1)
''', '''
g = SteppeGame()
g.entities = [g.batyr]
a = Asyk(g.batyr.x, g.batyr.y, 7)
far = Aksakal(g.batyr.x + 300, g.batyr.y)
g.add(a)
g.add(far)
g.update(0.016)
print(g.batyr.get_respect(), a.alive, far.alive)
''', '''
g = SteppeGame()
print(g.asyks_left() >= 3, g.state)
for e in list(g.entities):
    if isinstance(e, Asyk):
        g.batyr.meet(e)
if "Rival" in globals():
    Rival.count = 0
g.batyr.add_respect(100)
g.update(0.016)
print(g.asyks_left(), g.state)
x = g.batyr.x
g.update(0.016)
print(g.batyr.x == x)
g.draw()
print("frame ok")
'''],
# ---------- уровень 3 ----------
['''
print(issubclass(Rider, Rival), issubclass(Palvan, Rival), issubclass(Rival, Entity))
Rival.count = 0
a = Rider(0, 0)
b = Palvan(0, 0)
print(Rival.count, a.get_skill(), a.get_strength(), b.get_skill(), b.get_strength())
''', '''
Rival.count = 0
r = Rider(0, 0)
b = Batyr(0, 0)
b.compete(r)
print(r.get_skill(), r.alive, Rival.count)
b.compete(r)
print(r.alive, Rival.count)
r.lose_round(100)
print(Rival.count)
''', '''
b = Batyr(0, 0)
p = Palvan(0, 0)
p.challenge(b)
print(b.get_energy())
b.tire(45)
p.challenge(b)
print(b.get_energy())
Rider(0, 0).challenge(b)
print(b.get_energy())
''', '''
Rival.count = 0
g = SteppeGame()
riders = len([e for e in g.entities if isinstance(e, Rider)])
palvans = len([e for e in g.entities if isinstance(e, Palvan)])
print(riders >= 2, palvans >= 1, Rival.count == riders + palvans)
p = Palvan(0, 0)
print(hasattr(p, "_Rival__skill"), hasattr(p, "_Rival__strength"), hasattr(p, "skill"), hasattr(p, "strength"))
''', '''
Rival.count = 0
g = SteppeGame()
for e in list(g.entities):
    if isinstance(e, Gift):
        g.batyr.meet(e)
g.batyr.add_respect(100)
g.update(0.016)
print(g.asyks_left(), g.state)
for e in list(g.entities):
    if isinstance(e, Rival):
        e.lose_round(1000)
g.update(0.016)
print(Rival.count, g.state)
'''],
# ---------- уровень 4 ----------
['''
g = SteppeGame()
g.check_state()
print(g.state)
g.batyr.tire(1000)
g.check_state()
print(g.state)
''', '''
g = SteppeGame()
for e in g.entities:
    if isinstance(e, Rival):
        e.lose_round(1000)
g.batyr.add_respect(29)
g.check_state()
print(Rival.count, g.state)
g.batyr.add_respect(1)
g.check_state()
print(g.state)
''', '''
g = SteppeGame()
g.batyr.tire(1000)
g.check_state()
g.restart()
print(g.state, g.batyr.get_energy(), g.batyr.get_respect())
n = len([e for e in g.entities if isinstance(e, Rival) and e.alive])
print(Rival.count == n, n >= 3)
''', '''
g = SteppeGame()
g.entities = [g.batyr]
Rival.count = 0
p = Palvan(g.batyr.x, g.batyr.y)
p.update = lambda game, dt: None
g.add(p)
for i in range(30):
    g.update(0.05)
e = g.batyr.get_energy()
print(80 <= e < 100, p.alive)
print(g.tilemap is not None)
g.draw()
print("frame ok")
'''],
]

def run_test(ref, d):
    src = "__name__ = 'solution'\n" + ref + "\n\n__name__ = '__main__'\n" + d
    engine.Game.run = lambda self: None
    buf = io.StringIO()
    try:
        with contextlib.redirect_stdout(buf):
            exec(compile(src, 'game.py', 'exec'), {'__name__': 'solution'})
    except Exception as e:
        return None
    return buf.getvalue().rstrip()

out = []
for k, (lv, tests) in enumerate(zip(LEVELS, TESTS)):
    rows = []
    for d in tests:
        d = d.strip() + '\n'
        rows.append({'input': '', 'output': run_test(REFS[k], d), 'visible': False, 'code': d})
    assert all(r['output'] is not None for r in rows), lv['title']
    assert sum(h['cost'] for h in lv['hints']) < lv['points']
    out.append({'kind': 'game', 'lang': 'python', 'title': lv['title'], 'text': lv['text'].strip(), 'points': lv['points'],
                'starter': '', 'reference': REFS[k], 'tests': rows, 'hints': lv['hints'], 'game': {'require': [], 'gallery': False}})
# Каждый следующий эталон проходит тесты прошлых уровней, а эталон уровня — не проходит тесты следующего.
for k in range(4):
    for j in range(4):
        got = [run_test(REFS[k], r['code']) for r in out[j]['tests']]
        ok = sum(g == r['output'] for g, r in zip(got, out[j]['tests']))
        if j <= k:
            assert ok == len(got), ('ref', k + 1, 'level', j + 1, got)
        elif j == k + 1:
            assert ok < len(got), ('ref', k + 1, 'passes next level', j + 1)
js_out = ("// Готовые проекты хакатона: одна тема, уровни от лёгкого к сложному, только ООП + интерфейс игры.\n"
          "// Сгенерировано tools/hackathon-steppe.py (ожидаемый вывод посчитан по эталону). Тексты на английском.\n"
          "const HACKATHON_PROJECTS = { steppe: " + json.dumps({'title': 'Steppe Games', 'brief': BRIEF.strip(), 'tasks': out},
                                                               ensure_ascii=False, indent=1) + " };\n")
open(sys.argv[1], 'w').write(js_out)
for lv in out:
    print(lv['title'], [x['output'] for x in lv['tests']])
