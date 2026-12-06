from engine import *

MAP = """
####################
#h.......c.........#
#..####.....####.c.#
#..#c.....s.....#..#
#..#..###..###..#..#
#.....#p....c#.....#
#..#..###..###..#..#
#..#c....g......#.t#
#..####.....####...#
#c..............c..#
####################
"""


class Hero(Entity):
    def __init__(self, x, y):
        super().__init__(x, y, 28, 28, image="hero")
        self.__health = 100
        self.__score = 0

    def get_health(self):
        return self.__health

    def get_score(self):
        return self.__score

    def hurt(self, n):
        self.__health = max(0, self.__health - n)

    def heal(self, n):
        self.__health = min(100, self.__health + n)

    def add_score(self, n):
        self.__score = self.__score + n

    def is_alive(self):
        return self.__health > 0

    def update(self, game, dt):
        speed = 150 * dt
        dx = 0
        dy = 0
        if game.key("left"):
            dx = -speed
        if game.key("right"):
            dx = speed
        if game.key("up"):
            dy = -speed
        if game.key("down"):
            dy = speed
        walls = game.tilemap
        if not walls.blocked(self.x + dx, self.y, self.w, self.h):
            self.x = self.x + dx               # try x first
        if not walls.blocked(self.x, self.y + dy, self.w, self.h):
            self.y = self.y + dy               # then y


class Item(Entity):
    def __init__(self, x, y, image):
        super().__init__(x, y, 24, 24, image=image)

    def on_pick(self, hero):
        pass                       # a plain item does nothing


class Coin(Item):
    def __init__(self, x, y):
        super().__init__(x, y, "coin")

    def on_pick(self, hero):
        hero.add_score(10)


class Potion(Item):
    def __init__(self, x, y):
        super().__init__(x, y, "potion")

    def on_pick(self, hero):
        hero.heal(25)


class Trap(Item):
    def __init__(self, x, y):
        super().__init__(x, y, "trap")

    def on_pick(self, hero):
        hero.hurt(20)


class Enemy(Entity):
    count = 0              # one for the class

    def __init__(self, x, y, image, hp, damage):
        super().__init__(x, y, 28, 28, image=image)
        self.__hp = hp
        self.__damage = damage
        self.__timer = 0       # cooldown (s)
        self.__dir = 1
        Enemy.count = Enemy.count + 1

    def get_hp(self):
        return self.__hp

    def hit(self, n):
        if not self.alive:
            return                           # already defeated
        self.__hp = self.__hp - n
        if self.__hp <= 0:
            self.kill()
            Enemy.count = Enemy.count - 1

    def try_attack(self, hero):
        if self.__timer == 0:
            hero.hurt(self.__damage)
            self.__timer = 1.0               # wait 1 second

    def update(self, game, dt):
        self.__timer = max(0, self.__timer - dt)
        self.walk(game, dt)

    def walk(self, game, dt):                # patrol left-right
        nx = self.x + 60 * dt * self.__dir
        if nx < 0 or nx > game.width - self.w or (
                game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h)):
            self.__dir = -self.__dir
        else:
            self.x = nx
        self.flip = self.__dir < 0


class Slime(Enemy):
    def __init__(self, x, y):
        super().__init__(x, y, "slime", 20, 5)


class Ghost(Enemy):
    def __init__(self, x, y):
        super().__init__(x, y, "ghost", 40, 10)

    def walk(self, game, dt):  # override: fly to hero
        hx, hy = game.hero.center()
        mx, my = self.center()
        dist = math.hypot(hx - mx, hy - my)
        if dist > 1:
            self.x = self.x + (hx - mx) / dist * 40 * dt
            self.y = self.y + (hy - my) / dist * 40 * dt


class TreasureGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Treasure Hunter")
        self.restart()

    def restart(self):
        Enemy.count = 0
        self.entities = []
        self.state = "play"
        self.scored = False
        self.tilemap = TileMap(MAP, 32, {"#": "wall", ".": "floor"})
        self.place()

    def place(self):
        m = self.tilemap
        kinds = {"c": Coin, "p": Potion, "t": Trap, "s": Slime, "g": Ghost}
        for ch in kinds:
            for x, y in m.find(ch):
                self.add(kinds[ch](x + 2, y + 2))
            m.replace(ch, ".")                 # floor under it
        x, y = m.find("h")[0]
        self.hero = self.add(Hero(x + 2, y + 2))
        m.replace("h", ".")

    def update(self, dt):
        if self.state != "play":
            if self.pressed("enter"):
                self.restart()
            return
        super().update(dt)
        for e in list(self.entities):
            if isinstance(e, Item) and e.collides(self.hero):
                e.on_pick(self.hero)
                e.kill()
            if isinstance(e, Enemy) and e.collides(self.hero):
                if self.pressed("space"):
                    e.hit(20)
                if e.alive:
                    e.try_attack(self.hero)
        self.check_state()

    def coins_left(self):
        coins = [e for e in self.entities if isinstance(e, Coin) and e.alive]
        return len(coins)

    def check_state(self):
        if not self.hero.is_alive():
            self.state = "lose"
        elif self.coins_left() == 0:
            self.state = "win"
            if not self.scored:
                self.scored = True
                self.report_score(self.hero.get_score())

    def draw_ui(self, screen):
        hp = self.hero.get_health()
        screen.rect(0, 0, 640, 30, "#0b1020")
        screen.rect(10, 8, 104, 16, "#333")
        screen.rect(12, 10, hp, 12, "#ef233c")
        screen.text("Score: " + str(self.hero.get_score()), 130, 7, 16, "#ffd166")
        screen.text("Coins left: " + str(self.coins_left()), 300, 7, 16, "white")
        if self.state != "play":
            screen.rect(140, 125, 360, 110, "#0b1020")
        if self.state == "win":
            screen.text("YOU WIN!", 320, 150, 40, "#ffd166", "center")
        if self.state == "lose":
            screen.text("GAME OVER", 320, 150, 40, "#ef233c", "center")
        if self.state != "play":
            screen.text("Enter = play again", 320, 200, 18, "white", "center")


TreasureGame().run()
