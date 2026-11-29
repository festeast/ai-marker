# Готовый проект хакатона «Dungeon Hero»: одна тема, 4 уровня от лёгкого к сложному.
# Ученик строит одну игру (интерфейс на движке public/game-engine.py) и с каждым уровнем
# добавляет классы. Скрытые тесты вызывают классы ученика и сравнивают напечатанное.
# Ожидаемый вывод считается здесь по эталонному решению (движок запускается с заглушкой браузера).
# Запуск: python3 tools/hackathon-dungeon.py public/hackathon-projects.js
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

BRIEF = """Dungeon Hero — a small dungeon game built with classes.

The player walks a hero through a dungeon, collects coins, drinks potions, avoids traps and fights monsters. The game is won when every monster is defeated and the hero has at least 30 gold. The game is lost when the hero's HP reaches 0.

You build ONE program step by step: each level adds new classes to the same game. Start every level from your code of the previous level (button "Continue from level …").

What must be true about the product:
• It is a real game window (640 × 360) that you can play with the keyboard.
• Everything is built with your own classes: the hero, items and monsters are objects. Data inside objects is private (two underscores) and is read through methods.
• The screen shows the hero's HP and gold all the time, and a clear message when the game is won or lost.
• Use the sprites from the panel on the right (hero, coin, potion, trap, slime, skeleton, wall, floor, heart …).
• Hidden tests create your objects and call your methods, so use exactly the class and method names from each level. At the end of your file write  DungeonGame().run()  — the tests do not start the game loop.
"""

RULES = """
Names must be exactly as written. Hidden tests create your objects, call the methods and compare what is printed. Do not print anything outside the methods. Your file ends with:  DungeonGame().run()
"""

