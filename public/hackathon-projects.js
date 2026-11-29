// Готовые проекты хакатона: одна тема, уровни от лёгкого к сложному, только ООП + интерфейс игры.
// Сгенерировано tools/hackathon-steppe.py (ожидаемый вывод посчитан по эталону). Тексты на английском.
const HACKATHON_PROJECTS = { steppe: {
 "title": "Steppe Games",
 "brief": "Steppe Games — Kazakh national games and values, built with classes.\n\nIt is Nauryz in the aul. A young batyr walks across the steppe between yurts, collects asyks, greets the aksakals (elders), is welcomed at the dastarkhan, and competes fairly with other players in national games: kazakh kuresi (wrestling) and kokpar (horse game).\n\nThe game shows our national values:\n• Respect for elders (Үлкенді сыйлау) — greeting an aksakal gives a blessing (bata) and respect.\n• Hospitality (Қонақжайлық) — the dastarkhan gives the guest energy.\n• Honesty and fair play (Адалдық) — a rival who loses a fair contest leaves the game with respect, and is counted only once.\n• Hard work and patience (Еңбекқорлық) — stones on the road tire you, but you keep going.\n• Unity (Бірлік) — the festival is won only when every contest is finished and the batyr is respected.\n\nThe game is won when every rival has lost a fair contest and the batyr has at least 30 respect. It is lost when the batyr has no energy left.\n\nYou build ONE program step by step: each level adds new classes to the same game. Start every level from your code of the previous level (button \"Continue from level …\").\n\nWhat must be true about the product:\n• A real game window (640 × 360) that you can play with the keyboard.\n• Everything is built with your own classes: the batyr, gifts and rivals are objects. Data inside objects is private (two underscores) and is read through methods.\n• The screen always shows the batyr's energy and respect, and a clear message when the game is won or lost.\n• Use the national sprites from the panel on the right: batyr, aksakal, asyk, dastarkhan, yurt, palvan, rider, stone, ornament, steppe.\n• Hidden tests create your objects and call your methods, so use exactly the class and method names from each level. End your file with  SteppeGame().run()  — the tests do not start the game loop.\n• Hints cost points: each opened hint lowers the maximum you can get for that level.",
 "tasks": [
  {
   "kind": "game",
   "lang": "python",
   "title": "Level 1 (easy). The batyr and the steppe",
   "text": "Start the project: a game window with a batyr you can move across the steppe.\n\n1. class Batyr(Entity)\n   • Batyr(x, y) — a 32×32 entity with the sprite \"batyr\".\n   • Private attributes: __energy = 100 (maximum 100) and __respect = 0.\n   • get_energy(), get_respect()\n   • tire(n) — lowers energy by n, never below 0.\n   • rest(n) — raises energy by n, never above 100.\n   • add_respect(n) — adds n respect.\n   • can_play() — True while energy > 0.\n   • update(game, dt) — arrow keys move the batyr (speed 150 pixels per second); he cannot leave the window.\n\n2. class SteppeGame(Game)\n   • SteppeGame() — a 640×360 window titled \"Steppe Games\".\n   • self.batyr — the Batyr at (100, 160), added to the game with self.add(...).\n   • draw_ui(screen) — shows  Energy: <energy>   Respect: <respect>  in the top-left corner.\n\nWhy OOP: the batyr's energy and respect are protected — nobody outside the class may change them directly. Respect is earned, not set.\n\nNames must be exactly as written. Hidden tests create your objects, call the methods and compare what is printed. Do not print anything outside the methods. Your file ends with:  SteppeGame().run()",
   "points": 100,
   "starter": "",
   "reference": "from engine import *\n\nLEVEL = \"\"\"\n####################\n#..................#\n#..####......####..#\n#..................#\n#......##..##......#\n#..................#\n#..####......####..#\n#..................#\n#..................#\n####################\n\"\"\"\n\n\nclass Batyr(Entity):\n    def __init__(self, x, y):\n        super().__init__(x, y, 32, 32, image=\"batyr\")\n        self.__energy = 100\n        self.__respect = 0\n        self.__power = 15\n\n    def get_energy(self):\n        return self.__energy\n\n    def get_respect(self):\n        return self.__respect\n\n    def get_power(self):\n        return self.__power\n\n    def tire(self, n):\n        self.__energy = max(0, self.__energy - n)\n\n    def rest(self, n):\n        self.__energy = min(100, self.__energy + n)\n\n    def add_respect(self, n):\n        self.__respect = self.__respect + n\n\n    def can_play(self):\n        return self.__energy > 0\n\n    def meet(self, gift):\n        gift.on_meet(self)\n        gift.kill()\n\n    def compete(self, rival):\n        rival.lose_round(self.get_power())\n\n    def update(self, game, dt):\n        speed = 150 * dt\n        dx = dy = 0\n        if game.key(\"left\"):\n            dx = -speed\n        if game.key(\"right\"):\n            dx = speed\n        if game.key(\"up\"):\n            dy = -speed\n        if game.key(\"down\"):\n            dy = speed\n        if dx < 0:\n            self.flip = True\n        if dx > 0:\n            self.flip = False\n        wall = game.tilemap\n        if wall is None or not wall.blocked(self.x + dx, self.y, self.w, self.h):\n            self.x = self.x + dx\n        if wall is None or not wall.blocked(self.x, self.y + dy, self.w, self.h):\n            self.y = self.y + dy\n        self.x = max(0, min(game.width - self.w, self.x))\n        self.y = max(0, min(game.height - self.h, self.y))\n\n\nclass Gift(Entity):\n    def __init__(self, x, y, image):\n        super().__init__(x, y, 24, 24, image=image)\n\n    def on_meet(self, batyr):\n        pass\n\n\nclass Asyk(Gift):\n    def __init__(self, x, y, value=10):\n        super().__init__(x, y, \"asyk\")\n        self.__value = value\n\n    def on_meet(self, batyr):\n        batyr.add_respect(self.__value)\n\n\nclass Dastarkhan(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"dastarkhan\")\n\n    def on_meet(self, batyr):\n        batyr.rest(30)\n\n\nclass Aksakal(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"aksakal\")\n\n    def on_meet(self, batyr):\n        batyr.add_respect(20)\n        batyr.rest(10)\n\n\nclass Stone(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"stone\")\n\n    def on_meet(self, batyr):\n        batyr.tire(20)\n\n\nclass Rival(Entity):\n    count = 0\n\n    def __init__(self, x, y, skill, strength, image):\n        super().__init__(x, y, 32, 32, image=image)\n        self.__skill = skill\n        self.__strength = strength\n        self.__cooldown = 0\n        self.__dir = 1\n        Rival.count = Rival.count + 1\n\n    def get_skill(self):\n        return self.__skill\n\n    def get_strength(self):\n        return self.__strength\n\n    def lose_round(self, n):\n        if not self.alive:\n            return\n        self.__skill = self.__skill - n\n        if self.__skill <= 0:\n            self.kill()\n            Rival.count = Rival.count - 1\n\n    def challenge(self, batyr):\n        batyr.tire(self.get_strength())\n\n    def ready(self, dt):\n        self.__cooldown = max(0, self.__cooldown - dt)\n        if self.__cooldown == 0:\n            self.__cooldown = 1.0\n            return True\n        return False\n\n    def update(self, game, dt):\n        nx = self.x + 40 * dt * self.__dir\n        if game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h):\n            self.__dir = -self.__dir\n        else:\n            self.x = nx\n        self.flip = self.__dir < 0\n\n\nclass Rider(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 30, 5, \"rider\")\n\n\nclass Palvan(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 50, 10, \"palvan\")\n\n    def challenge(self, batyr):\n        if batyr.get_energy() < 50:\n            batyr.tire(self.get_strength() * 2)\n        else:\n            batyr.tire(self.get_strength())\n\n\nclass SteppeGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Steppe Games\")\n        self.restart()\n\n    def restart(self):\n        Rival.count = 0\n        self.entities = []\n        self.state = \"play\"\n        self.scored = False\n        self.tilemap = TileMap(LEVEL, 32, {\"#\": \"ornament\", \".\": \"steppe\"})\n        self.yurts = [(40, 40), (560, 40), (300, 70)]\n        self.batyr = self.add(Batyr(100, 160))\n        for x, y in [(200, 50), (420, 50), (300, 250), (560, 220)]:\n            self.add(Asyk(x, y))\n        self.add(Dastarkhan(70, 260))\n        self.add(Aksakal(500, 280))\n        self.add(Stone(330, 110))\n        self.add(Rider(220, 230))\n        self.add(Rider(450, 120))\n        self.add(Palvan(400, 250))\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        super().update(dt)\n        for e in list(self.entities):\n            if isinstance(e, Gift) and e.alive and e.collides(self.batyr):\n                self.batyr.meet(e)\n            if isinstance(e, Rival) and e.alive and e.collides(self.batyr):\n                if self.pressed(\"space\"):\n                    self.batyr.compete(e)\n                if e.alive and e.ready(dt):\n                    e.challenge(self.batyr)\n        self.entities = [e for e in self.entities if e.alive]\n        self.check_state()\n\n    def check_state(self):\n        if not self.batyr.can_play():\n            self.state = \"lose\"\n        elif Rival.count == 0 and self.batyr.get_respect() >= 30:\n            self.state = \"win\"\n            if not self.scored:\n                self.scored = True\n                self.report_score(self.batyr.get_respect() + self.batyr.get_energy())\n\n    def draw_ui(self, screen):\n        for x, y in self.yurts:\n            screen.image(\"yurt\", x, y, 28, 28)\n        screen.rect(0, 0, 330, 30, \"#1d3557\")\n        screen.text(\"Energy: \" + str(self.batyr.get_energy()) + \"   Respect: \" + str(self.batyr.get_respect()), 10, 8, 16, \"#ffd166\")\n        if self.state == \"win\":\n            screen.text(\"ЖЕҢІС! YOU WIN\", 320, 160, 40, \"#ffd166\", \"center\")\n        if self.state == \"lose\":\n            screen.text(\"GAME OVER\", 320, 160, 40, \"#ef233c\", \"center\")\n\n\nSteppeGame().run()\n",
   "tests": [
    {
     "input": "",
     "output": "100 0 True\n70 5",
     "visible": false,
     "code": "b = Batyr(10, 20)\nprint(b.get_energy(), b.get_respect(), b.can_play())\nb.tire(30)\nb.add_respect(5)\nprint(b.get_energy(), b.get_respect())\n"
    },
    {
     "input": "",
     "output": "0 False\n100",
     "visible": false,
     "code": "b = Batyr(0, 0)\nb.tire(250)\nprint(b.get_energy(), b.can_play())\nb.rest(500)\nprint(b.get_energy())\n"
    },
    {
     "input": "",
     "output": "75\nTrue True False False",
     "visible": false,
     "code": "b = Batyr(0, 0)\nb.tire(40)\nb.rest(15)\nprint(b.get_energy())\nprint(hasattr(b, \"_Batyr__energy\"), hasattr(b, \"_Batyr__respect\"), hasattr(b, \"energy\"), hasattr(b, \"respect\"))\n"
    },
    {
     "input": "",
     "output": "True True\nTrue True\n100 160 640 360 Steppe Games\nframe ok",
     "visible": false,
     "code": "print(issubclass(Batyr, Entity), issubclass(SteppeGame, Game))\ng = SteppeGame()\nprint(isinstance(g.batyr, Batyr), g.batyr in g.entities)\nprint(g.batyr.x, g.batyr.y, g.width, g.height, g.title)\ng.update(0.016)\ng.draw()\nprint(\"frame ok\")\n"
    }
   ],
   "hints": [
    {
     "title": "Game loop",
     "cost": 10,
     "text": "# The engine runs the game loop for you: about 60 times a second it calls\n# game.update(dt) and then game.draw(). Game.update moves every entity\n# by calling entity.update(game, dt). You only override the methods:\n\nclass SteppeGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Steppe Games\")\n        self.batyr = self.add(Batyr(100, 160))\n\n    def draw_ui(self, screen):\n        ...   # draw the text here\n\nSteppeGame().run()"
    },
    {
     "title": "Moving with the keys",
     "cost": 20,
     "text": "def update(self, game, dt):\n    speed = 150 * dt\n    if game.key(\"left\"):\n        self.x = self.x - speed\n    # right, up, down the same way\n    # keep inside the window:\n    self.x = max(0, min(game.width - self.w, self.x))"
    },
    {
     "title": "Private data with limits",
     "cost": 30,
     "text": "class Batyr(Entity):\n    def __init__(self, x, y):\n        super().__init__(x, y, 32, 32, image=\"batyr\")\n        self.__energy = 100\n\n    def get_energy(self):\n        return self.__energy\n\n    def tire(self, n):\n        self.__energy = max(0, self.__energy - n)"
    }
   ],
   "game": {
    "require": [],
    "gallery": false
   }
  },
  {
   "kind": "game",
   "lang": "python",
   "title": "Level 2 (medium). Gifts of the aul: inheritance and polymorphism",
   "text": "Add things the batyr meets on the steppe. Keep everything from level 1.\n\n1. class Gift(Entity) — the parent of everything the batyr can meet.\n   • Gift(x, y, image) — a 24×24 entity.\n   • on_meet(batyr) — what happens when the batyr meets it. In Gift it does nothing.\n\n2. Four children of Gift. Each one overrides on_meet:\n   • Asyk(x, y, value=10) — sprite \"asyk\"; the batyr gets value respect (a skilled asyk player is respected).\n   • Dastarkhan(x, y) — sprite \"dastarkhan\"; hospitality: the batyr rests by 30.\n   • Aksakal(x, y) — sprite \"aksakal\"; respect for elders: greeting the elder gives a blessing — 20 respect and rest by 10.\n   • Stone(x, y) — sprite \"stone\"; a hard road: tires the batyr by 20.\n\n3. Batyr.meet(gift) — calls gift.on_meet(self) and removes the gift from the game (gift.kill()).\n\n4. SteppeGame\n   • places at least 3 asyks, 1 dastarkhan, 1 aksakal and 1 stone at different places;\n   • in update(dt): first super().update(dt) (moves everything), then for every Gift that collides with the batyr call self.batyr.meet(gift). The batyr must not check what kind of gift it is — that is polymorphism.\n\nWhy OOP: a new tradition or gift is added by writing a new class, without changing Batyr.\n\nNames must be exactly as written. Hidden tests create your objects, call the methods and compare what is printed. Do not print anything outside the methods. Your file ends with:  SteppeGame().run()",
   "points": 150,
   "starter": "",
   "reference": "from engine import *\n\nLEVEL = \"\"\"\n####################\n#..................#\n#..####......####..#\n#..................#\n#......##..##......#\n#..................#\n#..####......####..#\n#..................#\n#..................#\n####################\n\"\"\"\n\n\nclass Batyr(Entity):\n    def __init__(self, x, y):\n        super().__init__(x, y, 32, 32, image=\"batyr\")\n        self.__energy = 100\n        self.__respect = 0\n        self.__power = 15\n\n    def get_energy(self):\n        return self.__energy\n\n    def get_respect(self):\n        return self.__respect\n\n    def get_power(self):\n        return self.__power\n\n    def tire(self, n):\n        self.__energy = max(0, self.__energy - n)\n\n    def rest(self, n):\n        self.__energy = min(100, self.__energy + n)\n\n    def add_respect(self, n):\n        self.__respect = self.__respect + n\n\n    def can_play(self):\n        return self.__energy > 0\n\n    def meet(self, gift):\n        gift.on_meet(self)\n        gift.kill()\n\n    def compete(self, rival):\n        rival.lose_round(self.get_power())\n\n    def update(self, game, dt):\n        speed = 150 * dt\n        dx = dy = 0\n        if game.key(\"left\"):\n            dx = -speed\n        if game.key(\"right\"):\n            dx = speed\n        if game.key(\"up\"):\n            dy = -speed\n        if game.key(\"down\"):\n            dy = speed\n        if dx < 0:\n            self.flip = True\n        if dx > 0:\n            self.flip = False\n        wall = game.tilemap\n        if wall is None or not wall.blocked(self.x + dx, self.y, self.w, self.h):\n            self.x = self.x + dx\n        if wall is None or not wall.blocked(self.x, self.y + dy, self.w, self.h):\n            self.y = self.y + dy\n        self.x = max(0, min(game.width - self.w, self.x))\n        self.y = max(0, min(game.height - self.h, self.y))\n\n\nclass Gift(Entity):\n    def __init__(self, x, y, image):\n        super().__init__(x, y, 24, 24, image=image)\n\n    def on_meet(self, batyr):\n        pass\n\n\nclass Asyk(Gift):\n    def __init__(self, x, y, value=10):\n        super().__init__(x, y, \"asyk\")\n        self.__value = value\n\n    def on_meet(self, batyr):\n        batyr.add_respect(self.__value)\n\n\nclass Dastarkhan(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"dastarkhan\")\n\n    def on_meet(self, batyr):\n        batyr.rest(30)\n\n\nclass Aksakal(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"aksakal\")\n\n    def on_meet(self, batyr):\n        batyr.add_respect(20)\n        batyr.rest(10)\n\n\nclass Stone(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"stone\")\n\n    def on_meet(self, batyr):\n        batyr.tire(20)\n\n\nclass Rival(Entity):\n    count = 0\n\n    def __init__(self, x, y, skill, strength, image):\n        super().__init__(x, y, 32, 32, image=image)\n        self.__skill = skill\n        self.__strength = strength\n        self.__cooldown = 0\n        self.__dir = 1\n        Rival.count = Rival.count + 1\n\n    def get_skill(self):\n        return self.__skill\n\n    def get_strength(self):\n        return self.__strength\n\n    def lose_round(self, n):\n        if not self.alive:\n            return\n        self.__skill = self.__skill - n\n        if self.__skill <= 0:\n            self.kill()\n            Rival.count = Rival.count - 1\n\n    def challenge(self, batyr):\n        batyr.tire(self.get_strength())\n\n    def ready(self, dt):\n        self.__cooldown = max(0, self.__cooldown - dt)\n        if self.__cooldown == 0:\n            self.__cooldown = 1.0\n            return True\n        return False\n\n    def update(self, game, dt):\n        nx = self.x + 40 * dt * self.__dir\n        if game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h):\n            self.__dir = -self.__dir\n        else:\n            self.x = nx\n        self.flip = self.__dir < 0\n\n\nclass Rider(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 30, 5, \"rider\")\n\n\nclass Palvan(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 50, 10, \"palvan\")\n\n    def challenge(self, batyr):\n        if batyr.get_energy() < 50:\n            batyr.tire(self.get_strength() * 2)\n        else:\n            batyr.tire(self.get_strength())\n\n\nclass SteppeGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Steppe Games\")\n        self.restart()\n\n    def restart(self):\n        Rival.count = 0\n        self.entities = []\n        self.state = \"play\"\n        self.scored = False\n        self.tilemap = TileMap(LEVEL, 32, {\"#\": \"ornament\", \".\": \"steppe\"})\n        self.yurts = [(40, 40), (560, 40), (300, 70)]\n        self.batyr = self.add(Batyr(100, 160))\n        for x, y in [(200, 50), (420, 50), (300, 250), (560, 220)]:\n            self.add(Asyk(x, y))\n        self.add(Dastarkhan(70, 260))\n        self.add(Aksakal(500, 280))\n        self.add(Stone(330, 110))\n        self.add(Rider(220, 230))\n        self.add(Rider(450, 120))\n        self.add(Palvan(400, 250))\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        super().update(dt)\n        for e in list(self.entities):\n            if isinstance(e, Gift) and e.alive and e.collides(self.batyr):\n                self.batyr.meet(e)\n            if isinstance(e, Rival) and e.alive and e.collides(self.batyr):\n                if self.pressed(\"space\"):\n                    self.batyr.compete(e)\n                if e.alive and e.ready(dt):\n                    e.challenge(self.batyr)\n        self.entities = [e for e in self.entities if e.alive]\n        self.check_state()\n\n    def check_state(self):\n        if not self.batyr.can_play():\n            self.state = \"lose\"\n        elif Rival.count == 0 and self.batyr.get_respect() >= 30:\n            self.state = \"win\"\n            if not self.scored:\n                self.scored = True\n                self.report_score(self.batyr.get_respect() + self.batyr.get_energy())\n\n    def draw_ui(self, screen):\n        for x, y in self.yurts:\n            screen.image(\"yurt\", x, y, 28, 28)\n        screen.rect(0, 0, 330, 30, \"#1d3557\")\n        screen.text(\"Energy: \" + str(self.batyr.get_energy()) + \"   Respect: \" + str(self.batyr.get_respect()), 10, 8, 16, \"#ffd166\")\n        if self.state == \"win\":\n            screen.text(\"ЖЕҢІС! YOU WIN\", 320, 160, 40, \"#ffd166\", \"center\")\n        if self.state == \"lose\":\n            screen.text(\"GAME OVER\", 320, 160, 40, \"#ef233c\", \"center\")\n\n\nSteppeGame().run()\n",
   "tests": [
    {
     "input": "",
     "output": "True True True True True\n100 10 False\n100 35 False\n80 35 False\n100 35 False\n80 35 False\n90 55 False",
     "visible": false,
     "code": "print(issubclass(Asyk, Gift), issubclass(Dastarkhan, Gift), issubclass(Aksakal, Gift), issubclass(Stone, Gift), issubclass(Gift, Entity))\nb = Batyr(0, 0)\nfor it in [Asyk(0, 0), Asyk(0, 0, 25), Stone(0, 0), Dastarkhan(0, 0), Stone(0, 0), Aksakal(0, 0)]:\n    b.meet(it)\n    print(b.get_energy(), b.get_respect(), it.alive)\n"
    },
    {
     "input": "",
     "output": "100 0\n30 20",
     "visible": false,
     "code": "b = Batyr(0, 0)\nGift(0, 0, \"asyk\").on_meet(b)\nprint(b.get_energy(), b.get_respect())\nb.tire(90)\nDastarkhan(0, 0).on_meet(b)\nAksakal(0, 0).on_meet(b)\nStone(0, 0).on_meet(b)\nprint(b.get_energy(), b.get_respect())\n"
    },
    {
     "input": "",
     "output": "True True True True",
     "visible": false,
     "code": "g = SteppeGame()\nkinds = {}\nfor e in g.entities:\n    if isinstance(e, Gift):\n        kinds[type(e).__name__] = kinds.get(type(e).__name__, 0) + 1\nprint(kinds.get(\"Asyk\", 0) >= 3, kinds.get(\"Dastarkhan\", 0) >= 1, kinds.get(\"Aksakal\", 0) >= 1, kinds.get(\"Stone\", 0) >= 1)\n"
    },
    {
     "input": "",
     "output": "7 False True",
     "visible": false,
     "code": "g = SteppeGame()\ng.entities = [g.batyr]\na = Asyk(g.batyr.x, g.batyr.y, 7)\nfar = Aksakal(g.batyr.x + 300, g.batyr.y)\ng.add(a)\ng.add(far)\ng.update(0.016)\nprint(g.batyr.get_respect(), a.alive, far.alive)\n"
    }
   ],
   "hints": [
    {
     "title": "Placing the gifts (map code)",
     "cost": 10,
     "text": "# Positions in a list, then one loop:\nfor x, y in [(200, 50), (420, 50), (300, 250)]:\n    self.add(Asyk(x, y))\nself.add(Dastarkhan(70, 260))"
    },
    {
     "title": "One method, many classes",
     "cost": 20,
     "text": "class Gift(Entity):\n    def on_meet(self, batyr):\n        pass\n\nclass Dastarkhan(Gift):\n    def on_meet(self, batyr):      # same name, own behaviour\n        batyr.rest(30)"
    },
    {
     "title": "Meeting loop in update",
     "cost": 30,
     "text": "def update(self, dt):\n    super().update(dt)\n    for e in list(self.entities):\n        if isinstance(e, Gift) and e.alive and e.collides(self.batyr):\n            self.batyr.meet(e)"
    }
   ],
   "game": {
    "require": [],
    "gallery": false
   }
  },
  {
   "kind": "game",
   "lang": "python",
   "title": "Level 3 (harder). National games: rivals and a static counter",
   "text": "Add rivals for national games. Keep everything from levels 1–2.\n\n1. class Rival(Entity) — the parent of all rivals.\n   • Rival(x, y, skill, strength, image) — a 32×32 entity with private __skill and __strength.\n   • A static (class) variable count = how many rivals are still in the festival. Creating a rival adds 1.\n   • get_skill(), get_strength()\n   • lose_round(n) — lowers skill by n. When skill reaches 0 or less the rival honestly accepts the result and leaves: kill() and Rival.count goes down by 1 (only once, even if he loses again — fair play).\n   • challenge(batyr) — the contest tires the batyr: batyr.tire(self.get_strength()).\n\n2. Two children:\n   • Rider(x, y) — kokpar rider: skill 30, strength 5, sprite \"rider\".\n   • Palvan(x, y) — kazakh kuresi wrestler: skill 50, strength 10, sprite \"palvan\". His challenge is different: when the batyr has less than 50 energy the wrestling is twice as hard (double).\n\n3. Batyr\n   • private __power = 15 and get_power();\n   • compete(rival) — rival.lose_round(self.get_power()).\n\n4. SteppeGame places at least 2 riders and 1 palvan. Rivals move slowly (any way you like).\n\nWhy OOP: the festival keeps one shared number of rivals (static), and each national game is played in its own way (overriding).\n\nNames must be exactly as written. Hidden tests create your objects, call the methods and compare what is printed. Do not print anything outside the methods. Your file ends with:  SteppeGame().run()",
   "points": 200,
   "starter": "",
   "reference": "from engine import *\n\nLEVEL = \"\"\"\n####################\n#..................#\n#..####......####..#\n#..................#\n#......##..##......#\n#..................#\n#..####......####..#\n#..................#\n#..................#\n####################\n\"\"\"\n\n\nclass Batyr(Entity):\n    def __init__(self, x, y):\n        super().__init__(x, y, 32, 32, image=\"batyr\")\n        self.__energy = 100\n        self.__respect = 0\n        self.__power = 15\n\n    def get_energy(self):\n        return self.__energy\n\n    def get_respect(self):\n        return self.__respect\n\n    def get_power(self):\n        return self.__power\n\n    def tire(self, n):\n        self.__energy = max(0, self.__energy - n)\n\n    def rest(self, n):\n        self.__energy = min(100, self.__energy + n)\n\n    def add_respect(self, n):\n        self.__respect = self.__respect + n\n\n    def can_play(self):\n        return self.__energy > 0\n\n    def meet(self, gift):\n        gift.on_meet(self)\n        gift.kill()\n\n    def compete(self, rival):\n        rival.lose_round(self.get_power())\n\n    def update(self, game, dt):\n        speed = 150 * dt\n        dx = dy = 0\n        if game.key(\"left\"):\n            dx = -speed\n        if game.key(\"right\"):\n            dx = speed\n        if game.key(\"up\"):\n            dy = -speed\n        if game.key(\"down\"):\n            dy = speed\n        if dx < 0:\n            self.flip = True\n        if dx > 0:\n            self.flip = False\n        wall = game.tilemap\n        if wall is None or not wall.blocked(self.x + dx, self.y, self.w, self.h):\n            self.x = self.x + dx\n        if wall is None or not wall.blocked(self.x, self.y + dy, self.w, self.h):\n            self.y = self.y + dy\n        self.x = max(0, min(game.width - self.w, self.x))\n        self.y = max(0, min(game.height - self.h, self.y))\n\n\nclass Gift(Entity):\n    def __init__(self, x, y, image):\n        super().__init__(x, y, 24, 24, image=image)\n\n    def on_meet(self, batyr):\n        pass\n\n\nclass Asyk(Gift):\n    def __init__(self, x, y, value=10):\n        super().__init__(x, y, \"asyk\")\n        self.__value = value\n\n    def on_meet(self, batyr):\n        batyr.add_respect(self.__value)\n\n\nclass Dastarkhan(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"dastarkhan\")\n\n    def on_meet(self, batyr):\n        batyr.rest(30)\n\n\nclass Aksakal(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"aksakal\")\n\n    def on_meet(self, batyr):\n        batyr.add_respect(20)\n        batyr.rest(10)\n\n\nclass Stone(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"stone\")\n\n    def on_meet(self, batyr):\n        batyr.tire(20)\n\n\nclass Rival(Entity):\n    count = 0\n\n    def __init__(self, x, y, skill, strength, image):\n        super().__init__(x, y, 32, 32, image=image)\n        self.__skill = skill\n        self.__strength = strength\n        self.__cooldown = 0\n        self.__dir = 1\n        Rival.count = Rival.count + 1\n\n    def get_skill(self):\n        return self.__skill\n\n    def get_strength(self):\n        return self.__strength\n\n    def lose_round(self, n):\n        if not self.alive:\n            return\n        self.__skill = self.__skill - n\n        if self.__skill <= 0:\n            self.kill()\n            Rival.count = Rival.count - 1\n\n    def challenge(self, batyr):\n        batyr.tire(self.get_strength())\n\n    def ready(self, dt):\n        self.__cooldown = max(0, self.__cooldown - dt)\n        if self.__cooldown == 0:\n            self.__cooldown = 1.0\n            return True\n        return False\n\n    def update(self, game, dt):\n        nx = self.x + 40 * dt * self.__dir\n        if game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h):\n            self.__dir = -self.__dir\n        else:\n            self.x = nx\n        self.flip = self.__dir < 0\n\n\nclass Rider(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 30, 5, \"rider\")\n\n\nclass Palvan(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 50, 10, \"palvan\")\n\n    def challenge(self, batyr):\n        if batyr.get_energy() < 50:\n            batyr.tire(self.get_strength() * 2)\n        else:\n            batyr.tire(self.get_strength())\n\n\nclass SteppeGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Steppe Games\")\n        self.restart()\n\n    def restart(self):\n        Rival.count = 0\n        self.entities = []\n        self.state = \"play\"\n        self.scored = False\n        self.tilemap = TileMap(LEVEL, 32, {\"#\": \"ornament\", \".\": \"steppe\"})\n        self.yurts = [(40, 40), (560, 40), (300, 70)]\n        self.batyr = self.add(Batyr(100, 160))\n        for x, y in [(200, 50), (420, 50), (300, 250), (560, 220)]:\n            self.add(Asyk(x, y))\n        self.add(Dastarkhan(70, 260))\n        self.add(Aksakal(500, 280))\n        self.add(Stone(330, 110))\n        self.add(Rider(220, 230))\n        self.add(Rider(450, 120))\n        self.add(Palvan(400, 250))\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        super().update(dt)\n        for e in list(self.entities):\n            if isinstance(e, Gift) and e.alive and e.collides(self.batyr):\n                self.batyr.meet(e)\n            if isinstance(e, Rival) and e.alive and e.collides(self.batyr):\n                if self.pressed(\"space\"):\n                    self.batyr.compete(e)\n                if e.alive and e.ready(dt):\n                    e.challenge(self.batyr)\n        self.entities = [e for e in self.entities if e.alive]\n        self.check_state()\n\n    def check_state(self):\n        if not self.batyr.can_play():\n            self.state = \"lose\"\n        elif Rival.count == 0 and self.batyr.get_respect() >= 30:\n            self.state = \"win\"\n            if not self.scored:\n                self.scored = True\n                self.report_score(self.batyr.get_respect() + self.batyr.get_energy())\n\n    def draw_ui(self, screen):\n        for x, y in self.yurts:\n            screen.image(\"yurt\", x, y, 28, 28)\n        screen.rect(0, 0, 330, 30, \"#1d3557\")\n        screen.text(\"Energy: \" + str(self.batyr.get_energy()) + \"   Respect: \" + str(self.batyr.get_respect()), 10, 8, 16, \"#ffd166\")\n        if self.state == \"win\":\n            screen.text(\"ЖЕҢІС! YOU WIN\", 320, 160, 40, \"#ffd166\", \"center\")\n        if self.state == \"lose\":\n            screen.text(\"GAME OVER\", 320, 160, 40, \"#ef233c\", \"center\")\n\n\nSteppeGame().run()\n",
   "tests": [
    {
     "input": "",
     "output": "True True True\n2 30 5 50 10",
     "visible": false,
     "code": "print(issubclass(Rider, Rival), issubclass(Palvan, Rival), issubclass(Rival, Entity))\nRival.count = 0\na = Rider(0, 0)\nb = Palvan(0, 0)\nprint(Rival.count, a.get_skill(), a.get_strength(), b.get_skill(), b.get_strength())\n"
    },
    {
     "input": "",
     "output": "15 True 1\nFalse 0\n0",
     "visible": false,
     "code": "Rival.count = 0\nr = Rider(0, 0)\nb = Batyr(0, 0)\nb.compete(r)\nprint(r.get_skill(), r.alive, Rival.count)\nb.compete(r)\nprint(r.alive, Rival.count)\nr.lose_round(100)\nprint(Rival.count)\n"
    },
    {
     "input": "",
     "output": "90\n25\n20",
     "visible": false,
     "code": "b = Batyr(0, 0)\np = Palvan(0, 0)\np.challenge(b)\nprint(b.get_energy())\nb.tire(45)\np.challenge(b)\nprint(b.get_energy())\nRider(0, 0).challenge(b)\nprint(b.get_energy())\n"
    },
    {
     "input": "",
     "output": "True True True\nTrue True False False",
     "visible": false,
     "code": "Rival.count = 0\ng = SteppeGame()\nriders = len([e for e in g.entities if isinstance(e, Rider)])\npalvans = len([e for e in g.entities if isinstance(e, Palvan)])\nprint(riders >= 2, palvans >= 1, Rival.count == riders + palvans)\np = Palvan(0, 0)\nprint(hasattr(p, \"_Rival__skill\"), hasattr(p, \"_Rival__strength\"), hasattr(p, \"skill\"), hasattr(p, \"strength\"))\n"
    }
   ],
   "hints": [
    {
     "title": "Moving the rivals",
     "cost": 10,
     "text": "def update(self, game, dt):\n    self.x = self.x + 40 * dt * self.__dir   # __dir is 1 or -1\n    if self.x < 0 or self.x > game.width - self.w:\n        self.__dir = -self.__dir"
    },
    {
     "title": "Static counter",
     "cost": 20,
     "text": "class Rival(Entity):\n    count = 0                  # one number for the whole class\n\n    def __init__(self, x, y, skill, strength, image):\n        super().__init__(x, y, 32, 32, image=image)\n        Rival.count = Rival.count + 1"
    },
    {
     "title": "Fair loss only once + override",
     "cost": 30,
     "text": "def lose_round(self, n):\n    if not self.alive:\n        return                 # already left the festival\n    self.__skill = self.__skill - n\n    if self.__skill <= 0:\n        self.kill()\n        Rival.count = Rival.count - 1\n\nclass Palvan(Rival):\n    def challenge(self, batyr):\n        if batyr.get_energy() < 50:\n            batyr.tire(self.get_strength() * 2)\n        else:\n            batyr.tire(self.get_strength())"
    }
   ],
   "game": {
    "require": [],
    "gallery": false
   }
  },
  {
   "kind": "game",
   "lang": "python",
   "title": "Level 4 (hard). The festival: rules, win and lose",
   "text": "Turn it into a complete game. Keep everything from levels 1–3.\n\n1. Contests\n   • Space: the batyr competes with every rival that touches him (batyr.compete(rival)).\n   • A rival that touches the batyr challenges him at most once per second. Each rival keeps its own private cooldown timer.\n\n2. SteppeGame.check_state() — sets self.state:\n   • \"lose\" when the batyr cannot play;\n   • \"win\" when Rival.count == 0 and the batyr has at least 30 respect;\n   • otherwise it stays \"play\".\n   Call check_state() at the end of every update(dt). When the state becomes \"win\", call self.report_score(respect + energy) once.\n\n3. The screen\n   • When the state is \"win\" show  ЖЕҢІС! YOU WIN , when it is \"lose\" show  GAME OVER  in the middle of the screen.\n   • Use a TileMap: ornament walls (#) and steppe floor (.); add yurts as decoration. The batyr cannot walk through walls.\n\n4. SteppeGame.restart() — starts a new festival: a new batyr, new gifts and rivals (Rival.count is correct again), state \"play\". Enter calls restart() after a win or a loss.\n\nWhy OOP: the rules of the festival live in one class, and every object takes care of its own data.\n\nNames must be exactly as written. Hidden tests create your objects, call the methods and compare what is printed. Do not print anything outside the methods. Your file ends with:  SteppeGame().run()",
   "points": 250,
   "starter": "",
   "reference": "from engine import *\n\nLEVEL = \"\"\"\n####################\n#..................#\n#..####......####..#\n#..................#\n#......##..##......#\n#..................#\n#..####......####..#\n#..................#\n#..................#\n####################\n\"\"\"\n\n\nclass Batyr(Entity):\n    def __init__(self, x, y):\n        super().__init__(x, y, 32, 32, image=\"batyr\")\n        self.__energy = 100\n        self.__respect = 0\n        self.__power = 15\n\n    def get_energy(self):\n        return self.__energy\n\n    def get_respect(self):\n        return self.__respect\n\n    def get_power(self):\n        return self.__power\n\n    def tire(self, n):\n        self.__energy = max(0, self.__energy - n)\n\n    def rest(self, n):\n        self.__energy = min(100, self.__energy + n)\n\n    def add_respect(self, n):\n        self.__respect = self.__respect + n\n\n    def can_play(self):\n        return self.__energy > 0\n\n    def meet(self, gift):\n        gift.on_meet(self)\n        gift.kill()\n\n    def compete(self, rival):\n        rival.lose_round(self.get_power())\n\n    def update(self, game, dt):\n        speed = 150 * dt\n        dx = dy = 0\n        if game.key(\"left\"):\n            dx = -speed\n        if game.key(\"right\"):\n            dx = speed\n        if game.key(\"up\"):\n            dy = -speed\n        if game.key(\"down\"):\n            dy = speed\n        if dx < 0:\n            self.flip = True\n        if dx > 0:\n            self.flip = False\n        wall = game.tilemap\n        if wall is None or not wall.blocked(self.x + dx, self.y, self.w, self.h):\n            self.x = self.x + dx\n        if wall is None or not wall.blocked(self.x, self.y + dy, self.w, self.h):\n            self.y = self.y + dy\n        self.x = max(0, min(game.width - self.w, self.x))\n        self.y = max(0, min(game.height - self.h, self.y))\n\n\nclass Gift(Entity):\n    def __init__(self, x, y, image):\n        super().__init__(x, y, 24, 24, image=image)\n\n    def on_meet(self, batyr):\n        pass\n\n\nclass Asyk(Gift):\n    def __init__(self, x, y, value=10):\n        super().__init__(x, y, \"asyk\")\n        self.__value = value\n\n    def on_meet(self, batyr):\n        batyr.add_respect(self.__value)\n\n\nclass Dastarkhan(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"dastarkhan\")\n\n    def on_meet(self, batyr):\n        batyr.rest(30)\n\n\nclass Aksakal(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"aksakal\")\n\n    def on_meet(self, batyr):\n        batyr.add_respect(20)\n        batyr.rest(10)\n\n\nclass Stone(Gift):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"stone\")\n\n    def on_meet(self, batyr):\n        batyr.tire(20)\n\n\nclass Rival(Entity):\n    count = 0\n\n    def __init__(self, x, y, skill, strength, image):\n        super().__init__(x, y, 32, 32, image=image)\n        self.__skill = skill\n        self.__strength = strength\n        self.__cooldown = 0\n        self.__dir = 1\n        Rival.count = Rival.count + 1\n\n    def get_skill(self):\n        return self.__skill\n\n    def get_strength(self):\n        return self.__strength\n\n    def lose_round(self, n):\n        if not self.alive:\n            return\n        self.__skill = self.__skill - n\n        if self.__skill <= 0:\n            self.kill()\n            Rival.count = Rival.count - 1\n\n    def challenge(self, batyr):\n        batyr.tire(self.get_strength())\n\n    def ready(self, dt):\n        self.__cooldown = max(0, self.__cooldown - dt)\n        if self.__cooldown == 0:\n            self.__cooldown = 1.0\n            return True\n        return False\n\n    def update(self, game, dt):\n        nx = self.x + 40 * dt * self.__dir\n        if game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h):\n            self.__dir = -self.__dir\n        else:\n            self.x = nx\n        self.flip = self.__dir < 0\n\n\nclass Rider(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 30, 5, \"rider\")\n\n\nclass Palvan(Rival):\n    def __init__(self, x, y):\n        super().__init__(x, y, 50, 10, \"palvan\")\n\n    def challenge(self, batyr):\n        if batyr.get_energy() < 50:\n            batyr.tire(self.get_strength() * 2)\n        else:\n            batyr.tire(self.get_strength())\n\n\nclass SteppeGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Steppe Games\")\n        self.restart()\n\n    def restart(self):\n        Rival.count = 0\n        self.entities = []\n        self.state = \"play\"\n        self.scored = False\n        self.tilemap = TileMap(LEVEL, 32, {\"#\": \"ornament\", \".\": \"steppe\"})\n        self.yurts = [(40, 40), (560, 40), (300, 70)]\n        self.batyr = self.add(Batyr(100, 160))\n        for x, y in [(200, 50), (420, 50), (300, 250), (560, 220)]:\n            self.add(Asyk(x, y))\n        self.add(Dastarkhan(70, 260))\n        self.add(Aksakal(500, 280))\n        self.add(Stone(330, 110))\n        self.add(Rider(220, 230))\n        self.add(Rider(450, 120))\n        self.add(Palvan(400, 250))\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        super().update(dt)\n        for e in list(self.entities):\n            if isinstance(e, Gift) and e.alive and e.collides(self.batyr):\n                self.batyr.meet(e)\n            if isinstance(e, Rival) and e.alive and e.collides(self.batyr):\n                if self.pressed(\"space\"):\n                    self.batyr.compete(e)\n                if e.alive and e.ready(dt):\n                    e.challenge(self.batyr)\n        self.entities = [e for e in self.entities if e.alive]\n        self.check_state()\n\n    def check_state(self):\n        if not self.batyr.can_play():\n            self.state = \"lose\"\n        elif Rival.count == 0 and self.batyr.get_respect() >= 30:\n            self.state = \"win\"\n            if not self.scored:\n                self.scored = True\n                self.report_score(self.batyr.get_respect() + self.batyr.get_energy())\n\n    def draw_ui(self, screen):\n        for x, y in self.yurts:\n            screen.image(\"yurt\", x, y, 28, 28)\n        screen.rect(0, 0, 330, 30, \"#1d3557\")\n        screen.text(\"Energy: \" + str(self.batyr.get_energy()) + \"   Respect: \" + str(self.batyr.get_respect()), 10, 8, 16, \"#ffd166\")\n        if self.state == \"win\":\n            screen.text(\"ЖЕҢІС! YOU WIN\", 320, 160, 40, \"#ffd166\", \"center\")\n        if self.state == \"lose\":\n            screen.text(\"GAME OVER\", 320, 160, 40, \"#ef233c\", \"center\")\n\n\nSteppeGame().run()\n",
   "tests": [
    {
     "input": "",
     "output": "play\nlose",
     "visible": false,
     "code": "g = SteppeGame()\ng.check_state()\nprint(g.state)\ng.batyr.tire(1000)\ng.check_state()\nprint(g.state)\n"
    },
    {
     "input": "",
     "output": "0 play\nwin",
     "visible": false,
     "code": "g = SteppeGame()\nfor e in g.entities:\n    if isinstance(e, Rival):\n        e.lose_round(1000)\ng.batyr.add_respect(29)\ng.check_state()\nprint(Rival.count, g.state)\ng.batyr.add_respect(1)\ng.check_state()\nprint(g.state)\n"
    },
    {
     "input": "",
     "output": "play 100 0\nTrue True",
     "visible": false,
     "code": "g = SteppeGame()\ng.batyr.tire(1000)\ng.check_state()\ng.restart()\nprint(g.state, g.batyr.get_energy(), g.batyr.get_respect())\nn = len([e for e in g.entities if isinstance(e, Rival) and e.alive])\nprint(Rival.count == n, n >= 3)\n"
    },
    {
     "input": "",
     "output": "True True\nTrue\nframe ok",
     "visible": false,
     "code": "g = SteppeGame()\ng.entities = [g.batyr]\nRival.count = 0\np = Palvan(g.batyr.x, g.batyr.y)\np.update = lambda game, dt: None\ng.add(p)\nfor i in range(30):\n    g.update(0.05)\ne = g.batyr.get_energy()\nprint(80 <= e < 100, p.alive)\nprint(g.tilemap is not None)\ng.draw()\nprint(\"frame ok\")\n"
    }
   ],
   "hints": [
    {
     "title": "Game loop with states",
     "cost": 10,
     "text": "def update(self, dt):\n    if self.state != \"play\":\n        if self.pressed(\"enter\"):\n            self.restart()\n        return\n    super().update(dt)\n    # meetings, contests ...\n    self.check_state()"
    },
    {
     "title": "Map code (TileMap)",
     "cost": 10,
     "text": "LEVEL = \"\"\"\n####################\n#..................#\n#..####......####..#\n#..................#\n####################\n\"\"\"\nself.tilemap = TileMap(LEVEL, 32, {\"#\": \"ornament\", \".\": \"steppe\"})\n# walls: if not game.tilemap.blocked(new_x, self.y, self.w, self.h): self.x = new_x"
    },
    {
     "title": "Cooldown: once per second",
     "cost": 20,
     "text": "def ready(self, dt):\n    self.__cooldown = max(0, self.__cooldown - dt)\n    if self.__cooldown == 0:\n        self.__cooldown = 1.0\n        return True\n    return False"
    },
    {
     "title": "check_state and restart",
     "cost": 30,
     "text": "def check_state(self):\n    if not self.batyr.can_play():\n        self.state = \"lose\"\n    elif Rival.count == 0 and self.batyr.get_respect() >= 30:\n        self.state = \"win\"\n        if not self.scored:\n            self.scored = True\n            self.report_score(self.batyr.get_respect() + self.batyr.get_energy())\n\ndef restart(self):\n    Rival.count = 0\n    self.entities = []\n    self.state = \"play\"\n    # create the batyr, gifts and rivals again"
    }
   ],
   "game": {
    "require": [],
    "gallery": false
   }
  }
 ]
} };