LEVELS = [
dict(title='Level 1 (easy). The hero and the game window', points=100, text="""
Start the project: a game window with a hero you can move.

1. class Hero(Entity)
   • Hero(x, y) — a 32×32 entity with the sprite "hero".
   • Private attributes: __hp = 100 (maximum 100) and __gold = 0.
   • get_hp(), get_gold()
   • take_damage(n) — lowers HP by n, never below 0.
   • heal(n) — raises HP by n, never above 100.
   • add_gold(n) — adds n gold.
   • is_alive() — True while HP > 0.
   • update(game, dt) — arrow keys move the hero (speed 150 pixels per second); the hero cannot leave the window.

2. class DungeonGame(Game)
   • DungeonGame() — a 640×360 window titled "Dungeon Hero".
   • self.hero — the Hero at (100, 160), added to the game with self.add(...).
   • draw_ui(screen) — shows  HP: <hp>   Gold: <gold>  in the top-left corner.

Why OOP: the hero's HP must be protected — nobody outside the class may set it directly.
""" + RULES),
dict(title='Level 2 (medium). Items: inheritance and polymorphism', points=150, text="""
Add things the hero can pick up. Keep everything from level 1.

1. class Item(Entity) — the parent of all items.
   • Item(x, y, image) — a 24×24 entity.
   • on_pick(hero) — what happens when the hero touches the item. In Item it does nothing.

2. Three children of Item. Each one overrides on_pick:
   • Coin(x, y, value=10) — sprite "coin"; gives the hero value gold.
   • Potion(x, y) — sprite "potion"; heals the hero by 30.
   • Trap(x, y) — sprite "trap"; deals 20 damage.

3. Hero.pick(item) — calls item.on_pick(self) and removes the item from the game (item.kill()).

4. DungeonGame
   • creates at least 3 coins, 1 potion and 1 trap at different places on the map;
   • in update(dt): first super().update(dt) (moves everything), then for every Item that collides with the hero call self.hero.pick(item). The hero must not check what kind of item it is — that is polymorphism.

Why OOP: a new item type must be added by writing a new class, without changing Hero.
""" + RULES),
dict(title='Level 3 (harder). Monsters and a static counter', points=200, text="""
Add monsters. Keep everything from levels 1–2.

1. class Enemy(Entity) — the parent of all monsters.
   • Enemy(x, y, hp, power, image) — a 32×32 entity with private __hp and __power.
   • A static (class) variable count = how many monsters are alive now. Creating a monster adds 1.
   • get_hp(), get_power()
   • hit(n) — lowers HP by n. When HP reaches 0 or less the monster dies: kill() and Enemy.count goes down by 1 (only once, even if it is hit again).
   • attack(hero) — the monster hurts the hero: hero.take_damage(self.get_power()).

2. Two children:
   • Slime(x, y) — hp 30, power 5, sprite "slime".
   • Skeleton(x, y) — hp 50, power 10, sprite "skeleton". Its attack is different: when the hero has less than 50 HP it deals double damage.

3. Hero
   • private __power = 15 and get_power();
   • attack(enemy) — enemy.hit(self.get_power()).

4. DungeonGame creates at least 2 slimes and 1 skeleton. Monsters move slowly (any way you like).

Why OOP: the game keeps one shared number of alive monsters (static), and each monster type attacks in its own way (overriding).
""" + RULES),
dict(title='Level 4 (hard). The full game: rules, win and lose', points=250, text="""
Turn it into a complete game. Keep everything from levels 1–3.

1. Fighting
   • Space: the hero attacks every monster that touches him (hero.attack(enemy)).
   • A monster that touches the hero attacks him at most once per second. Each monster keeps its own private cooldown timer.

2. DungeonGame.check_state() — sets self.state:
   • "lose" when the hero is not alive;
   • "win" when Enemy.count == 0 and the hero has at least 30 gold;
   • otherwise it stays "play".
   Call check_state() at the end of every update(dt). When the state becomes "win", call self.report_score(gold + hp) once.

3. The screen
   • When the state is "win" show  YOU WIN , when it is "lose" show  GAME OVER  in the middle of the screen.
   • Use a TileMap with walls and floor; the hero cannot walk through walls.

4. DungeonGame.restart() — starts a new game: a new hero, new items and monsters (Enemy.count is correct again), state "play". Enter calls restart() after a win or a loss.

Why OOP: the game rules live in one class, and every object takes care of its own data.
""" + RULES),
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


class Hero(Entity):
    def __init__(self, x, y):
        super().__init__(x, y, 32, 32, image="hero")
        self.__hp = 100
        self.__gold = 0
        self.__power = 15

    def get_hp(self):
        return self.__hp

    def get_gold(self):
        return self.__gold

    def get_power(self):
        return self.__power

    def take_damage(self, n):
        self.__hp = max(0, self.__hp - n)

    def heal(self, n):
        self.__hp = min(100, self.__hp + n)

    def add_gold(self, n):
        self.__gold = self.__gold + n

    def is_alive(self):
        return self.__hp > 0

    def pick(self, item):
        item.on_pick(self)
        item.kill()

    def attack(self, enemy):
        enemy.hit(self.get_power())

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


class Item(Entity):
    def __init__(self, x, y, image):
        super().__init__(x, y, 24, 24, image=image)

    def on_pick(self, hero):
        pass


class Coin(Item):
    def __init__(self, x, y, value=10):
        super().__init__(x, y, "coin")
        self.__value = value

    def on_pick(self, hero):
        hero.add_gold(self.__value)


class Potion(Item):
    def __init__(self, x, y):
        super().__init__(x, y, "potion")

    def on_pick(self, hero):
        hero.heal(30)


class Trap(Item):
    def __init__(self, x, y):
        super().__init__(x, y, "trap")

    def on_pick(self, hero):
        hero.take_damage(20)


class Enemy(Entity):
    count = 0

    def __init__(self, x, y, hp, power, image):
        super().__init__(x, y, 32, 32, image=image)
        self.__hp = hp
        self.__power = power
        self.__cooldown = 0
        self.__dir = 1
        Enemy.count = Enemy.count + 1

    def get_hp(self):
        return self.__hp

    def get_power(self):
        return self.__power

    def hit(self, n):
        if not self.alive:
            return
        self.__hp = self.__hp - n
        if self.__hp <= 0:
            self.kill()
            Enemy.count = Enemy.count - 1

    def attack(self, hero):
        hero.take_damage(self.get_power())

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


class Slime(Enemy):
    def __init__(self, x, y):
        super().__init__(x, y, 30, 5, "slime")


class Skeleton(Enemy):
    def __init__(self, x, y):
        super().__init__(x, y, 50, 10, "skeleton")

    def attack(self, hero):
        if hero.get_hp() < 50:
            hero.take_damage(self.get_power() * 2)
        else:
            hero.take_damage(self.get_power())


class DungeonGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Dungeon Hero")
        self.restart()

    def restart(self):
        Enemy.count = 0
        self.entities = []
        self.state = "play"
        self.scored = False
        self.tilemap = TileMap(LEVEL, 32, {"#": "wall", ".": "floor"})
        self.hero = self.add(Hero(100, 160))
        for x, y in [(200, 50), (420, 50), (300, 250), (560, 220)]:
            self.add(Coin(x, y))
        self.add(Potion(70, 260))
        self.add(Trap(330, 100))
        self.add(Slime(220, 230))
        self.add(Slime(450, 120))
        self.add(Skeleton(400, 250))

    def update(self, dt):
        if self.state != "play":
            if self.pressed("enter"):
                self.restart()
            return
        super().update(dt)
        for e in list(self.entities):
            if isinstance(e, Item) and e.alive and e.collides(self.hero):
                self.hero.pick(e)
            if isinstance(e, Enemy) and e.alive and e.collides(self.hero):
                if self.pressed("space"):
                    self.hero.attack(e)
                if e.alive and e.ready(dt):
                    e.attack(self.hero)
        self.entities = [e for e in self.entities if e.alive]
        self.check_state()

    def check_state(self):
        if not self.hero.is_alive():
            self.state = "lose"
        elif Enemy.count == 0 and self.hero.get_gold() >= 30:
            self.state = "win"
            if not self.scored:
                self.scored = True
                self.report_score(self.hero.get_gold() + self.hero.get_hp())

    def draw_ui(self, screen):
        screen.image("heart", 8, 8, 16, 16)
        screen.text("HP: " + str(self.hero.get_hp()) + "   Gold: " + str(self.hero.get_gold()), 30, 8, 16)
        if self.state == "win":
            screen.text("YOU WIN", 320, 160, 40, "#ffd166", "center")
        if self.state == "lose":
            screen.text("GAME OVER", 320, 160, 40, "#ef233c", "center")


DungeonGame().run()
'''

TESTS = [
# ---------- уровень 1 ----------
['''
h = Hero(10, 20)
print(h.get_hp(), h.get_gold(), h.is_alive())
h.take_damage(30)
h.add_gold(5)
print(h.get_hp(), h.get_gold())
''', '''
h = Hero(0, 0)
h.take_damage(250)
print(h.get_hp(), h.is_alive())
h.heal(500)
print(h.get_hp())
''', '''
h = Hero(0, 0)
h.take_damage(40)
h.heal(15)
print(h.get_hp())
print(hasattr(h, "_Hero__hp"), hasattr(h, "_Hero__gold"), hasattr(h, "hp"), hasattr(h, "gold"))
''', '''
print(issubclass(Hero, Entity), issubclass(DungeonGame, Game))
g = DungeonGame()
print(isinstance(g.hero, Hero), g.hero in g.entities)
print(g.hero.x, g.hero.y, g.width, g.height)
g.update(0.016)
g.draw()
print("frame ok")
'''],
# ---------- уровень 2 ----------
['''
print(issubclass(Coin, Item), issubclass(Potion, Item), issubclass(Trap, Item), issubclass(Item, Entity))
h = Hero(0, 0)
for it in [Coin(0, 0), Coin(0, 0, 25), Trap(0, 0), Potion(0, 0)]:
    h.pick(it)
    print(h.get_hp(), h.get_gold(), it.alive)
''', '''
h = Hero(0, 0)
Item(0, 0, "coin").on_pick(h)
print(h.get_hp(), h.get_gold())
h.take_damage(90)
Potion(0, 0).on_pick(h)
Potion(0, 0).on_pick(h)
Trap(0, 0).on_pick(h)
print(h.get_hp())
''', '''
g = DungeonGame()
kinds = {}
for e in g.entities:
    if isinstance(e, Item):
        kinds[type(e).__name__] = kinds.get(type(e).__name__, 0) + 1
print(kinds.get("Coin", 0) >= 3, kinds.get("Potion", 0) >= 1, kinds.get("Trap", 0) >= 1)
''', '''
g = DungeonGame()
g.entities = [g.hero]
c = Coin(g.hero.x, g.hero.y, 7)
far = Coin(g.hero.x + 300, g.hero.y)
g.add(c)
g.add(far)
g.update(0.016)
print(g.hero.get_gold(), c.alive, far.alive)
'''],
# ---------- уровень 3 ----------
['''
print(issubclass(Slime, Enemy), issubclass(Skeleton, Enemy), issubclass(Enemy, Entity))
Enemy.count = 0
a = Slime(0, 0)
b = Skeleton(0, 0)
print(Enemy.count, a.get_hp(), a.get_power(), b.get_hp(), b.get_power())
''', '''
Enemy.count = 0
s = Slime(0, 0)
h = Hero(0, 0)
h.attack(s)
print(s.get_hp(), s.alive, Enemy.count)
h.attack(s)
print(s.alive, Enemy.count)
s.hit(100)
print(Enemy.count)
''', '''
h = Hero(0, 0)
k = Skeleton(0, 0)
k.attack(h)
print(h.get_hp())
h.take_damage(45)
k.attack(h)
print(h.get_hp())
Slime(0, 0).attack(h)
print(h.get_hp())
''', '''
Enemy.count = 0
g = DungeonGame()
slimes = len([e for e in g.entities if isinstance(e, Slime)])
skel = len([e for e in g.entities if isinstance(e, Skeleton)])
print(slimes >= 2, skel >= 1, Enemy.count == slimes + skel)
s = Slime(0, 0)
print(hasattr(s, "_Enemy__hp"), hasattr(s, "_Enemy__power"), hasattr(s, "hp"), hasattr(s, "power"))
'''],
# ---------- уровень 4 ----------
['''
g = DungeonGame()
g.check_state()
print(g.state)
g.hero.take_damage(1000)
g.check_state()
print(g.state)
''', '''
g = DungeonGame()
for e in g.entities:
    if isinstance(e, Enemy):
        e.hit(1000)
g.hero.add_gold(29)
g.check_state()
print(Enemy.count, g.state)
g.hero.add_gold(1)
g.check_state()
print(g.state)
''', '''
g = DungeonGame()
g.hero.take_damage(1000)
g.check_state()
g.restart()
print(g.state, g.hero.get_hp(), g.hero.get_gold())
n = len([e for e in g.entities if isinstance(e, Enemy) and e.alive])
print(Enemy.count == n, n >= 3)
''', '''
g = DungeonGame()
g.entities = [g.hero]
Enemy.count = 0
k = Skeleton(g.hero.x, g.hero.y)
k.update = lambda game, dt: None
g.add(k)
for i in range(30):
    g.update(0.05)
hp = g.hero.get_hp()
print(80 <= hp < 100, k.alive)
print(g.tilemap is not None)
g.draw()
print("frame ok")
'''],
]

out = []
for lv, tests in zip(LEVELS, TESTS):
    rows = []
    for d in tests:
        d = d.strip() + '\n'
        src = "__name__ = 'solution'\n" + REFERENCE + "\n\n__name__ = '__main__'\n" + d
        engine.Game.run = lambda self: None
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            exec(compile(src, 'game.py', 'exec'), {'__name__': 'solution'})
        rows.append({'input': '', 'output': buf.getvalue().rstrip(), 'visible': False, 'code': d})
    out.append({'kind': 'game', 'lang': 'python', 'title': lv['title'], 'text': lv['text'].strip(), 'points': lv['points'],
                'starter': '', 'reference': REFERENCE, 'tests': rows, 'game': {'require': [], 'gallery': False}})
js_out = ("// Готовые проекты хакатона: одна тема, уровни от лёгкого к сложному, только ООП + интерфейс игры.\n"
          "// Сгенерировано tools/hackathon-dungeon.py (ожидаемый вывод посчитан по эталону). Тексты на английском.\n"
          "const HACKATHON_PROJECTS = { dungeon: " + json.dumps({'title': 'Dungeon Hero', 'brief': BRIEF.strip(), 'tasks': out},
                                                               ensure_ascii=False, indent=1) + " };\n")
open(sys.argv[1], 'w').write(js_out)
for lv in out:
    print(lv['title'], [x['output'] for x in lv['tests']])
