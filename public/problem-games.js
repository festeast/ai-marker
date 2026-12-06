// Создано tools/problem/build.py из tools/problem/content.py — не править вручную.
// Режим «Решение проблемы»: 3 игры × 7 проблем. Здесь игры со «сломанными» методами,
// тексты проблем, стартовые блоки и названия тестов. Решений учителя здесь нет (они в базе).
const PROBLEM_GAMES = {
 "games": [
  {
   "id": "td",
   "title": {
    "ru": "Tower Defense",
    "kk": "Tower Defense",
    "en": "Tower Defense"
   },
   "about": {
    "ru": "Враги идут по дороге к базе. Игрок ставит башни (клик мышью; 1 — обычная, 2 — ледяная), башни стреляют сами. Нужно выстоять 6 волн.",
    "kk": "Жаулар жолмен базаға қарай жүреді. Ойыншы мұнара қояды (тышқанмен басу; 1 — қарапайым, 2 — мұзды), мұнаралар өздері атады. 6 толқынға төтеп беру керек.",
    "en": "Enemies walk along the road to the base. The player builds towers (mouse click; 1 = normal, 2 = ice) and the towers shoot by themselves. Survive 6 waves."
   },
   "sprite": "boss",
   "logic": "class Player:\n    def __init__(self, gold=100, lives=10):\n        self.gold = gold\n        self.lives = lives\n        self.kills = 0\n\n    def can_afford(self, cost):\n        return self.gold > cost\n\n    def earn(self, enemy):\n        self.gold = self.gold + 5\n\n    def buy(self, tower):\n        self.gold = self.gold - tower.cost\n        return True\n\n\n\nclass Enemy:\n    def __init__(self, x, y, hp=30, speed=40, reward=5):\n        self.x = x\n        self.y = y\n        self.hp = hp\n        self.max_hp = hp\n        self.speed = speed\n        self.reward = reward\n\n    def take_damage(self, amount):\n        self.hp = self.hp - amount\n\n\n    def is_dead(self):\n        return self.hp <= 0\n\n    def move(self, dt):\n        self.x = self.x + self.speed * dt\n\n\nclass Tower:\n    count = 0\n\n    def __init__(self, x, y, damage=10, radius=90, cost=30):\n        self.x = x\n        self.y = y\n        self.damage = damage\n        self.radius = radius\n        self.cost = cost\n        self.cooldown = 0\n        Tower.count = Tower.count + 1\n\n    def in_range(self, enemy):\n        return abs(enemy.x - self.x) <= self.radius\n\n    def choose_target(self, enemies):\n        for e in enemies:\n            return e\n        return None\n\n\n    def hit(self, enemy):\n        enemy.take_damage(self.damage)\n\n\nclass IceTower(Tower):\n    def __init__(self, x, y):\n        super().__init__(x, y, damage=6, radius=110, cost=50)\n\n    def hit(self, enemy):\n        enemy.take_damage(self.damage)\n",
   "view": "ROAD_Y = 160\n\n\nclass TDGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Tower Defense\")\n        self.restart()\n\n    def restart(self):\n        Tower.count = 0\n        self.player = Player(100, 10)\n        self.enemies = []\n        self.towers = []\n        self.shots = []\n        self.pops = []\n        self.wave = 0\n        self.to_spawn = 0\n        self.spawn_timer = 0\n        self.wave_timer = 2.0\n        self.kind = 1\n        self.msg = \"\"\n        self.msg_timer = 0\n        self.state = \"play\"\n\n    def say(self, text):\n        self.msg = text\n        self.msg_timer = 2.5\n\n    def start_wave(self):\n        self.wave = self.wave + 1\n        self.to_spawn = 4 + self.wave * 2\n        self.spawn_timer = 0\n\n    def spawn(self):\n        if self.to_spawn == 1 and self.wave % 2 == 0:\n            e = Enemy(-30, ROAD_Y + 2, hp=60 + self.wave * 20, speed=28, reward=25)\n            e.boss = True\n        else:\n            e = Enemy(-30, ROAD_Y + 8, hp=20 + self.wave * 8, speed=40 + self.wave * 4, reward=5)\n            e.boss = False\n        self.enemies.append(e)\n\n    def place(self, mx, my):\n        if ROAD_Y - 24 < my < ROAD_Y + 56 or my < 44:\n            self.say(\"Build next to the road, not on it\")\n            return\n        for t in self.towers:\n            if abs(t.x - (mx - 16)) < 30 and abs(t.y - (my - 16)) < 30:\n                return\n        if self.kind == 1:\n            t = Tower(mx - 16, my - 16)\n        else:\n            t = IceTower(mx - 16, my - 16)\n        ok = self.player.buy(t)\n        if ok is None:\n            self.say(\"buy() returned nothing\")\n        elif ok:\n            self.towers.append(t)\n        else:\n            self.say(\"Not enough gold\")\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        self.time = self.time + dt\n        self.msg_timer = max(0, self.msg_timer - dt)\n        if self.pressed(\"1\"):\n            self.kind = 1\n        if self.pressed(\"2\"):\n            self.kind = 2\n        mx, my, clicked = self.mouse()\n        if clicked:\n            self.place(mx, my)\n        if self.to_spawn == 0 and len(self.enemies) == 0:\n            if self.wave >= 6:\n                self.state = \"win\"\n                return\n            self.wave_timer = self.wave_timer - dt\n            if self.wave_timer <= 0:\n                self.start_wave()\n                self.wave_timer = 3.0\n        if self.to_spawn > 0:\n            self.spawn_timer = self.spawn_timer - dt\n            if self.spawn_timer <= 0:\n                self.spawn()\n                self.to_spawn = self.to_spawn - 1\n                self.spawn_timer = 0.9\n        for e in list(self.enemies):\n            e.move(dt)\n            if e.x > 600:\n                self.enemies.remove(e)\n                self.player.lives = self.player.lives - 1\n        for t in self.towers:\n            t.cooldown = max(0, t.cooldown - dt)\n            if t.cooldown > 0:\n                continue\n            target = t.choose_target(list(self.enemies))\n            if target is not None and target in self.enemies:\n                t.hit(target)\n                self.shots.append([t.x + 16, t.y + 16, target.x + 12, target.y + 12, 0.12, isinstance(t, IceTower)])\n                t.cooldown = 0.6\n        for e in list(self.enemies):\n            if e.is_dead():\n                self.enemies.remove(e)\n                self.player.earn(e)\n                self.pops.append([e.x, e.y, e.hp, 1.2])\n        for s in self.shots:\n            s[4] = s[4] - dt\n        self.shots = [s for s in self.shots if s[4] > 0]\n        for p in self.pops:\n            p[3] = p[3] - dt\n            p[1] = p[1] - 20 * dt\n        self.pops = [p for p in self.pops if p[3] > 0]\n        if self.player.lives <= 0:\n            self.state = \"lose\"\n\n    def draw(self):\n        s = self.screen\n        s.clear(\"#2d6a4f\")\n        s.rect(0, ROAD_Y, 640, 40, \"#b08968\")\n        s.rect(600, ROAD_Y - 10, 40, 60, \"#6c757d\")\n        s.text(\"BASE\", 620, ROAD_Y + 14, 12, \"white\", \"center\")\n        mx, my, c = self.mouse()\n        for t in self.towers:\n            ice = isinstance(t, IceTower)\n            s.rect(t.x, t.y, 32, 32, \"#90e0ef\" if ice else \"#adb5bd\")\n            s.rect(t.x + 10, t.y - 6, 12, 12, \"#0077b6\" if ice else \"#495057\")\n            if abs(mx - (t.x + 16)) < 16 and abs(my - (t.y + 16)) < 16:\n                s.circle(t.x + 16, t.y + 16, 3, \"white\")\n                for e in self.enemies:\n                    if t.in_range(e):\n                        s.rect(e.x - 3, e.y - 3, 30, 30, \"#ffd166\")\n        for e in self.enemies:\n            s.image(\"boss\" if e.boss else \"slime\", e.x, e.y, 24 if not e.boss else 32, 24 if not e.boss else 32)\n            w = 24 * e.hp / max(1, e.max_hp)\n            s.rect(e.x, e.y - 6, 24, 4, \"#333\")\n            s.rect(e.x, e.y - 6, w, 4, \"#ef233c\")\n            if e.speed < 20:\n                s.text(\"*\", e.x + 8, e.y - 18, 12, \"#90e0ef\")\n        for sh in self.shots:\n            s.line(sh[0], sh[1], sh[2], sh[3], \"#90e0ef\" if sh[5] else \"#ffd166\", 3)\n        for p in self.pops:\n            s.text(\"hp \" + str(p[2]), p[0], p[1], 12, \"#ff4d6d\" if p[2] < 0 else \"white\")\n        self.draw_ui(s)\n\n    def draw_ui(self, s):\n        pl = self.player\n        s.rect(0, 0, 640, 30, \"#0b1020\")\n        s.text(\"Gold: \" + str(pl.gold), 10, 7, 16, \"#ffd166\" if pl.gold >= 0 else \"#ff4d6d\")\n        s.text(\"Lives: \" + str(pl.lives), 150, 7, 16, \"#ef233c\")\n        s.text(\"Wave: \" + str(self.wave) + \"/6\", 270, 7, 16, \"white\")\n        s.text(\"Kills: \" + str(pl.kills), 400, 7, 16, \"white\")\n        y = 330\n        for k in [1, 2]:\n            cost = 30 if k == 1 else 50\n            can = pl.can_afford(cost)\n            col = \"#2b9348\" if can else \"#9d0208\"\n            if can is None:\n                col = \"#6c757d\"\n            s.rect(10 + (k - 1) * 170, y, 160, 24, col if self.kind == k else \"#1b263b\")\n            s.text(str(k) + \": \" + (\"Tower 30\" if k == 1 else \"Ice tower 50\"), 18 + (k - 1) * 170, y + 4, 14, col if self.kind != k else \"white\")\n        s.text(\"click = build\", 360, y + 4, 14, \"#dee2e6\")\n        if self.msg_timer > 0:\n            s.rect(140, 50, 360, 30, \"#0b1020\")\n            s.text(self.msg, 320, 57, 14, \"#ffd166\", \"center\")\n        if self.state != \"play\":\n            s.rect(140, 125, 360, 110, \"#0b1020\")\n            s.text(\"YOU WIN!\" if self.state == \"win\" else \"GAME OVER\", 320, 150, 36, \"#ffd166\" if self.state == \"win\" else \"#ef233c\", \"center\")\n            s.text(\"Enter = play again\", 320, 200, 18, \"white\", \"center\")\n\n\nTDGame().run()\n",
   "problems": [
    "td1",
    "td2",
    "td3",
    "td4",
    "td5",
    "td6",
    "td7"
   ]
  },
  {
   "id": "rc",
   "title": {
    "ru": "Racing Game",
    "kk": "Racing Game",
    "en": "Racing Game"
   },
   "about": {
    "ru": "Три машины едут 3 круга. Игрок жмёт ↑ (газ) и ↓ (тормоз), у машин кончается бензин, у TurboCar есть турбо. Нужно приехать первым.",
    "kk": "Үш көлік 3 айналым жүреді. Ойыншы ↑ (газ) және ↓ (тежегіш) басады, көліктердің бензині таусылады, TurboCar-да турбо бар. Бірінші келу керек.",
    "en": "Three cars race 3 laps. The player presses ↑ (gas) and ↓ (brake), cars run out of fuel, the TurboCar has turbo. Finish first."
   },
   "sprite": "key",
   "logic": "class Track:\n    def __init__(self, length=1000, laps=3):\n        self.length = length\n        self.laps = laps\n\n\nclass Car:\n    def __init__(self, name, power=20, max_speed=200, fuel=100):\n        self.name = name\n        self.power = power\n        self.max_speed = max_speed\n        self.fuel = fuel\n        self.speed = 0\n        self.distance = 0\n        self.lap = 0\n\n    def has_fuel(self):\n        return self.fuel >= 0\n\n    def accelerate(self):\n        self.speed = self.speed + self.power\n\n    def brake(self):\n        self.speed = self.speed - 30\n\n    def move(self, track, dt):\n        self.distance = self.distance + self.speed * dt\n\n    def finished(self, track):\n        return self.lap > track.laps\n\n\n    def progress(self, track):\n        return self.lap * track.length + self.distance\n\n\nclass TurboCar(Car):\n    def __init__(self, name):\n        super().__init__(name, power=25, max_speed=240)\n        self.turbo = 3\n\n    def accelerate(self):\n        self.speed = self.speed + self.power\n\n\n\nclass Race:\n    def __init__(self, track, cars):\n        self.track = track\n        self.cars = cars\n\n    def leader(self):\n        return self.cars[0]\n",
   "view": "LANES = [90, 170, 250]\nCOLORS = [\"#4cc9f0\", \"#f72585\", \"#ffd166\"]\n\n\nclass RaceGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Racing\")\n        self.restart()\n\n    def restart(self):\n        self.track = Track(1000, 3)\n        self.me = Car(\"You\", power=20, max_speed=220, fuel=100)\n        self.bot = Car(\"Bot\", power=12, max_speed=170, fuel=100)\n        self.turbo = TurboCar(\"Turbo\")\n        self.turbo.max_speed = 205\n        self.race = Race(self.track, [self.me, self.bot, self.turbo])\n        self.start = 2.0\n        self.tick = 0\n        self.order = []\n        self.state = \"play\"\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        if self.start > 0:\n            self.start = self.start - dt\n            return\n        self.time = self.time + dt\n        self.tick = self.tick + dt\n        if self.tick >= 0.1:\n            self.tick = 0\n            if self.key(\"up\") and self.me.has_fuel():\n                self.me.accelerate()\n            elif self.key(\"down\"):\n                self.me.brake()\n            for c in [self.bot, self.turbo]:\n                if c in self.order:\n                    c.speed = max(0, c.speed - 20)\n                elif c.has_fuel():\n                    c.accelerate()\n        if not self.key(\"up\") and not self.key(\"down\"):\n            self.me.speed = max(0, self.me.speed - 30 * dt) if self.me.speed > 0 else self.me.speed\n        for c in self.race.cars:\n            c.move(self.track, dt)\n            c.fuel = max(0, c.fuel - abs(c.speed) * dt * 0.02)\n            if c not in self.order and c.finished(self.track):\n                self.order.append(c)\n        if self.me in self.order:\n            self.state = \"win\" if self.order[0] is self.me else \"lose\"\n\n    def car_x(self, c):\n        return 40 + c.distance / self.track.length * 540\n\n    def draw(self):\n        s = self.screen\n        s.clear(\"#343a40\")\n        for y in LANES:\n            s.rect(0, y - 8, 640, 48, \"#495057\")\n        s.rect(40, 70, 4, 220, \"white\")\n        s.rect(580, 70, 4, 220, \"#ffd166\")\n        s.text(\"START / FINISH\", 40, 52, 12, \"white\")\n        for i, c in enumerate(self.race.cars):\n            x = self.car_x(c)\n            y = LANES[i]\n            s.rect(x - 30, y, 34, 18, COLORS[i])\n            s.rect(x - 26, y + 3, 10, 12, \"#0b1020\")\n            s.circle(x - 24, y + 20, 4, \"black\")\n            s.circle(x - 2, y + 20, 4, \"black\")\n            s.text(c.name + \"  lap \" + str(c.lap) + \"/\" + str(self.track.laps), 8, y + 24, 12, COLORS[i])\n            s.rect(500, y + 26, 60, 6, \"#212529\")\n            s.rect(500, y + 26, max(0, c.fuel) * 0.6, 6, \"#80ed99\")\n            s.text(\"fuel\", 568, y + 22, 10, \"#80ed99\")\n        self.draw_ui(s)\n\n    def draw_ui(self, s):\n        s.rect(0, 0, 640, 30, \"#0b1020\")\n        s.text(\"Speed: \" + str(int(self.me.speed)), 10, 7, 16, \"#ff4d6d\" if self.me.speed > self.me.max_speed or self.me.speed < 0 else \"white\")\n        s.text(\"Fuel: \" + str(int(self.me.fuel)), 170, 7, 16, \"#80ed99\")\n        lead = self.race.leader()\n        s.text(\"Leader: \" + (lead.name if lead is not None else \"?\"), 320, 7, 16, \"#ffd166\")\n        s.text(\"up = gas, down = brake\", 320, 335, 14, \"#dee2e6\", \"center\")\n        if self.start > 0:\n            s.text(str(int(self.start) + 1), 320, 150, 48, \"white\", \"center\")\n        if self.state != \"play\":\n            s.rect(140, 125, 360, 110, \"#0b1020\")\n            s.text(\"YOU WIN!\" if self.state == \"win\" else \"YOU LOSE\", 320, 150, 36, \"#ffd166\" if self.state == \"win\" else \"#ef233c\", \"center\")\n            s.text(\"Enter = race again\", 320, 200, 18, \"white\", \"center\")\n\n\nRaceGame().run()\n",
   "problems": [
    "rc1",
    "rc2",
    "rc3",
    "rc4",
    "rc5",
    "rc6",
    "rc7"
   ]
  },
  {
   "id": "fm",
   "title": {
    "ru": "Farm Simulator",
    "kk": "Farm Simulator",
    "en": "Farm Simulator"
   },
   "about": {
    "ru": "На 6 грядках сажаем пшеницу (1) и яблони (2), поливаем (3) и продаём урожай (4). Каждые 4 секунды проходит день. Нужно заработать 150 монет за 30 дней.",
    "kk": "6 атызға бидай (1) мен алма ағашын (2) егеміз, суарамыз (3) және өнімді сатамыз (4). Әр 4 секунд сайын бір күн өтеді. 30 күнде 150 тиын табу керек.",
    "en": "Plant wheat (1) and apple trees (2) on 6 plots, water them (3) and sell the harvest (4). A day passes every 4 seconds. Earn 150 coins in 30 days."
   },
   "sprite": "tree",
   "logic": "class Plant:\n    def __init__(self, name=\"wheat\", grow_time=3, price=10):\n        self.name = name\n        self.grow_time = grow_time\n        self.price = price\n        self.age = 0\n        self.water = 0\n\n    def is_ready(self):\n        return self.age > self.grow_time\n\n    def water_it(self, amount):\n        self.water = self.water + amount\n\n    def grow(self):\n        self.age = self.age + 1\n\n\n    def value(self):\n        return self.price\n\n\nclass Tree(Plant):\n    def __init__(self):\n        super().__init__(\"apple\", grow_time=4, price=6)\n        self.fruits = 0\n\n    def is_ready(self):\n        return self.fruits > 0\n\n    def value(self):\n        return self.price * self.fruits\n\n\n\nclass Farm:\n    def __init__(self, coins=30):\n        self.coins = coins\n        self.plants = []\n        self.day = 1\n\n    def sell(self, plant):\n        self.coins = self.coins + plant.value()\n        self.plants.remove(plant)\n        return True\n\n    def next_day(self):\n        self.day = self.day + 1\n        if len(self.plants) > 0:\n            self.plants[0].grow()\n\n    def ready_count(self):\n        return len(self.plants)\n",
   "view": "PLOT_W = 180\nPLOT_H = 110\nGOAL = 150\nCOST = {1: 5, 2: 15}\nTOOLS = {1: \"1: wheat 5\", 2: \"2: apple tree 15\", 3: \"3: water\", 4: \"4: sell\"}\n\n\nclass FarmGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Farm Simulator\")\n        self.restart()\n\n    def restart(self):\n        self.farm = Farm(30)\n        self.plots = [None, None, None, None, None, None]\n        self.tool = 1\n        self.timer = 4.0\n        self.msg = \"\"\n        self.msg_timer = 0\n        self.state = \"play\"\n\n    def say(self, text):\n        self.msg = text\n        self.msg_timer = 2.0\n\n    def plot_at(self, mx, my):\n        for i in range(6):\n            x = 30 + (i % 3) * (PLOT_W + 15)\n            y = 70 + (i // 3) * (PLOT_H + 15)\n            if x <= mx <= x + PLOT_W and y <= my <= y + PLOT_H:\n                return i\n        return None\n\n    def use(self, i):\n        p = self.plots[i]\n        if self.tool in COST:\n            if p is not None:\n                return\n            if self.farm.coins < COST[self.tool]:\n                self.say(\"Not enough coins\")\n                return\n            self.farm.coins = self.farm.coins - COST[self.tool]\n            p = Plant() if self.tool == 1 else Tree()\n            self.farm.plants.append(p)\n            self.plots[i] = p\n        elif p is None:\n            return\n        elif self.tool == 3:\n            p.water_it(40)\n        elif self.tool == 4:\n            ok = self.farm.sell(p)\n            if ok:\n                self.plots[i] = None\n            else:\n                self.say(\"Not ready yet\")\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        self.time = self.time + dt\n        self.msg_timer = max(0, self.msg_timer - dt)\n        for k in [1, 2, 3, 4]:\n            if self.pressed(str(k)):\n                self.tool = k\n        mx, my, clicked = self.mouse()\n        if clicked:\n            i = self.plot_at(mx, my)\n            if i is not None:\n                self.use(i)\n        for i in range(6):\n            if self.plots[i] is not None and self.plots[i] not in self.farm.plants:\n                self.plots[i] = None\n        self.timer = self.timer - dt\n        if self.timer <= 0:\n            self.timer = 4.0\n            self.farm.next_day()\n        if self.farm.coins >= GOAL:\n            self.state = \"win\"\n        elif self.farm.day > 30:\n            self.state = \"lose\"\n\n    def draw(self):\n        s = self.screen\n        s.clear(\"#6a994e\")\n        for i in range(6):\n            x = 30 + (i % 3) * (PLOT_W + 15)\n            y = 70 + (i // 3) * (PLOT_H + 15)\n            s.rect(x, y, PLOT_W, PLOT_H, \"#7f5539\")\n            p = self.plots[i]\n            if p is None:\n                s.text(\"empty\", x + PLOT_W / 2, y + 45, 14, \"#ddb892\", \"center\")\n                continue\n            ready = p.is_ready()\n            if isinstance(p, Tree):\n                size = 24 + min(p.age, 6) * 8\n                s.image(\"tree\", x + PLOT_W / 2 - size / 2, y + PLOT_H - 14 - size, size, size)\n                for f in range(min(p.fruits, 6)):\n                    s.circle(x + 20 + f * 12, y + 14, 5, \"#e63946\")\n            else:\n                h = min(p.age, 8) * 10 + 4\n                for k in range(6):\n                    s.rect(x + 20 + k * 26, y + PLOT_H - 14 - h, 6, h, \"#ffd166\" if ready else \"#95d5b2\")\n            s.rect(x + 6, y + PLOT_H - 10, PLOT_W - 12, 6, \"#3a2a1a\")\n            s.rect(x + 6, y + PLOT_H - 10, (PLOT_W - 12) * p.water / 100, 6, \"#4cc9f0\")\n            s.text(\"age \" + str(p.age), x + 6, y + 4, 12, \"white\")\n            if ready:\n                s.text(\"READY\", x + PLOT_W - 6, y + 4, 12, \"#ffd166\", \"right\")\n        self.draw_ui(s)\n\n    def draw_ui(self, s):\n        f = self.farm\n        s.rect(0, 0, 640, 30, \"#0b1020\")\n        s.text(\"Coins: \" + str(f.coins) + \"/\" + str(GOAL), 10, 7, 16, \"#ffd166\")\n        s.text(\"Day: \" + str(f.day) + \"/30\", 210, 7, 16, \"white\")\n        s.text(\"Ready: \" + str(f.ready_count()), 360, 7, 16, \"#80ed99\")\n        s.rect(0, 320, 640, 40, \"#0b1020\")\n        for k in [1, 2, 3, 4]:\n            s.text(TOOLS[k], 10 + (k - 1) * 158, 332, 14, \"#ffd166\" if self.tool == k else \"#adb5bd\")\n        if self.msg_timer > 0:\n            s.rect(170, 36, 300, 26, \"#0b1020\")\n            s.text(self.msg, 320, 41, 14, \"#ffd166\", \"center\")\n        if self.state != \"play\":\n            s.rect(140, 125, 360, 110, \"#0b1020\")\n            s.text(\"YOU WIN!\" if self.state == \"win\" else \"TIME IS UP\", 320, 150, 36, \"#ffd166\" if self.state == \"win\" else \"#ef233c\", \"center\")\n            s.text(\"Enter = play again\", 320, 200, 18, \"white\", \"center\")\n\n\nFarmGame().run()\n",
   "problems": [
    "fm1",
    "fm2",
    "fm3",
    "fm4",
    "fm5",
    "fm6",
    "fm7"
   ]
  }
 ],
 "problems": {
  "td1": {
   "game": "td",
   "n": 1,
   "cls": "Player",
   "method": "can_afford",
   "params": [
    "cost"
   ],
   "override": false,
   "title": {
    "ru": "Ровно хватает золота",
    "kk": "Алтын дәл жетеді",
    "en": "Exactly enough gold"
   },
   "story": {
    "ru": "Когда у игрока ровно 30 золота, кнопка «Tower 30» красная: игра думает, что денег не хватает.",
    "kk": "Ойыншыда дәл 30 алтын болғанда «Tower 30» батырмасы қызыл: ойын ақша жетпейді деп ойлайды.",
    "en": "When the player has exactly 30 gold, the \"Tower 30\" button is red: the game thinks there is not enough money."
   },
   "goal": {
    "ru": "can_afford(cost) возвращает True, если золота столько же или больше, чем cost. Иначе False.",
    "kk": "can_afford(cost) алтын cost-қа тең немесе одан көп болса True, әйтпесе False қайтарады.",
    "en": "can_afford(cost) returns True if the gold is equal to or greater than cost, otherwise False."
   },
   "hint": {
    "ru": "Посмотрите на знак сравнения. «Хватает» — это «больше или равно».",
    "kk": "Салыстыру белгісіне қараңыз. «Жетеді» — «үлкен немесе тең».",
    "en": "Look at the comparison sign. \"Enough\" means \"greater than or equal\"."
   },
   "values": [
    "self",
    "self.gold",
    "cost"
   ],
   "sets": [],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_return",
          "inputs": {
           "VALUE": {
            "block": {
             "type": "logic_compare",
             "fields": {
              "OP": "GT"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.gold"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "cost"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "50 золота, цена 30 → можно",
     "kk": "50 алтын, бағасы 30 → болады",
     "en": "50 gold, price 30 → yes"
    },
    {
     "ru": "30 золота, цена 30 → можно (ровно)",
     "kk": "30 алтын, бағасы 30 → болады (дәл)",
     "en": "30 gold, price 30 → yes (exactly)"
    },
    {
     "ru": "20 золота, цена 30 → нельзя",
     "kk": "20 алтын, бағасы 30 → болмайды",
     "en": "20 gold, price 30 → no"
    }
   ]
  },
  "td2": {
   "game": "td",
   "n": 2,
   "cls": "Enemy",
   "method": "take_damage",
   "params": [
    "amount"
   ],
   "override": false,
   "title": {
    "ru": "Здоровье в минус",
    "kk": "Денсаулық минусқа кетеді",
    "en": "Health below zero"
   },
   "story": {
    "ru": "Когда врага добивают, над ним видно «hp -4» или «hp -15»: здоровье уходит ниже нуля.",
    "kk": "Жау жеңілгенде үстінде «hp -4» немесе «hp -15» көрінеді: денсаулық нөлден төмен түседі.",
    "en": "When an enemy is defeated you see \"hp -4\" or \"hp -15\" above it: health goes below zero."
   },
   "goal": {
    "ru": "take_damage(amount) уменьшает self.hp на amount, но здоровье не может стать меньше 0.",
    "kk": "take_damage(amount) self.hp-ты amount-қа азайтады, бірақ денсаулық 0-ден аз бола алмайды.",
    "en": "take_damage(amount) lowers self.hp by amount, but health can never go below 0."
   },
   "hint": {
    "ru": "После вычитания проверьте: если self.hp меньше 0 — присвойте 0.",
    "kk": "Азайтқаннан кейін тексеріңіз: self.hp 0-ден аз болса — 0 деп қойыңыз.",
    "en": "After subtracting, check: if self.hp is less than 0, set it to 0."
   },
   "values": [
    "self",
    "self.hp",
    "self.max_hp",
    "amount"
   ],
   "sets": [
    "self.hp"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.hp"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "MINUS"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.hp"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "amount"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "30 hp, урон 10 → 20",
     "kk": "30 hp, зақым 10 → 20",
     "en": "30 hp, damage 10 → 20"
    },
    {
     "ru": "30 hp, урон 40 → 0, не −10",
     "kk": "30 hp, зақым 40 → 0, −10 емес",
     "en": "30 hp, damage 40 → 0, not −10"
    },
    {
     "ru": "Два удара 10 и 5 → 15",
     "kk": "Екі соққы 10 және 5 → 15",
     "en": "Two hits 10 and 5 → 15"
    },
    {
     "ru": "Удары 25 и 25 → 0",
     "kk": "Соққылар 25 және 25 → 0",
     "en": "Hits 25 and 25 → 0"
    }
   ]
  },
  "td3": {
   "game": "td",
   "n": 3,
   "cls": "Player",
   "method": "earn",
   "params": [
    "enemy"
   ],
   "override": false,
   "title": {
    "ru": "Награда за врага",
    "kk": "Жау үшін сыйақы",
    "en": "Reward for an enemy"
   },
   "story": {
    "ru": "За любого врага дают 5 золота, даже за босса, у которого награда 25. А счётчик Kills всегда 0.",
    "kk": "Кез келген жау үшін 5 алтын береді, тіпті сыйақысы 25 болатын босс үшін де. Ал Kills санағышы әрқашан 0.",
    "en": "Every enemy gives 5 gold, even the boss whose reward is 25. And the Kills counter is always 0."
   },
   "goal": {
    "ru": "earn(enemy) прибавляет к self.gold награду этого врага (enemy.reward) и увеличивает self.kills на 1.",
    "kk": "earn(enemy) self.gold-қа осы жаудың сыйақысын (enemy.reward) қосады және self.kills-ті 1-ге арттырады.",
    "en": "earn(enemy) adds this enemy's reward (enemy.reward) to self.gold and increases self.kills by 1."
   },
   "hint": {
    "ru": "Число 5 написано «намертво». Возьмите награду у объекта enemy. И не забудьте второй блок для kills.",
    "kk": "5 саны қатаң жазылған. Сыйақыны enemy объектісінен алыңыз. kills үшін екінші блокты ұмытпаңыз.",
    "en": "The number 5 is hard-coded. Take the reward from the enemy object. And add a second block for kills."
   },
   "values": [
    "self",
    "self.gold",
    "self.kills",
    "enemy",
    "enemy.reward"
   ],
   "sets": [
    "self.gold",
    "self.kills"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.gold"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "ADD"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.gold"
                }
               }
              },
              "B": {
               "block": {
                "type": "math_number",
                "fields": {
                 "NUM": 5
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Обычный враг (5) → 105 золота, 1 победа",
     "kk": "Қарапайым жау (5) → 105 алтын, 1 жеңіс",
     "en": "Normal enemy (5) → 105 gold, 1 kill"
    },
    {
     "ru": "Босс (25) → 125 золота",
     "kk": "Босс (25) → 125 алтын",
     "en": "Boss (25) → 125 gold"
    },
    {
     "ru": "Два врага (5 и 25) → 130, 2 победы",
     "kk": "Екі жау (5 және 25) → 130, 2 жеңіс",
     "en": "Two enemies (5 and 25) → 130, 2 kills"
    }
   ]
  },
  "td4": {
   "game": "td",
   "n": 4,
   "cls": "Tower",
   "method": "in_range",
   "params": [
    "enemy"
   ],
   "override": false,
   "title": {
    "ru": "Радиус башни",
    "kk": "Мұнараның радиусы",
    "en": "Tower radius"
   },
   "story": {
    "ru": "Наведите мышь на башню: жёлтым подсвечены враги «в радиусе». Башня далеко над дорогой всё равно считает их близкими — она смотрит только на x.",
    "kk": "Тышқанды мұнараға апарыңыз: «радиустағы» жаулар сарымен белгіленеді. Жолдан алыс тұрған мұнара да оларды жақын санайды — ол тек x-ке қарайды.",
    "en": "Hover over a tower: enemies \"in range\" are highlighted yellow. A tower far above the road still thinks they are close: it only looks at x."
   },
   "goal": {
    "ru": "in_range(enemy) возвращает True, если расстояние от башни до врага не больше self.radius. Считайте по x и по y: dx² + dy² ≤ radius².",
    "kk": "in_range(enemy) мұнарадан жауға дейінгі қашықтық self.radius-тан аспаса True қайтарады. x және y бойынша есептеңіз: dx² + dy² ≤ radius².",
    "en": "in_range(enemy) returns True if the distance from the tower to the enemy is not more than self.radius. Use both x and y: dx² + dy² ≤ radius²."
   },
   "hint": {
    "ru": "dx = enemy.x − self.x, dy = enemy.y − self.y. Возведите в квадрат блоком «^ 2» и сложите. Сравните с self.radius ^ 2.",
    "kk": "dx = enemy.x − self.x, dy = enemy.y − self.y. «^ 2» блогымен квадратқа шығарып, қосыңыз. self.radius ^ 2-мен салыстырыңыз.",
    "en": "dx = enemy.x − self.x, dy = enemy.y − self.y. Square them with \"^ 2\" and add. Compare with self.radius ^ 2."
   },
   "values": [
    "self",
    "self.x",
    "self.y",
    "self.radius",
    "enemy",
    "enemy.x",
    "enemy.y"
   ],
   "sets": [],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_return",
          "inputs": {
           "VALUE": {
            "block": {
             "type": "logic_compare",
             "fields": {
              "OP": "LTE"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "math_single",
                "fields": {
                 "OP": "ABS"
                },
                "inputs": {
                 "NUM": {
                  "block": {
                   "type": "math_arithmetic",
                   "fields": {
                    "OP": "MINUS"
                   },
                   "inputs": {
                    "A": {
                     "block": {
                      "type": "pm_get",
                      "fields": {
                       "V": "enemy.x"
                      }
                     }
                    },
                    "B": {
                     "block": {
                      "type": "pm_get",
                      "fields": {
                       "V": "self.x"
                      }
                     }
                    }
                   }
                  }
                 }
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.radius"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Враг в 50 px справа → да",
     "kk": "Жау оңда 50 px → иә",
     "en": "Enemy 50 px to the right → yes"
    },
    {
     "ru": "Ровно на границе (90) → да",
     "kk": "Дәл шекарада (90) → иә",
     "en": "Exactly on the edge (90) → yes"
    },
    {
     "ru": "Прямо под башней, но в 200 px → нет",
     "kk": "Мұнараның дәл астында, бірақ 200 px → жоқ",
     "en": "Straight below, but 200 px away → no"
    },
    {
     "ru": "По диагонали 60 и 80 (это 100) → нет",
     "kk": "Диагональ 60 және 80 (бұл 100) → жоқ",
     "en": "Diagonal 60 and 80 (that is 100) → no"
    },
    {
     "ru": "По диагонали −60 и −60 (≈85) → да",
     "kk": "Диагональ −60 және −60 (≈85) → иә",
     "en": "Diagonal −60 and −60 (≈85) → yes"
    }
   ]
  },
  "td5": {
   "game": "td",
   "n": 5,
   "cls": "Player",
   "method": "buy",
   "params": [
    "tower"
   ],
   "override": false,
   "title": {
    "ru": "Покупка в долг",
    "kk": "Қарызға сатып алу",
    "en": "Buying on credit"
   },
   "story": {
    "ru": "Башни можно ставить, даже когда денег нет: золото уходит в минус (Gold: −40).",
    "kk": "Ақша болмаса да мұнара қоюға болады: алтын минусқа кетеді (Gold: −40).",
    "en": "You can build towers with no money: gold goes negative (Gold: −40)."
   },
   "goal": {
    "ru": "buy(tower): если золота хватает (вызовите self.can_afford(tower.cost)), отнимите tower.cost и верните True. Иначе ничего не меняйте и верните False.",
    "kk": "buy(tower): алтын жетсе (self.can_afford(tower.cost) шақырыңыз), tower.cost-ты алып тастап, True қайтарыңыз. Әйтпесе ештеңе өзгертпей, False қайтарыңыз.",
    "en": "buy(tower): if there is enough gold (call self.can_afford(tower.cost)), subtract tower.cost and return True. Otherwise change nothing and return False."
   },
   "hint": {
    "ru": "Нужен блок «если … иначе». Проверку не пишите заново: у игрока уже есть метод can_afford.",
    "kk": "«егер … әйтпесе» блогы керек. Тексеруді қайта жазбаңыз: ойыншыда can_afford әдісі бар.",
    "en": "You need an \"if … else\" block. Do not write the check again: the player already has can_afford."
   },
   "values": [
    "self",
    "self.gold",
    "tower",
    "tower.cost"
   ],
   "sets": [
    "self.gold"
   ],
   "attrs": [],
   "calls": [
    [
     "can_afford",
     1
    ]
   ],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.gold"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "MINUS"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.gold"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "tower.cost"
                }
               }
              }
             }
            }
           }
          },
          "next": {
           "block": {
            "type": "pm_return",
            "inputs": {
             "VALUE": {
              "block": {
               "type": "logic_boolean",
               "fields": {
                "BOOL": "TRUE"
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "100 золота, башня 30 → True, осталось 70",
     "kk": "100 алтын, мұнара 30 → True, 70 қалды",
     "en": "100 gold, tower 30 → True, 70 left"
    },
    {
     "ru": "20 золота, башня 30 → False, золото не меняется",
     "kk": "20 алтын, мұнара 30 → False, алтын өзгермейді",
     "en": "20 gold, tower 30 → False, gold unchanged"
    },
    {
     "ru": "Ровно 30 → True, осталось 0",
     "kk": "Дәл 30 → True, 0 қалды",
     "en": "Exactly 30 → True, 0 left"
    },
    {
     "ru": "50 золота, две башни по 30 → вторую нельзя",
     "kk": "50 алтын, 30-дан екі мұнара → екіншісі болмайды",
     "en": "50 gold, two towers of 30 → the second one fails"
    }
   ]
  },
  "td6": {
   "game": "td",
   "n": 6,
   "cls": "Tower",
   "method": "choose_target",
   "params": [
    "enemies"
   ],
   "override": false,
   "title": {
    "ru": "Выбор цели",
    "kk": "Нысананы таңдау",
    "en": "Choosing a target"
   },
   "story": {
    "ru": "Башни стреляют в первого врага в списке, даже если он на другом конце карты. Выстрелы летят через всё поле.",
    "kk": "Мұнаралар тізімдегі бірінші жауға атады, ол картаның арғы шетінде болса да. Оқтар бүкіл алаң арқылы ұшады.",
    "en": "Towers shoot the first enemy in the list, even if it is on the other side of the map. Shots fly across the whole field."
   },
   "goal": {
    "ru": "choose_target(enemies) возвращает врага, который в радиусе башни (self.in_range(e)) и прошёл дальше всех (самый большой x). Если в радиусе никого нет — None.",
    "kk": "choose_target(enemies) мұнара радиусындағы (self.in_range(e)) және ең алысқа жеткен (x ең үлкен) жауды қайтарады. Радиуста ешкім болмаса — None.",
    "en": "choose_target(enemies) returns the enemy that is in range (self.in_range(e)) and has gone the furthest (largest x). If nobody is in range, None."
   },
   "hint": {
    "ru": "Заведите переменную best = None. Переберите врагов циклом «для каждого». Если враг в радиусе и (best пустой или x врага больше x у best) — запомните его в best. После цикла верните best.",
    "kk": "best = None айнымалысын жасаңыз. Жауларды «әрбір үшін» циклімен қараңыз. Жау радиуста және (best бос немесе жаудың x-і best-тің x-інен үлкен) болса — оны best-ке сақтаңыз. Циклден кейін best қайтарыңыз.",
    "en": "Make a variable best = None. Loop over the enemies with \"for each\". If the enemy is in range and (best is empty or its x is bigger than best's x), remember it in best. After the loop return best."
   },
   "values": [
    "self",
    "enemies"
   ],
   "sets": [],
   "attrs": [
    "x",
    "y",
    "hp"
   ],
   "calls": [
    [
     "in_range",
     1
    ]
   ],
   "loops": true,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "controls_forEach",
          "fields": {
           "VAR": {
            "id": "v_e"
           }
          },
          "inputs": {
           "LIST": {
            "block": {
             "type": "pm_get",
             "fields": {
              "V": "enemies"
             }
            }
           },
           "DO": {
            "block": {
             "type": "pm_return",
             "inputs": {
              "VALUE": {
               "block": {
                "type": "variables_get",
                "fields": {
                 "VAR": {
                  "id": "v_e"
                 }
                }
               }
              }
             }
            }
           }
          },
          "next": {
           "block": {
            "type": "pm_return",
            "inputs": {
             "VALUE": {
              "block": {
               "type": "logic_null"
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    },
    "variables": [
     {
      "name": "e",
      "id": "v_e"
     }
    ]
   },
   "tests": [
    {
     "ru": "Врагов нет → None",
     "kk": "Жау жоқ → None",
     "en": "No enemies → None"
    },
    {
     "ru": "Единственный враг далеко → None",
     "kk": "Жалғыз жау алыста → None",
     "en": "The only enemy is far away → None"
    },
    {
     "ru": "Двое в радиусе → тот, у кого x больше (320)",
     "kk": "Екеуі радиуста → x-і үлкені (320)",
     "en": "Two in range → the one with bigger x (320)"
    },
    {
     "ru": "Дальний (600) вне радиуса → 380",
     "kk": "Алыстағы (600) радиустан тыс → 380",
     "en": "The far one (600) is out of range → 380"
    }
   ]
  },
  "td7": {
   "game": "td",
   "n": 7,
   "cls": "IceTower",
   "method": "hit",
   "params": [
    "enemy"
   ],
   "override": true,
   "title": {
    "ru": "Ледяная башня",
    "kk": "Мұзды мұнара",
    "en": "Ice tower"
   },
   "story": {
    "ru": "Ледяная башня стоит 50, а не 30, но работает как обычная: враги не замедляются (нет снежинки *).",
    "kk": "Мұзды мұнара 30 емес, 50 тұрады, бірақ қарапайым сияқты жұмыс істейді: жаулар баяуламайды (* қар ұшқыны жоқ).",
    "en": "The ice tower costs 50 instead of 30 but works like a normal one: enemies do not slow down (no * snowflake)."
   },
   "goal": {
    "ru": "IceTower — наследник Tower. Переопределите hit(enemy): нанесите урон как обычно (enemy.take_damage(self.damage)) и, если скорость врага больше 10, уменьшите её в 2 раза.",
    "kk": "IceTower — Tower-дің мұрагері. hit(enemy) әдісін қайта анықтаңыз: әдеттегідей зақым келтіріңіз (enemy.take_damage(self.damage)) және жаудың жылдамдығы 10-нан көп болса, оны 2 есе азайтыңыз.",
    "en": "IceTower inherits from Tower. Override hit(enemy): deal damage as usual (enemy.take_damage(self.damage)) and, if the enemy's speed is more than 10, halve it."
   },
   "hint": {
    "ru": "Это полиморфизм: у Tower свой hit, у IceTower свой. Первый блок уже есть, добавьте «если enemy.speed > 10 → enemy.speed = enemy.speed / 2».",
    "kk": "Бұл полиморфизм: Tower-де өз hit-і, IceTower-де өзінікі. Бірінші блок бар, «егер enemy.speed > 10 → enemy.speed = enemy.speed / 2» қосыңыз.",
    "en": "This is polymorphism: Tower has its hit, IceTower has its own. The first block is there; add \"if enemy.speed > 10 → enemy.speed = enemy.speed / 2\"."
   },
   "values": [
    "self",
    "self.damage",
    "enemy",
    "enemy.speed",
    "enemy.hp"
   ],
   "sets": [
    "enemy.speed"
   ],
   "attrs": [],
   "calls": [
    [
     "take_damage",
     1
    ]
   ],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_do1",
          "fields": {
           "M": "take_damage"
          },
          "inputs": {
           "OBJ": {
            "block": {
             "type": "pm_get",
             "fields": {
              "V": "enemy"
             }
            }
           },
           "ARG0": {
            "block": {
             "type": "pm_get",
             "fields": {
              "V": "self.damage"
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Один удар: hp 30 → 24, скорость 40 → 20",
     "kk": "Бір соққы: hp 30 → 24, жылдамдық 40 → 20",
     "en": "One hit: hp 30 → 24, speed 40 → 20"
    },
    {
     "ru": "Три удара: скорость 40 → 20 → 10 → 10",
     "kk": "Үш соққы: жылдамдық 40 → 20 → 10 → 10",
     "en": "Three hits: speed 40 → 20 → 10 → 10"
    },
    {
     "ru": "Медленный враг (8) не замедляется",
     "kk": "Баяу жау (8) баяуламайды",
     "en": "A slow enemy (8) is not slowed"
    },
    {
     "ru": "Обычная башня Tower по-прежнему не замедляет",
     "kk": "Қарапайым Tower бұрынғыдай баяулатпайды",
     "en": "A normal Tower still does not slow"
    }
   ]
  },
  "rc1": {
   "game": "rc",
   "n": 1,
   "cls": "Car",
   "method": "has_fuel",
   "params": [],
   "override": false,
   "title": {
    "ru": "Едет без бензина",
    "kk": "Бензинсіз жүреді",
    "en": "Driving with no fuel"
   },
   "story": {
    "ru": "Бензин кончился (Fuel: 0), а машина всё равно разгоняется по ↑.",
    "kk": "Бензин таусылды (Fuel: 0), бірақ көлік ↑ басқанда бәрібір үдейді.",
    "en": "Fuel is empty (Fuel: 0) but the car still speeds up when you press ↑."
   },
   "goal": {
    "ru": "has_fuel() возвращает True, только если бензина больше 0.",
    "kk": "has_fuel() бензин 0-ден көп болғанда ғана True қайтарады.",
    "en": "has_fuel() returns True only if fuel is more than 0."
   },
   "hint": {
    "ru": "Сейчас стоит «≥ 0», поэтому при 0 тоже True. Нужно строго «больше».",
    "kk": "Қазір «≥ 0» тұр, сондықтан 0 болғанда да True. Қатаң «үлкен» керек.",
    "en": "Now it says \"≥ 0\", so 0 also gives True. You need strictly \"greater\"."
   },
   "values": [
    "self",
    "self.fuel"
   ],
   "sets": [],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_return",
          "inputs": {
           "VALUE": {
            "block": {
             "type": "logic_compare",
             "fields": {
              "OP": "GTE"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.fuel"
                }
               }
              },
              "B": {
               "block": {
                "type": "math_number",
                "fields": {
                 "NUM": 0
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Бензин 50 → True",
     "kk": "Бензин 50 → True",
     "en": "Fuel 50 → True"
    },
    {
     "ru": "Бензин 0 → False",
     "kk": "Бензин 0 → False",
     "en": "Fuel 0 → False"
    },
    {
     "ru": "Бензин 0.5 → True",
     "kk": "Бензин 0.5 → True",
     "en": "Fuel 0.5 → True"
    }
   ]
  },
  "rc2": {
   "game": "rc",
   "n": 2,
   "cls": "Car",
   "method": "accelerate",
   "params": [],
   "override": false,
   "title": {
    "ru": "Быстрее максимума",
    "kk": "Шектен жылдам",
    "en": "Faster than the maximum"
   },
   "story": {
    "ru": "Если долго держать ↑, скорость растёт без конца: 300, 500, 900 — хотя у машины max_speed = 200.",
    "kk": "↑ ұзақ басып тұрса, жылдамдық шексіз өседі: 300, 500, 900 — көліктің max_speed = 200 болса да.",
    "en": "If you hold ↑, the speed keeps growing: 300, 500, 900, although the car's max_speed is 200."
   },
   "goal": {
    "ru": "accelerate() прибавляет к self.speed значение self.power, но скорость не может стать больше self.max_speed.",
    "kk": "accelerate() self.speed-ке self.power қосады, бірақ жылдамдық self.max_speed-тен аса алмайды.",
    "en": "accelerate() adds self.power to self.speed, but the speed can never go above self.max_speed."
   },
   "hint": {
    "ru": "После прибавления: если self.speed > self.max_speed — присвойте self.max_speed.",
    "kk": "Қосқаннан кейін: self.speed > self.max_speed болса — self.max_speed деп қойыңыз.",
    "en": "After adding: if self.speed > self.max_speed, set it to self.max_speed."
   },
   "values": [
    "self",
    "self.speed",
    "self.power",
    "self.max_speed"
   ],
   "sets": [
    "self.speed"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.speed"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "ADD"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.speed"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.power"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Один раз → 20",
     "kk": "Бір рет → 20",
     "en": "Once → 20"
    },
    {
     "ru": "10 раз → 200",
     "kk": "10 рет → 200",
     "en": "10 times → 200"
    },
    {
     "ru": "15 раз → всё ещё 200",
     "kk": "15 рет → әлі де 200",
     "en": "15 times → still 200"
    },
    {
     "ru": "Было 190 → 200, не 210",
     "kk": "190 болды → 200, 210 емес",
     "en": "Was 190 → 200, not 210"
    }
   ]
  },
  "rc3": {
   "game": "rc",
   "n": 3,
   "cls": "Car",
   "method": "brake",
   "params": [],
   "override": false,
   "title": {
    "ru": "Тормоз назад",
    "kk": "Тежегіш артқа",
    "en": "Brake goes backwards"
   },
   "story": {
    "ru": "Если держать ↓, машина останавливается и едет назад: скорость становится отрицательной.",
    "kk": "↓ басып тұрса, көлік тоқтап, артқа жүреді: жылдамдық теріс болады.",
    "en": "If you hold ↓, the car stops and then drives backwards: the speed becomes negative."
   },
   "goal": {
    "ru": "brake() уменьшает self.speed на 30, но скорость не может стать меньше 0.",
    "kk": "brake() self.speed-ті 30-ға азайтады, бірақ жылдамдық 0-ден аз бола алмайды.",
    "en": "brake() lowers self.speed by 30, but the speed can never go below 0."
   },
   "hint": {
    "ru": "Та же идея, что и с максимумом, только снизу: если меньше 0 — сделайте 0.",
    "kk": "Шекпен бірдей идея, тек төменнен: 0-ден аз болса — 0 қылыңыз.",
    "en": "Same idea as the maximum, but from below: if it is less than 0, make it 0."
   },
   "values": [
    "self",
    "self.speed"
   ],
   "sets": [
    "self.speed"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.speed"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "MINUS"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.speed"
                }
               }
              },
              "B": {
               "block": {
                "type": "math_number",
                "fields": {
                 "NUM": 30
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "100 → 70",
     "kk": "100 → 70",
     "en": "100 → 70"
    },
    {
     "ru": "20 → 0, не −10",
     "kk": "20 → 0, −10 емес",
     "en": "20 → 0, not −10"
    },
    {
     "ru": "Стоит (0) → 0",
     "kk": "Тұр (0) → 0",
     "en": "Standing (0) → 0"
    }
   ]
  },
  "rc4": {
   "game": "rc",
   "n": 4,
   "cls": "Car",
   "method": "move",
   "params": [
    "track",
    "dt"
   ],
   "override": false,
   "title": {
    "ru": "Круги не считаются",
    "kk": "Айналымдар саналмайды",
    "en": "Laps are not counted"
   },
   "story": {
    "ru": "Машины уезжают за правый край экрана и не возвращаются. Счётчик lap всегда 0.",
    "kk": "Көліктер экранның оң жағынан шығып кетеді де, қайтпайды. lap санағышы әрқашан 0.",
    "en": "The cars drive off the right edge of the screen and never come back. The lap counter is always 0."
   },
   "goal": {
    "ru": "move(track, dt) прибавляет к self.distance путь self.speed * dt. Если distance дошла до track.length или больше — отнимите track.length и прибавьте 1 к self.lap.",
    "kk": "move(track, dt) self.distance-ке self.speed * dt жолын қосады. distance track.length-ке жетсе немесе асса — track.length-ті алып, self.lap-қа 1 қосыңыз.",
    "en": "move(track, dt) adds self.speed * dt to self.distance. If distance reaches track.length or more, subtract track.length and add 1 to self.lap."
   },
   "hint": {
    "ru": "После первого блока добавьте «если self.distance ≥ track.length» и внутри два блока.",
    "kk": "Бірінші блоктан кейін «егер self.distance ≥ track.length» қосып, ішіне екі блок салыңыз.",
    "en": "After the first block add \"if self.distance ≥ track.length\" with two blocks inside."
   },
   "values": [
    "self",
    "self.distance",
    "self.speed",
    "self.lap",
    "track",
    "track.length",
    "dt"
   ],
   "sets": [
    "self.distance",
    "self.lap"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.distance"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "ADD"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.distance"
                }
               }
              },
              "B": {
               "block": {
                "type": "math_arithmetic",
                "fields": {
                 "OP": "MULTIPLY"
                },
                "inputs": {
                 "A": {
                  "block": {
                   "type": "pm_get",
                   "fields": {
                    "V": "self.speed"
                   }
                  }
                 },
                 "B": {
                  "block": {
                   "type": "pm_get",
                   "fields": {
                    "V": "dt"
                   }
                  }
                 }
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Скорость 100, 1 секунда → 100 м, круг 0",
     "kk": "Жылдамдық 100, 1 секунд → 100 м, айналым 0",
     "en": "Speed 100, 1 second → 100 m, lap 0"
    },
    {
     "ru": "950 + 100 → 50 м, круг 1",
     "kk": "950 + 100 → 50 м, айналым 1",
     "en": "950 + 100 → 50 m, lap 1"
    },
    {
     "ru": "Ровно до финиша (900 + 100) → 0 м, круг 1",
     "kk": "Мәреге дәл (900 + 100) → 0 м, айналым 1",
     "en": "Exactly to the finish (900 + 100) → 0 m, lap 1"
    },
    {
     "ru": "Полсекунды (dt = 0.5) → 50 м",
     "kk": "Жарты секунд (dt = 0.5) → 50 м",
     "en": "Half a second (dt = 0.5) → 50 m"
    }
   ]
  },
  "rc5": {
   "game": "rc",
   "n": 5,
   "cls": "Car",
   "method": "finished",
   "params": [
    "track"
   ],
   "override": false,
   "title": {
    "ru": "Лишний круг",
    "kk": "Артық айналым",
    "en": "One lap too many"
   },
   "story": {
    "ru": "Гонка на 3 круга, но после «lap 3/3» машины едут ещё круг, и только потом гонка заканчивается.",
    "kk": "Жарыс 3 айналымға, бірақ «lap 3/3»-тен кейін көліктер тағы бір айналым жүреді, содан кейін ғана жарыс бітеді.",
    "en": "The race is 3 laps, but after \"lap 3/3\" the cars drive one more lap before the race ends."
   },
   "goal": {
    "ru": "finished(track) возвращает True, когда машина проехала все круги: self.lap не меньше track.laps.",
    "kk": "finished(track) көлік барлық айналымды жүріп өткенде True қайтарады: self.lap track.laps-тан кем емес.",
    "en": "finished(track) returns True when the car has done all laps: self.lap is at least track.laps."
   },
   "hint": {
    "ru": "«Проехал 3 из 3» — это уже конец. Какой знак включает равенство?",
    "kk": "«3-тен 3 жүрді» — бұл соңы. Қай белгі теңдікті қамтиды?",
    "en": "\"Done 3 of 3\" is already the end. Which sign includes equality?"
   },
   "values": [
    "self",
    "self.lap",
    "track",
    "track.laps"
   ],
   "sets": [],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_return",
          "inputs": {
           "VALUE": {
            "block": {
             "type": "logic_compare",
             "fields": {
              "OP": "GT"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.lap"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "track.laps"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "3 круга из 3 → True",
     "kk": "3-тен 3 айналым → True",
     "en": "3 laps of 3 → True"
    },
    {
     "ru": "2 круга из 3 → False",
     "kk": "3-тен 2 айналым → False",
     "en": "2 laps of 3 → False"
    },
    {
     "ru": "1 круг из 1 → True",
     "kk": "1-ден 1 айналым → True",
     "en": "1 lap of 1 → True"
    }
   ]
  },
  "rc6": {
   "game": "rc",
   "n": 6,
   "cls": "Race",
   "method": "leader",
   "params": [],
   "override": false,
   "title": {
    "ru": "Кто лидирует?",
    "kk": "Кім алда?",
    "en": "Who is leading?"
   },
   "story": {
    "ru": "Вверху всегда написано «Leader: You», даже когда вы стоите на старте, а другие уже на втором круге.",
    "kk": "Жоғарыда әрқашан «Leader: You» жазылған, сіз мәреде тұрсаңыз да, ал басқалар екінші айналымда.",
    "en": "The top bar always says \"Leader: You\", even when you are standing at the start and the others are on lap 2."
   },
   "goal": {
    "ru": "leader() возвращает машину из self.cars, у которой больше всего car.progress(self.track) (круги и метры вместе). Если машин нет — None.",
    "kk": "leader() self.cars ішінен car.progress(self.track) ең көп көлікті қайтарады (айналым мен метр бірге). Көлік жоқ болса — None.",
    "en": "leader() returns the car in self.cars with the largest car.progress(self.track) (laps and metres together). If there are no cars, None."
   },
   "hint": {
    "ru": "Как поиск максимума: best = None, цикл по машинам, если best пустой или прогресс машины больше прогресса best — best = машина.",
    "kk": "Максимумды іздеу сияқты: best = None, көліктер бойынша цикл, best бос немесе көліктің прогресі best-тен үлкен болса — best = көлік.",
    "en": "Like finding a maximum: best = None, loop over cars, if best is empty or the car's progress is bigger than best's, best = car."
   },
   "values": [
    "self",
    "self.cars",
    "self.track"
   ],
   "sets": [],
   "attrs": [
    "name",
    "lap",
    "distance"
   ],
   "calls": [
    [
     "progress",
     1
    ]
   ],
   "loops": true,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_return",
          "inputs": {
           "VALUE": {
            "block": {
             "type": "lists_getIndex",
             "extraState": {
              "isStatement": false
             },
             "fields": {
              "MODE": "GET",
              "WHERE": "FIRST"
             },
             "inputs": {
              "VALUE": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.cars"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "b проехал 300 м, a — 100 → b",
     "kk": "b 300 м жүрді, a — 100 → b",
     "en": "b drove 300 m, a 100 → b"
    },
    {
     "ru": "a на 2-м круге, b ещё на 1-м (900 м) → a",
     "kk": "a 2-айналымда, b әлі 1-де (900 м) → a",
     "en": "a on lap 2, b still on lap 1 (900 m) → a"
    },
    {
     "ru": "Нет машин → None",
     "kk": "Көлік жоқ → None",
     "en": "No cars → None"
    },
    {
     "ru": "Три машины, лидер в середине списка",
     "kk": "Үш көлік, көшбасшы тізімнің ортасында",
     "en": "Three cars, the leader is in the middle"
    }
   ]
  },
  "rc7": {
   "game": "rc",
   "n": 7,
   "cls": "TurboCar",
   "method": "accelerate",
   "params": [],
   "override": true,
   "title": {
    "ru": "Турбо не работает",
    "kk": "Турбо жұмыс істемейді",
    "en": "Turbo does not work"
   },
   "story": {
    "ru": "У жёлтой TurboCar есть 3 заряда турбо (self.turbo = 3), но она разгоняется как обычная машина и может ехать быстрее своего максимума.",
    "kk": "Сары TurboCar-да 3 турбо заряды бар (self.turbo = 3), бірақ ол қарапайым көлік сияқты үдейді және өз шегінен жылдам жүре алады.",
    "en": "The yellow TurboCar has 3 turbo charges (self.turbo = 3), but it speeds up like a normal car and can go above its maximum."
   },
   "goal": {
    "ru": "Переопределите accelerate() для TurboCar: если self.turbo > 0 — прибавьте self.power * 2 и потратьте 1 заряд (self.turbo − 1), иначе прибавьте self.power. В конце скорость не больше self.max_speed.",
    "kk": "TurboCar үшін accelerate()-ті қайта анықтаңыз: self.turbo > 0 болса — self.power * 2 қосып, 1 заряд жұмсаңыз (self.turbo − 1), әйтпесе self.power қосыңыз. Соңында жылдамдық self.max_speed-тен аспасын.",
    "en": "Override accelerate() for TurboCar: if self.turbo > 0, add self.power * 2 and use 1 charge (self.turbo − 1), otherwise add self.power. At the end the speed must not exceed self.max_speed."
   },
   "hint": {
    "ru": "Нужен блок «если … иначе» (шестерёнка на блоке «если» добавляет «иначе»). Проверку максимума поставьте после него.",
    "kk": "«егер … әйтпесе» блогы керек («егер» блогындағы тісті доңғалақ «әйтпесе» қосады). Шекті тексеруді одан кейін қойыңыз.",
    "en": "You need an \"if … else\" block (the gear on the \"if\" block adds \"else\"). Put the maximum check after it."
   },
   "values": [
    "self",
    "self.speed",
    "self.power",
    "self.max_speed",
    "self.turbo"
   ],
   "sets": [
    "self.speed",
    "self.turbo"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.speed"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "ADD"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.speed"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.power"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Первый раз: +50 (турбо), осталось 2 заряда",
     "kk": "Бірінші рет: +50 (турбо), 2 заряд қалды",
     "en": "First time: +50 (turbo), 2 charges left"
    },
    {
     "ru": "4 раза: 50 + 50 + 50 + 25 = 175, зарядов 0",
     "kk": "4 рет: 50 + 50 + 50 + 25 = 175, заряд 0",
     "en": "4 times: 50 + 50 + 50 + 25 = 175, 0 charges"
    },
    {
     "ru": "12 раз → не больше 240",
     "kk": "12 рет → 240-тан аспайды",
     "en": "12 times → not more than 240"
    },
    {
     "ru": "Турбо 0 → только +25",
     "kk": "Турбо 0 → тек +25",
     "en": "Turbo 0 → only +25"
    }
   ]
  },
  "fm1": {
   "game": "fm",
   "n": 1,
   "cls": "Plant",
   "method": "is_ready",
   "params": [],
   "override": false,
   "title": {
    "ru": "Урожай на день позже",
    "kk": "Өнім бір күн кеш",
    "en": "Harvest one day late"
   },
   "story": {
    "ru": "Пшеница растёт 3 дня, но надпись READY появляется только на 4-й день.",
    "kk": "Бидай 3 күн өседі, бірақ READY жазуы тек 4-ші күні шығады.",
    "en": "Wheat grows for 3 days, but READY only appears on day 4."
   },
   "goal": {
    "ru": "is_ready() возвращает True, когда возраст растения (self.age) не меньше self.grow_time.",
    "kk": "is_ready() өсімдіктің жасы (self.age) self.grow_time-тен кем болмағанда True қайтарады.",
    "en": "is_ready() returns True when the plant's age (self.age) is at least self.grow_time."
   },
   "hint": {
    "ru": "3 дня из 3 — уже готово. Замените знак.",
    "kk": "3-тен 3 күн — дайын. Белгіні ауыстырыңыз.",
    "en": "3 days of 3 is already ready. Change the sign."
   },
   "values": [
    "self",
    "self.age",
    "self.grow_time"
   ],
   "sets": [],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_return",
          "inputs": {
           "VALUE": {
            "block": {
             "type": "logic_compare",
             "fields": {
              "OP": "GT"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.age"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.grow_time"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Возраст 3, растёт 3 дня → True",
     "kk": "Жасы 3, 3 күн өседі → True",
     "en": "Age 3, grows 3 days → True"
    },
    {
     "ru": "Возраст 2 → False",
     "kk": "Жасы 2 → False",
     "en": "Age 2 → False"
    },
    {
     "ru": "Возраст 5 → True",
     "kk": "Жасы 5 → True",
     "en": "Age 5 → True"
    }
   ]
  },
  "fm2": {
   "game": "fm",
   "n": 2,
   "cls": "Plant",
   "method": "water_it",
   "params": [
    "amount"
   ],
   "override": false,
   "title": {
    "ru": "Перелив воды",
    "kk": "Су асып кетеді",
    "en": "Too much water"
   },
   "story": {
    "ru": "Если поливать грядку много раз, синяя полоска воды вылезает за грядку: воды становится 160, 200…",
    "kk": "Атызды көп рет суарса, көк су жолағы атыздан шығып кетеді: су 160, 200… болады.",
    "en": "If you water a plot many times, the blue water bar runs past the plot: water becomes 160, 200…"
   },
   "goal": {
    "ru": "water_it(amount) прибавляет amount к self.water, но воды не может быть больше 100.",
    "kk": "water_it(amount) self.water-ге amount қосады, бірақ су 100-ден көп бола алмайды.",
    "en": "water_it(amount) adds amount to self.water, but water can never be more than 100."
   },
   "hint": {
    "ru": "После прибавления: если self.water > 100 — присвойте 100.",
    "kk": "Қосқаннан кейін: self.water > 100 болса — 100 деп қойыңыз.",
    "en": "After adding: if self.water > 100, set it to 100."
   },
   "values": [
    "self",
    "self.water",
    "amount"
   ],
   "sets": [
    "self.water"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_set",
          "fields": {
           "V": "self.water"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_arithmetic",
             "fields": {
              "OP": "ADD"
             },
             "inputs": {
              "A": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.water"
                }
               }
              },
              "B": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "amount"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "0 + 30 → 30",
     "kk": "0 + 30 → 30",
     "en": "0 + 30 → 30"
    },
    {
     "ru": "90 + 30 → 100",
     "kk": "90 + 30 → 100",
     "en": "90 + 30 → 100"
    },
    {
     "ru": "Три раза по 40 → 100",
     "kk": "Үш рет 40-тан → 100",
     "en": "Three times 40 → 100"
    }
   ]
  },
  "fm3": {
   "game": "fm",
   "n": 3,
   "cls": "Plant",
   "method": "grow",
   "params": [],
   "override": false,
   "title": {
    "ru": "Растёт без воды",
    "kk": "Сусыз өседі",
    "en": "Grows without water"
   },
   "story": {
    "ru": "Пшеница растёт, даже если её ни разу не полили, а вода в грядке никогда не тратится.",
    "kk": "Бидай бір рет те суарылмаса да өседі, ал атыздағы су ешқашан жұмсалмайды.",
    "en": "Wheat grows even if it was never watered, and the water in the plot is never used up."
   },
   "goal": {
    "ru": "grow() (вызывается раз в день): если воды не меньше 10 — возраст +1, а вода −10. Если воды меньше 10, растение не растёт.",
    "kk": "grow() (күніне бір рет шақырылады): су 10-нан кем болмаса — жасы +1, су −10. Су 10-нан аз болса, өсімдік өспейді.",
    "en": "grow() (called once a day): if there is at least 10 water, age +1 and water −10. With less than 10 water the plant does not grow."
   },
   "hint": {
    "ru": "Оберните рост в «если self.water ≥ 10» и добавьте второй блок, который тратит воду.",
    "kk": "Өсуді «егер self.water ≥ 10» ішіне салып, суды жұмсайтын екінші блок қосыңыз.",
    "en": "Wrap the growth in \"if self.water ≥ 10\" and add a second block that uses the water."
   },
   "values": [
    "self",
    "self.age",
    "self.water"
   ],
   "sets": [
    "self.age",
    "self.water"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_change",
          "fields": {
           "V": "self.age"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_number",
             "fields": {
              "NUM": 1
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Вода 30 → возраст 1, вода 20",
     "kk": "Су 30 → жасы 1, су 20",
     "en": "Water 30 → age 1, water 20"
    },
    {
     "ru": "Без воды → не растёт",
     "kk": "Сусыз → өспейді",
     "en": "No water → does not grow"
    },
    {
     "ru": "Вода 25, три дня → возраст 2, вода 5",
     "kk": "Су 25, үш күн → жасы 2, су 5",
     "en": "Water 25, three days → age 2, water 5"
    }
   ]
  },
  "fm4": {
   "game": "fm",
   "n": 4,
   "cls": "Farm",
   "method": "sell",
   "params": [
    "plant"
   ],
   "override": false,
   "title": {
    "ru": "Продаём зелёное",
    "kk": "Шикісін сатамыз",
    "en": "Selling unripe plants"
   },
   "story": {
    "ru": "Инструментом 4 можно продать только что посаженную пшеницу и сразу получить деньги. Так любой выиграет за минуту.",
    "kk": "4-құралмен жаңа егілген бидайды сатып, бірден ақша алуға болады. Осылай кез келген адам бір минутта жеңеді.",
    "en": "With tool 4 you can sell wheat you just planted and get money at once. Anyone can win in a minute this way."
   },
   "goal": {
    "ru": "sell(plant): если plant.is_ready() — прибавьте plant.value() к self.coins, уберите растение из self.plants и верните True. Иначе верните False и ничего не меняйте.",
    "kk": "sell(plant): plant.is_ready() болса — self.coins-қа plant.value() қосып, өсімдікті self.plants-тан алып тастаңыз да, True қайтарыңыз. Әйтпесе False қайтарып, ештеңе өзгертпеңіз.",
    "en": "sell(plant): if plant.is_ready(), add plant.value() to self.coins, remove the plant from self.plants and return True. Otherwise return False and change nothing."
   },
   "hint": {
    "ru": "Все три блока уже есть, но они выполняются всегда. Положите их внутрь «если plant.is_ready()», а после — «вернуть False».",
    "kk": "Үш блок та бар, бірақ олар әрқашан орындалады. Оларды «егер plant.is_ready()» ішіне салып, кейін «False қайтару» қойыңыз.",
    "en": "All three blocks are there, but they always run. Put them inside \"if plant.is_ready()\" and after it \"return False\"."
   },
   "values": [
    "self",
    "self.coins",
    "self.plants",
    "plant"
   ],
   "sets": [
    "self.coins"
   ],
   "attrs": [],
   "calls": [
    [
     "is_ready",
     0
    ],
    [
     "value",
     0
    ],
    [
     "remove",
     1
    ]
   ],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_change",
          "fields": {
           "V": "self.coins"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "pm_call0",
             "fields": {
              "M": "value"
             },
             "inputs": {
              "OBJ": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "plant"
                }
               }
              }
             }
            }
           }
          },
          "next": {
           "block": {
            "type": "pm_do1",
            "fields": {
             "M": "remove"
            },
            "inputs": {
             "OBJ": {
              "block": {
               "type": "pm_get",
               "fields": {
                "V": "self.plants"
               }
              }
             },
             "ARG0": {
              "block": {
               "type": "pm_get",
               "fields": {
                "V": "plant"
               }
              }
             }
            },
            "next": {
             "block": {
              "type": "pm_return",
              "inputs": {
               "VALUE": {
                "block": {
                 "type": "logic_boolean",
                 "fields": {
                  "BOOL": "TRUE"
                 }
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Готовая пшеница → True, 30 + 10 = 40 монет",
     "kk": "Дайын бидай → True, 30 + 10 = 40 тиын",
     "en": "Ripe wheat → True, 30 + 10 = 40 coins"
    },
    {
     "ru": "Зелёная пшеница → False, всё как было",
     "kk": "Шикі бидай → False, бәрі бұрынғыдай",
     "en": "Unripe wheat → False, nothing changes"
    },
    {
     "ru": "Яблоня с 2 яблоками → 30 + 12 = 42",
     "kk": "2 алмасы бар ағаш → 30 + 12 = 42",
     "en": "Apple tree with 2 apples → 30 + 12 = 42"
    }
   ]
  },
  "fm5": {
   "game": "fm",
   "n": 5,
   "cls": "Farm",
   "method": "next_day",
   "params": [],
   "override": false,
   "title": {
    "ru": "Растёт только одна грядка",
    "kk": "Тек бір атыз өседі",
    "en": "Only one plot grows"
   },
   "story": {
    "ru": "Посадите две пшеницы и полейте обе: растёт только та, что посажена первой. Остальные навсегда «age 0».",
    "kk": "Екі бидай егіп, екеуін де суарыңыз: тек бірінші егілгені өседі. Қалғандары мәңгі «age 0».",
    "en": "Plant two wheats and water both: only the first one grows. The others stay at \"age 0\" forever."
   },
   "goal": {
    "ru": "next_day() увеличивает self.day на 1 и вызывает grow() у КАЖДОГО растения в self.plants.",
    "kk": "next_day() self.day-ді 1-ге арттырып, self.plants ішіндегі ӘРБІР өсімдіктің grow() әдісін шақырады.",
    "en": "next_day() increases self.day by 1 and calls grow() on EVERY plant in self.plants."
   },
   "hint": {
    "ru": "Вместо «первый элемент списка» нужен цикл «для каждого растения из self.plants».",
    "kk": "«Тізімнің бірінші элементі» орнына «self.plants ішіндегі әрбір өсімдік үшін» циклі керек.",
    "en": "Instead of \"the first item of the list\" you need a loop \"for each plant in self.plants\"."
   },
   "values": [
    "self",
    "self.day",
    "self.plants"
   ],
   "sets": [
    "self.day"
   ],
   "attrs": [
    "age",
    "water"
   ],
   "calls": [
    [
     "grow",
     0
    ]
   ],
   "loops": true,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_change",
          "fields": {
           "V": "self.day"
          },
          "inputs": {
           "VALUE": {
            "block": {
             "type": "math_number",
             "fields": {
              "NUM": 1
             }
            }
           }
          },
          "next": {
           "block": {
            "type": "controls_if",
            "inputs": {
             "IF0": {
              "block": {
               "type": "logic_compare",
               "fields": {
                "OP": "GT"
               },
               "inputs": {
                "A": {
                 "block": {
                  "type": "lists_length",
                  "inputs": {
                   "VALUE": {
                    "block": {
                     "type": "pm_get",
                     "fields": {
                      "V": "self.plants"
                     }
                    }
                   }
                  }
                 }
                },
                "B": {
                 "block": {
                  "type": "math_number",
                  "fields": {
                   "NUM": 0
                  }
                 }
                }
               }
              }
             },
             "DO0": {
              "block": {
               "type": "pm_do0",
               "fields": {
                "M": "grow"
               },
               "inputs": {
                "OBJ": {
                 "block": {
                  "type": "lists_getIndex",
                  "extraState": {
                   "isStatement": false
                  },
                  "fields": {
                   "MODE": "GET",
                   "WHERE": "FIRST"
                  },
                  "inputs": {
                   "VALUE": {
                    "block": {
                     "type": "pm_get",
                     "fields": {
                      "V": "self.plants"
                     }
                    }
                   }
                  }
                 }
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Пустая ферма → день 2",
     "kk": "Бос ферма → 2-күн",
     "en": "Empty farm → day 2"
    },
    {
     "ru": "Две политые пшеницы → обе возраст 1",
     "kk": "Суарылған екі бидай → екеуінің де жасы 1",
     "en": "Two watered wheats → both age 1"
    },
    {
     "ru": "Три растения, два дня",
     "kk": "Үш өсімдік, екі күн",
     "en": "Three plants, two days"
    }
   ]
  },
  "fm6": {
   "game": "fm",
   "n": 6,
   "cls": "Farm",
   "method": "ready_count",
   "params": [],
   "override": false,
   "title": {
    "ru": "Неверный счётчик Ready",
    "kk": "Ready санағышы қате",
    "en": "Wrong Ready counter"
   },
   "story": {
    "ru": "Наверху «Ready: 3», хотя все три растения только что посажены и ни одно не готово.",
    "kk": "Жоғарыда «Ready: 3», бірақ үш өсімдік те жаңа ғана егілген, біреуі де дайын емес.",
    "en": "The top bar says \"Ready: 3\" although all three plants were just planted and none is ready."
   },
   "goal": {
    "ru": "ready_count() возвращает, сколько растений в self.plants готово к продаже (p.is_ready()).",
    "kk": "ready_count() self.plants ішінде сатуға дайын (p.is_ready()) қанша өсімдік бар екенін қайтарады.",
    "en": "ready_count() returns how many plants in self.plants are ready to sell (p.is_ready())."
   },
   "hint": {
    "ru": "Сейчас считается длина всего списка. Заведите n = 0, переберите растения и прибавляйте 1 только к готовым.",
    "kk": "Қазір бүкіл тізімнің ұзындығы саналады. n = 0 жасап, өсімдіктерді қарап, тек дайындарына 1 қосыңыз.",
    "en": "It now counts the whole list. Make n = 0, loop over the plants and add 1 only for ready ones."
   },
   "values": [
    "self",
    "self.plants"
   ],
   "sets": [],
   "attrs": [
    "age",
    "name"
   ],
   "calls": [
    [
     "is_ready",
     0
    ]
   ],
   "loops": true,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false,
       "inputs": {
        "BODY": {
         "block": {
          "type": "pm_return",
          "inputs": {
           "VALUE": {
            "block": {
             "type": "lists_length",
             "inputs": {
              "VALUE": {
               "block": {
                "type": "pm_get",
                "fields": {
                 "V": "self.plants"
                }
               }
              }
             }
            }
           }
          }
         }
        }
       }
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Нет растений → 0",
     "kk": "Өсімдік жоқ → 0",
     "en": "No plants → 0"
    },
    {
     "ru": "3 растения, готово одно → 1",
     "kk": "3 өсімдік, біреуі дайын → 1",
     "en": "3 plants, one ready → 1"
    },
    {
     "ru": "Пшеница и яблоня с яблоком → 2",
     "kk": "Бидай және алмасы бар ағаш → 2",
     "en": "Wheat and a tree with an apple → 2"
    }
   ]
  },
  "fm7": {
   "game": "fm",
   "n": 7,
   "cls": "Tree",
   "method": "grow",
   "params": [],
   "override": true,
   "title": {
    "ru": "Яблоня без яблок",
    "kk": "Алмасыз алма ағашы",
    "en": "An apple tree with no apples"
   },
   "story": {
    "ru": "Яблоня растёт, но яблоки (красные точки) не появляются никогда, и продать её нельзя.",
    "kk": "Алма ағашы өседі, бірақ алма (қызыл нүктелер) ешқашан шықпайды, оны сатуға болмайды.",
    "en": "The apple tree grows but apples (red dots) never appear, so you can never sell it."
   },
   "goal": {
    "ru": "Tree — наследник Plant. Напишите свой grow() для Tree: если воды не меньше 20 — возраст +1, вода −20, и если возраст уже не меньше self.grow_time — прибавьте 1 яблоко (self.fruits).",
    "kk": "Tree — Plant-тың мұрагері. Tree үшін өз grow()-ын жазыңыз: су 20-дан кем болмаса — жасы +1, су −20, және жасы self.grow_time-тен кем болмаса — 1 алма қосыңыз (self.fruits).",
    "en": "Tree inherits from Plant. Write Tree's own grow(): if there is at least 20 water, age +1, water −20, and if age is at least self.grow_time, add 1 apple (self.fruits)."
   },
   "hint": {
    "ru": "Метод пустой: Tree пока берёт grow() у Plant. Внутри первого «если» нужен второй «если» для яблок.",
    "kk": "Әдіс бос: Tree әзірге grow()-ды Plant-тан алады. Бірінші «егер» ішінде алма үшін екінші «егер» керек.",
    "en": "The method is empty: Tree still uses Plant's grow(). Inside the first \"if\" you need a second \"if\" for the apples."
   },
   "values": [
    "self",
    "self.age",
    "self.water",
    "self.grow_time",
    "self.fruits"
   ],
   "sets": [
    "self.age",
    "self.water",
    "self.fruits"
   ],
   "attrs": [],
   "calls": [],
   "loops": false,
   "start": {
    "blocks": {
     "languageVersion": 0,
     "blocks": [
      {
       "type": "pm_method",
       "x": 20,
       "y": 20,
       "deletable": false
      }
     ]
    }
   },
   "tests": [
    {
     "ru": "Вода 50 → возраст 1, вода 30, яблок 0",
     "kk": "Су 50 → жасы 1, су 30, алма 0",
     "en": "Water 50 → age 1, water 30, 0 apples"
    },
    {
     "ru": "Вода 10 → не растёт",
     "kk": "Су 10 → өспейді",
     "en": "Water 10 → does not grow"
    },
    {
     "ru": "Вода 100, 5 дней → 2 яблока",
     "kk": "Су 100, 5 күн → 2 алма",
     "en": "Water 100, 5 days → 2 apples"
    },
    {
     "ru": "Пшеница растёт по-старому (своим grow)",
     "kk": "Бидай бұрынғыша өседі (өз grow-ымен)",
     "en": "Wheat still grows its own way"
    }
   ]
  }
 },
 "sandbox": "from engine import *\n\nMAP = \"\"\"\n####################\n#h.......c.........#\n#..####.....####.c.#\n#..#c.....s.....#..#\n#..#..###..###..#..#\n#.....#p....c#.....#\n#..#..###..###..#..#\n#..#c....g......#.t#\n#..####.....####...#\n#c..............c..#\n####################\n\"\"\"\n\n\nclass Hero(Entity):\n    def __init__(self, x, y):\n        super().__init__(x, y, 28, 28, image=\"hero\")\n        self.__health = 100\n        self.__score = 0\n\n    def get_health(self):\n        return self.__health\n\n    def get_score(self):\n        return self.__score\n\n    def hurt(self, n):\n        self.__health = max(0, self.__health - n)\n\n    def heal(self, n):\n        self.__health = min(100, self.__health + n)\n\n    def add_score(self, n):\n        self.__score = self.__score + n\n\n    def is_alive(self):\n        return self.__health > 0\n\n    def update(self, game, dt):\n        speed = 150 * dt\n        dx = 0\n        dy = 0\n        if game.key(\"left\"):\n            dx = -speed\n        if game.key(\"right\"):\n            dx = speed\n        if game.key(\"up\"):\n            dy = -speed\n        if game.key(\"down\"):\n            dy = speed\n        walls = game.tilemap\n        if not walls.blocked(self.x + dx, self.y, self.w, self.h):\n            self.x = self.x + dx               # try x first\n        if not walls.blocked(self.x, self.y + dy, self.w, self.h):\n            self.y = self.y + dy               # then y\n\n\nclass Item(Entity):\n    def __init__(self, x, y, image):\n        super().__init__(x, y, 24, 24, image=image)\n\n    def on_pick(self, hero):\n        pass                       # a plain item does nothing\n\n\nclass Coin(Item):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"coin\")\n\n    def on_pick(self, hero):\n        hero.add_score(10)\n\n\nclass Potion(Item):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"potion\")\n\n    def on_pick(self, hero):\n        hero.heal(25)\n\n\nclass Trap(Item):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"trap\")\n\n    def on_pick(self, hero):\n        hero.hurt(20)\n\n\nclass Enemy(Entity):\n    count = 0              # one for the class\n\n    def __init__(self, x, y, image, hp, damage):\n        super().__init__(x, y, 28, 28, image=image)\n        self.__hp = hp\n        self.__damage = damage\n        self.__timer = 0       # cooldown (s)\n        self.__dir = 1\n        Enemy.count = Enemy.count + 1\n\n    def get_hp(self):\n        return self.__hp\n\n    def hit(self, n):\n        if not self.alive:\n            return                           # already defeated\n        self.__hp = self.__hp - n\n        if self.__hp <= 0:\n            self.kill()\n            Enemy.count = Enemy.count - 1\n\n    def try_attack(self, hero):\n        if self.__timer == 0:\n            hero.hurt(self.__damage)\n            self.__timer = 1.0               # wait 1 second\n\n    def update(self, game, dt):\n        self.__timer = max(0, self.__timer - dt)\n        self.walk(game, dt)\n\n    def walk(self, game, dt):                # patrol left-right\n        nx = self.x + 60 * dt * self.__dir\n        if nx < 0 or nx > game.width - self.w or (\n                game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h)):\n            self.__dir = -self.__dir\n        else:\n            self.x = nx\n        self.flip = self.__dir < 0\n\n\nclass Slime(Enemy):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"slime\", 20, 5)\n\n\nclass Ghost(Enemy):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"ghost\", 40, 10)\n\n    def walk(self, game, dt):  # override: fly to hero\n        hx, hy = game.hero.center()\n        mx, my = self.center()\n        dist = math.hypot(hx - mx, hy - my)\n        if dist > 1:\n            self.x = self.x + (hx - mx) / dist * 40 * dt\n            self.y = self.y + (hy - my) / dist * 40 * dt\n\n\nclass TreasureGame(Game):\n    def __init__(self):\n        super().__init__(640, 360, \"Treasure Hunter\")\n        self.restart()\n\n    def restart(self):\n        Enemy.count = 0\n        self.entities = []\n        self.state = \"play\"\n        self.scored = False\n        self.tilemap = TileMap(MAP, 32, {\"#\": \"wall\", \".\": \"floor\"})\n        self.place()\n\n    def place(self):\n        m = self.tilemap\n        kinds = {\"c\": Coin, \"p\": Potion, \"t\": Trap, \"s\": Slime, \"g\": Ghost}\n        for ch in kinds:\n            for x, y in m.find(ch):\n                self.add(kinds[ch](x + 2, y + 2))\n            m.replace(ch, \".\")                 # floor under it\n        x, y = m.find(\"h\")[0]\n        self.hero = self.add(Hero(x + 2, y + 2))\n        m.replace(\"h\", \".\")\n\n    def update(self, dt):\n        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return\n        super().update(dt)\n        for e in list(self.entities):\n            if isinstance(e, Item) and e.collides(self.hero):\n                e.on_pick(self.hero)\n                e.kill()\n            if isinstance(e, Enemy) and e.collides(self.hero):\n                if self.pressed(\"space\"):\n                    e.hit(20)\n                if e.alive:\n                    e.try_attack(self.hero)\n        self.check_state()\n\n    def coins_left(self):\n        coins = [e for e in self.entities if isinstance(e, Coin) and e.alive]\n        return len(coins)\n\n    def check_state(self):\n        if not self.hero.is_alive():\n            self.state = \"lose\"\n        elif self.coins_left() == 0:\n            self.state = \"win\"\n            if not self.scored:\n                self.scored = True\n                self.report_score(self.hero.get_score())\n\n    def draw_ui(self, screen):\n        hp = self.hero.get_health()\n        screen.rect(0, 0, 640, 30, \"#0b1020\")\n        screen.rect(10, 8, 104, 16, \"#333\")\n        screen.rect(12, 10, hp, 12, \"#ef233c\")\n        screen.text(\"Score: \" + str(self.hero.get_score()), 130, 7, 16, \"#ffd166\")\n        screen.text(\"Coins left: \" + str(self.coins_left()), 300, 7, 16, \"white\")\n        if self.state != \"play\":\n            screen.rect(140, 125, 360, 110, \"#0b1020\")\n        if self.state == \"win\":\n            screen.text(\"YOU WIN!\", 320, 150, 40, \"#ffd166\", \"center\")\n        if self.state == \"lose\":\n            screen.text(\"GAME OVER\", 320, 150, 40, \"#ef233c\", \"center\")\n        if self.state != \"play\":\n            screen.text(\"Enter = play again\", 320, 200, 18, \"white\", \"center\")\n\n\nTreasureGame().run()\n",
 "tour": [
  {
   "code": "from engine import *",
   "note": {
    "ru": "Берём готовый игровой движок: окно, клавиши, картинки, класс Entity (всё, что двигается) и класс Game. Без него пришлось бы самим рисовать каждый пиксель — сотни строк, не связанных с ООП.",
    "kk": "Дайын ойын қозғалтқышын аламыз: терезе, пернелер, суреттер, Entity класы (қозғалатынның бәрі) және Game класы. Онсыз әр пиксельді өзіміз салуға тура келер еді — ООП-қа қатысы жоқ жүздеген жол.",
    "en": "We take a ready game engine: the window, keys, pictures, the Entity class (anything that moves) and the Game class. Without it we would draw every pixel ourselves — hundreds of lines that have nothing to do with OOP."
   }
  },
  {
   "code": ""
  },
  {
   "code": "MAP = \"\"\"\n####################\n#h.......c.........#\n#..####.....####.c.#\n#..#c.....s.....#..#\n#..#..###..###..#..#\n#.....#p....c#.....#\n#..#..###..###..#..#\n#..#c....g......#.t#\n#..####.....####...#\n#c..............c..#\n####################\n\"\"\"",
   "hide": {
    "ru": "Карта уровня текстом: # — стена, . — пол, h — герой, c — монета, p — зелье, t — ловушка, s — слизень, g — призрак. Игра читает её в place().",
    "kk": "Деңгей картасы мәтінмен: # — қабырға, . — еден, h — батыр, c — тиын, p — сусын, t — тұзақ, s — шламм, g — елес. Ойын оны place() ішінде оқиды.",
    "en": "The level map as text: # wall, . floor, h hero, c coin, p potion, t trap, s slime, g ghost. The game reads it in place()."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Hero(Entity):",
   "note": {
    "ru": "Чертёж героя. В скобках Entity: герой — наследник, поэтому у него уже есть x, y, картинка и столкновения. Нам остаётся дописать только то, что отличает героя от остальных.",
    "kk": "Батырдың сызбасы. Жақшада Entity: батыр — мұрагер, сондықтан оның x, y, суреті және соқтығысуы бар. Бізге тек батырды басқалардан ерекшелейтінді жазу қалады.",
    "en": "The blueprint of the hero. Entity in brackets: the hero is a child class, so it already has x, y, a picture and collisions. We only write what makes the hero different."
   }
  },
  {
   "code": "    def __init__(self, x, y):\n        super().__init__(x, y, 28, 28, image=\"hero\")",
   "note": {
    "ru": "__init__ запускается один раз, когда создают героя: Hero(40, 40). super().__init__ — «сначала сделай всё, что делает родитель Entity»: место, размер 28×28 и картинку hero. Если забыть super(), у героя не будет x и y.",
    "kk": "__init__ батыр жасалғанда бір рет іске қосылады: Hero(40, 40). super().__init__ — «алдымен Entity атасы істейтіннің бәрін істе»: орын, 28×28 өлшем және hero суреті. super() ұмытылса, батырда x пен y болмайды.",
    "en": "__init__ runs once when a hero is created: Hero(40, 40). super().__init__ means \"first do everything the parent Entity does\": position, size 28×28 and the hero picture. Forget super() and the hero has no x or y."
   }
  },
  {
   "code": "        self.__health = 100\n        self.__score = 0",
   "note": {
    "ru": "Два поля героя: здоровье и очки. Два подчёркивания __ делают поле закрытым. Зачем? Чтобы никакой код снаружи не написал hero.__health = 9999. Менять здоровье можно только через методы героя — и там мы проверим правила.",
    "kk": "Батырдың екі өрісі: денсаулық және ұпай. Екі астын сызу __ өрісті жабық етеді. Неге? Сырттағы ешбір код hero.__health = 9999 деп жаза алмауы үшін. Денсаулықты тек батыр әдістері арқылы өзгертуге болады — сонда ережелерді тексереміз.",
    "en": "Two fields of the hero: health and score. The double underscore __ makes a field private. Why? So that no code outside can write hero.__health = 9999. Health changes only through the hero's methods, and there we check the rules."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def get_health(self):\n        return self.__health",
   "note": {
    "ru": "Геттер: поле закрыто, но посмотреть на него можно. Полоска здоровья в draw_ui читает его именно так. Смотреть — можно, менять — только через методы.",
    "kk": "Геттер: өріс жабық, бірақ оған қарауға болады. draw_ui ішіндегі денсаулық жолағы оны дәл осылай оқиды. Қарауға болады, өзгерту — тек әдістер арқылы.",
    "en": "A getter: the field is private but you may look at it. The health bar in draw_ui reads it exactly like this. Looking is allowed; changing goes through methods."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def get_score(self):\n        return self.__score",
   "note": {
    "ru": "Такой же геттер для очков: счёт наверху экрана берёт число отсюда.",
    "kk": "Ұпайға арналған дәл осындай геттер: экран жоғарысындағы есеп санды осы жерден алады.",
    "en": "The same kind of getter for the score: the score at the top of the screen comes from here."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def hurt(self, n):\n        self.__health = max(0, self.__health - n)",
   "note": {
    "ru": "Герою больно на n. max(0, …) — это правило «здоровье не бывает меньше 0». Без него после ловушки было бы −15, и полоска рисовалась бы влево. Правило живёт в одном месте, и обойти его нельзя.",
    "kk": "Батыр n-ге жараланады. max(0, …) — «денсаулық 0-ден аз болмайды» ережесі. Онсыз тұзақтан кейін −15 болар еді, жолақ солға қарай сызылар еді. Ереже бір жерде тұр, оны айналып өту мүмкін емес.",
    "en": "The hero is hurt by n. max(0, …) is the rule \"health is never below 0\". Without it, after a trap you could get −15 and the bar would draw backwards. The rule lives in one place and cannot be skipped."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def heal(self, n):\n        self.__health = min(100, self.__health + n)",
   "note": {
    "ru": "Лечение на n, но min(100, …) не даёт подняться выше 100. Это и есть инкапсуляция: зелье не знает про предел — предел знает сам герой.",
    "kk": "n-ге емдеу, бірақ min(100, …) 100-ден асырмайды. Инкапсуляция дегеніміз осы: сусын шекті білмейді — шекті батырдың өзі біледі.",
    "en": "Healing by n, but min(100, …) never lets it go above 100. This is encapsulation: the potion does not know the limit — the hero itself does."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def add_score(self, n):\n        self.__score = self.__score + n",
   "note": {
    "ru": "Добавить очки. Монета вызывает этот метод, а не меняет __score сама: так все очки проходят через одну дверь.",
    "kk": "Ұпай қосу. Тиын __score-ды өзі өзгертпей, осы әдісті шақырады: барлық ұпай бір есіктен өтеді.",
    "en": "Add points. A coin calls this method instead of changing __score itself, so every point goes through one door."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def is_alive(self):\n        return self.__health > 0",
   "note": {
    "ru": "Вопрос «жив ли герой?» с ответом True или False. Игра в check_state спрашивает это, чтобы решить, не пора ли показать GAME OVER.",
    "kk": "«Батыр тірі ме?» деген сұрақ, жауабы True не False. Ойын check_state ішінде GAME OVER көрсету керек пе екенін осылай сұрайды.",
    "en": "The question \"is the hero alive?\" answered with True or False. The game asks it in check_state to decide whether to show GAME OVER."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def update(self, game, dt):\n        speed = 150 * dt",
   "note": {
    "ru": "update вызывается каждый кадр, около 60 раз в секунду. dt — сколько секунд прошло с прошлого кадра (≈0.016). Скорость 150 пикселей в секунду × dt = сколько пройти за этот кадр. Так герой идёт одинаково и на быстром, и на медленном компьютере.",
    "kk": "update әр кадрда, секундына 60-қа жуық рет шақырылады. dt — алдыңғы кадрдан бері қанша секунд өткені (≈0.016). Секундына 150 пиксель × dt = осы кадрда қанша жүру керек. Осылайша батыр жылдам да, баяу да компьютерде бірдей жүреді.",
    "en": "update runs every frame, about 60 times a second. dt is how many seconds passed since the last frame (≈0.016). Speed 150 pixels per second × dt = how far to move this frame. So the hero walks the same on a fast or a slow computer."
   }
  },
  {
   "code": "        dx = 0\n        dy = 0",
   "note": {
    "ru": "dx и dy — на сколько сдвинуться по x и по y. Сначала 0: если ничего не нажато, герой стоит.",
    "kk": "dx пен dy — x және y бойынша қаншаға жылжу. Алдымен 0: ештеңе басылмаса, батыр тұрады.",
    "en": "dx and dy are how far to move in x and y. They start at 0: if nothing is pressed, the hero stands still."
   }
  },
  {
   "code": "        if game.key(\"left\"):\n            dx = -speed\n        if game.key(\"right\"):\n            dx = speed\n        if game.key(\"up\"):\n            dy = -speed\n        if game.key(\"down\"):\n            dy = speed",
   "note": {
    "ru": "Спрашиваем у игры, какие клавиши зажаты. Влево — x уменьшается, вниз — y увеличивается (на экране y растёт вниз). Каждое направление проверяется отдельным if, поэтому можно идти наискосок.",
    "kk": "Ойыннан қай пернелер басылғанын сұраймыз. Солға — x азаяды, төмен — y артады (экранда y төмен қарай өседі). Әр бағыт жеке if-пен тексеріледі, сондықтан қиғаш жүруге болады.",
    "en": "We ask the game which keys are held. Left makes x smaller, down makes y bigger (on screen y grows downward). Each direction is its own if, so you can walk diagonally."
   }
  },
  {
   "code": "        walls = game.tilemap\n        if not walls.blocked(self.x + dx, self.y, self.w, self.h):\n            self.x = self.x + dx               # try x first\n        if not walls.blocked(self.x, self.y + dy, self.w, self.h):\n            self.y = self.y + dy               # then y",
   "hide": {
    "ru": "Проверка стен: сначала пробуем сдвинуться по x, потом по y, и только если там не стена. Так герой скользит вдоль стены, а не застревает.",
    "kk": "Қабырғаны тексеру: алдымен x бойынша, сосын y бойынша жылжып көреміз, тек сол жерде қабырға болмаса. Осылайша батыр қабырғаға тұрып қалмай, бойымен сырғиды.",
    "en": "Wall check: first try to move in x, then in y, and only if there is no wall. So the hero slides along walls instead of getting stuck."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Item(Entity):",
   "note": {
    "ru": "Общий чертёж для всех предметов на полу. Зачем он, если у каждого предмета свой класс? Чтобы игра могла сказать «любой предмет» одним словом: isinstance(e, Item).",
    "kk": "Еденде жатқан барлық заттардың ортақ сызбасы. Әр заттың өз класы болса, ол не үшін? Ойын «кез келген зат» деп бір сөзбен айта алуы үшін: isinstance(e, Item).",
    "en": "A shared blueprint for every item on the floor. Why have it if each item has its own class? So the game can say \"any item\" in one word: isinstance(e, Item)."
   }
  },
  {
   "code": "    def __init__(self, x, y, image):\n        super().__init__(x, y, 24, 24, image=image)",
   "note": {
    "ru": "Все предметы 24×24, отличается только картинка — поэтому картинку передаём параметром image.",
    "kk": "Барлық заттар 24×24, тек суреті ғана өзгеше — сондықтан суретті image параметрімен береміз.",
    "en": "Every item is 24×24; only the picture differs, so the picture comes in as the image parameter."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def on_pick(self, hero):\n        pass                       # a plain item does nothing",
   "note": {
    "ru": "Что случится, когда герой наступит на предмет. Здесь pass — «ничего». Это обещание: у каждого предмета есть on_pick, а что он делает — решат наследники.",
    "kk": "Батыр затқа басқанда не болады. Мұнда pass — «ештеңе». Бұл уәде: әр затта on_pick бар, ал оның не істейтінін мұрагерлер шешеді.",
    "en": "What happens when the hero steps on the item. Here pass means \"nothing\". It is a promise: every item has on_pick, and the children decide what it does."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Coin(Item):",
   "note": {
    "ru": "Монета — это Item. Всё, что есть у Item, у монеты уже есть.",
    "kk": "Тиын — бұл Item. Item-де бардың бәрі тиында бар.",
    "en": "A coin is an Item. Everything Item has, the coin already has."
   }
  },
  {
   "code": "    def __init__(self, x, y):\n        super().__init__(x, y, \"coin\")",
   "note": {
    "ru": "Монета передаёт родителю свою картинку \"coin\". Снаружи пишут просто Coin(x, y) — про картинку думать не нужно.",
    "kk": "Тиын атасына өз суретін \"coin\" береді. Сырттан жай ғана Coin(x, y) деп жазады — сурет туралы ойлаудың керегі жоқ.",
    "en": "The coin hands its picture \"coin\" to the parent. Outside you just write Coin(x, y) and never think about the picture."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def on_pick(self, hero):\n        hero.add_score(10)",
   "note": {
    "ru": "Монета переопределяет on_pick: +10 очков. Метод называется так же, как у Item, но делает своё — это полиморфизм.",
    "kk": "Тиын on_pick-ті қайта анықтайды: +10 ұпай. Әдіс Item-дегідей аталады, бірақ өзінікін жасайды — бұл полиморфизм.",
    "en": "The coin overrides on_pick: +10 points. The method has the same name as in Item but does its own thing — that is polymorphism."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Potion(Item):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"potion\")",
   "note": {
    "ru": "Зелье: тоже Item, со своей картинкой.",
    "kk": "Сусын: бұл да Item, өз суретімен.",
    "en": "The potion: also an Item, with its own picture."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def on_pick(self, hero):\n        hero.heal(25)",
   "note": {
    "ru": "Зелье лечит на 25. Оно просит героя: heal(25). Предел 100 проверит сам герой.",
    "kk": "Сусын 25-ке емдейді. Ол батырдан сұрайды: heal(25). 100 шегін батырдың өзі тексереді.",
    "en": "The potion heals by 25. It asks the hero: heal(25). The hero itself checks the 100 limit."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Trap(Item):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"trap\")",
   "note": {
    "ru": "Ловушка: тоже Item. Игра не различает, монета это или ловушка, пока не вызовет on_pick.",
    "kk": "Тұзақ: бұл да Item. Ойын on_pick шақырмайынша, тиын ба, тұзақ па — ажыратпайды.",
    "en": "The trap: also an Item. The game does not care whether it is a coin or a trap until it calls on_pick."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def on_pick(self, hero):\n        hero.hurt(20)",
   "note": {
    "ru": "Ловушка ранит на 20. Три класса — три разных on_pick, а в игре один и тот же вызов e.on_pick(hero).",
    "kk": "Тұзақ 20-ға жаралайды. Үш класс — үш түрлі on_pick, ал ойында бір ғана e.on_pick(hero) шақыруы.",
    "en": "The trap hurts by 20. Three classes, three different on_pick methods, and the game makes one and the same call e.on_pick(hero)."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Enemy(Entity):",
   "note": {
    "ru": "Общий чертёж врага: здоровье, урон, атака и ходьба. Слизень и призрак будут его наследниками.",
    "kk": "Жаудың ортақ сызбасы: денсаулық, зақым, шабуыл және жүру. Шламм мен елес оның мұрагерлері болады.",
    "en": "A shared blueprint for enemies: health, damage, attack and walking. The slime and the ghost will be its children."
   }
  },
  {
   "code": "    count = 0              # one for the class",
   "note": {
    "ru": "Поле класса, а не объекта: нет self. Одно число на всех врагов сразу. Так удобно считать, сколько врагов живо, не перебирая их.",
    "kk": "Объектінің емес, класстың өрісі: self жоқ. Барлық жауларға бір ғана сан. Осылайша тірі жауларды бір-бірлеп санамай-ақ білуге болады.",
    "en": "A class field, not an object field: no self. One number shared by all enemies. Handy to know how many enemies are alive without looping over them."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def __init__(self, x, y, image, hp, damage):\n        super().__init__(x, y, 28, 28, image=image)",
   "note": {
    "ru": "Враг получает картинку, здоровье hp и урон damage параметрами. Поэтому слизню и призраку не нужно копировать этот код — они передадут свои числа.",
    "kk": "Жау суретті, денсаулық hp және зақым damage параметрлермен алады. Сондықтан шламм мен елеске бұл кодты көшірудің керегі жоқ — олар өз сандарын береді.",
    "en": "The enemy gets its picture, health hp and damage as parameters. So the slime and the ghost do not copy this code — they pass in their own numbers."
   }
  },
  {
   "code": "        self.__hp = hp\n        self.__damage = damage\n        self.__timer = 0       # cooldown (s)\n        self.__dir = 1",
   "note": {
    "ru": "Закрытые поля врага: здоровье, урон, таймер атаки и направление ходьбы. __timer — «перезарядка»: без неё враг бил бы 60 раз в секунду и герой погибал бы мгновенно.",
    "kk": "Жаудың жабық өрістері: денсаулық, зақым, шабуыл таймері және жүру бағыты. __timer — «қайта оқтау»: онсыз жау секундына 60 рет соғып, батыр бірден өлер еді.",
    "en": "The enemy's private fields: health, damage, attack timer and walking direction. __timer is a \"cooldown\": without it the enemy would hit 60 times a second and the hero would die instantly."
   }
  },
  {
   "code": "        Enemy.count = Enemy.count + 1",
   "note": {
    "ru": "Родился новый враг — общий счётчик +1. Пишем Enemy.count, а не self.count, чтобы менялось одно общее число.",
    "kk": "Жаңа жау туды — ортақ санауыш +1. Бір ортақ сан өзгеруі үшін self.count емес, Enemy.count деп жазамыз.",
    "en": "A new enemy is born: the shared counter goes +1. We write Enemy.count, not self.count, so the one shared number changes."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def get_hp(self):\n        return self.__hp",
   "note": {
    "ru": "Геттер здоровья врага.",
    "kk": "Жау денсаулығының геттері.",
    "en": "A getter for the enemy's health."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def hit(self, n):\n        if not self.alive:\n            return                           # already defeated\n        self.__hp = self.__hp - n\n        if self.__hp <= 0:\n            self.kill()\n            Enemy.count = Enemy.count - 1",
   "note": {
    "ru": "Удар по врагу на n. Сначала проверка: если враг уже побеждён — выходим, иначе счётчик уменьшился бы дважды. Если здоровье дошло до 0: kill() убирает врага с экрана и счётчик −1.",
    "kk": "Жауға n соққы. Алдымен тексеру: жау жеңіліп қойса — шығамыз, әйтпесе санауыш екі рет азаяр еді. Денсаулық 0-ге жетсе: kill() жауды экраннан алады және санауыш −1.",
    "en": "Hit the enemy by n. First a check: if it is already defeated, stop, or the counter would go down twice. When health reaches 0, kill() removes the enemy from the screen and the counter goes −1."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def try_attack(self, hero):\n        if self.__timer == 0:\n            hero.hurt(self.__damage)\n            self.__timer = 1.0               # wait 1 second",
   "note": {
    "ru": "«Попробовать» ударить: только если таймер на нуле. Ударил — таймер снова 1 секунда. Враг сам решает, может ли он бить; игре это знать не нужно.",
    "kk": "Соғып «көру»: тек таймер нөлде болса. Соқты — таймер қайтадан 1 секунд. Жау соға ала ма — өзі шешеді, ойынға оны білудің керегі жоқ.",
    "en": "\"Try\" to hit: only when the timer is zero. After a hit the timer is 1 second again. The enemy decides on its own whether it can hit; the game does not need to know."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def update(self, game, dt):\n        self.__timer = max(0, self.__timer - dt)\n        self.walk(game, dt)",
   "note": {
    "ru": "Каждый кадр враг уменьшает таймер на dt и ходит. Обратите внимание: здесь self.walk(…), а не сама ходьба. Поэтому наследник может заменить только walk и ходить по-своему.",
    "kk": "Әр кадрда жау таймерді dt-ге азайтып, жүреді. Назар аударыңыз: мұнда жүрудің өзі емес, self.walk(…). Сондықтан мұрагер тек walk-ты ауыстырып, өзінше жүре алады.",
    "en": "Every frame the enemy lowers its timer by dt and walks. Note: here it is self.walk(…), not the walking itself. That is why a child can replace just walk and move its own way."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def walk(self, game, dt):                # patrol left-right\n        nx = self.x + 60 * dt * self.__dir\n        if nx < 0 or nx > game.width - self.w or (\n                game.tilemap is not None and game.tilemap.blocked(nx, self.y, self.w, self.h)):\n            self.__dir = -self.__dir\n        else:\n            self.x = nx\n        self.flip = self.__dir < 0",
   "hide": {
    "ru": "Обычная ходьба врага: влево-вправо, разворот у стены или края экрана. flip поворачивает картинку.",
    "kk": "Жаудың қарапайым жүрісі: солға-оңға, қабырғада немесе экран шетінде бұрылады. flip суретті айналдырады.",
    "en": "Ordinary enemy walking: left and right, turning at a wall or the screen edge. flip mirrors the picture."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Slime(Enemy):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"slime\", 20, 5)",
   "note": {
    "ru": "Слизень — это Enemy с числами 20 здоровья и 5 урона. Весь класс в три строки: всё остальное он унаследовал.",
    "kk": "Шламм — бұл 20 денсаулық және 5 зақымы бар Enemy. Бүкіл класс үш жолда: қалғанының бәрін мұраға алды.",
    "en": "The slime is an Enemy with 20 health and 5 damage. The whole class is three lines: everything else is inherited."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class Ghost(Enemy):\n    def __init__(self, x, y):\n        super().__init__(x, y, \"ghost\", 40, 10)",
   "note": {
    "ru": "Призрак сильнее: 40 здоровья и 10 урона.",
    "kk": "Елес күштірек: 40 денсаулық және 10 зақым.",
    "en": "The ghost is stronger: 40 health and 10 damage."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def walk(self, game, dt):  # override: fly to hero",
   "note": {
    "ru": "Призрак переопределяет walk: не ходит туда-сюда, а летит к герою сквозь стены. update он не трогает — его вызовет update родителя Enemy.",
    "kk": "Елес walk-ты қайта анықтайды: ары-бері жүрмей, қабырғалар арқылы батырға ұшады. update-ке тимейді — оны Enemy атасының update-і шақырады.",
    "en": "The ghost overrides walk: instead of pacing it flies to the hero through walls. It leaves update alone — the parent Enemy's update will call it."
   }
  },
  {
   "code": "        hx, hy = game.hero.center()\n        mx, my = self.center()\n        dist = math.hypot(hx - mx, hy - my)\n        if dist > 1:\n            self.x = self.x + (hx - mx) / dist * 40 * dt\n            self.y = self.y + (hy - my) / dist * 40 * dt",
   "hide": {
    "ru": "Математика полёта: находим расстояние до героя и делаем шаг 40 пикселей в секунду в его сторону.",
    "kk": "Ұшу математикасы: батырға дейінгі қашықтықты тауып, оған қарай секундына 40 пиксель қадам жасаймыз.",
    "en": "Flight maths: find the distance to the hero and step 40 pixels per second toward them."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "class TreasureGame(Game):",
   "note": {
    "ru": "Сама игра — тоже объект. Наследник Game: окно, список entities и игровой цикл уже есть в движке.",
    "kk": "Ойынның өзі де — объект. Game мұрагері: терезе, entities тізімі және ойын циклі қозғалтқышта бар.",
    "en": "The game itself is an object too. A child of Game: the window, the entities list and the game loop already exist in the engine."
   }
  },
  {
   "code": "    def __init__(self):\n        super().__init__(640, 360, \"Treasure Hunter\")\n        self.restart()",
   "note": {
    "ru": "Окно 640×360 с заголовком, потом restart() — расставить всё по местам. Отдельный restart нужен, чтобы по Enter начать заново тем же кодом.",
    "kk": "640×360 терезе тақырыбымен, сосын restart() — бәрін орнына қою. Enter басқанда сол кодпен қайта бастау үшін жеке restart керек.",
    "en": "A 640×360 window with a title, then restart() puts everything in place. A separate restart lets Enter start again with the same code."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def restart(self):\n        Enemy.count = 0\n        self.entities = []\n        self.state = \"play\"\n        self.scored = False\n        self.tilemap = TileMap(MAP, 32, {\"#\": \"wall\", \".\": \"floor\"})\n        self.place()",
   "hide": {
    "ru": "Новая игра: обнулить Enemy.count, очистить список, состояние \"play\", загрузить карту и расставить объекты.",
    "kk": "Жаңа ойын: Enemy.count-ты нөлдеу, тізімді тазалау, \"play\" күйі, картаны жүктеп, объектілерді орналастыру.",
    "en": "New game: reset Enemy.count, clear the list, set state \"play\", load the map and place the objects."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def place(self):\n        m = self.tilemap\n        kinds = {\"c\": Coin, \"p\": Potion, \"t\": Trap, \"s\": Slime, \"g\": Ghost}\n        for ch in kinds:\n            for x, y in m.find(ch):\n                self.add(kinds[ch](x + 2, y + 2))\n            m.replace(ch, \".\")                 # floor under it\n        x, y = m.find(\"h\")[0]\n        self.hero = self.add(Hero(x + 2, y + 2))\n        m.replace(\"h\", \".\")",
   "hide": {
    "ru": "Читает карту: на месте каждой буквы создаёт объект нужного класса (c → Coin, s → Slime…) и добавляет его в игру.",
    "kk": "Картаны оқиды: әр әріптің орнына керекті класс объектісін жасайды (c → Coin, s → Slime…) және ойынға қосады.",
    "en": "Reads the map: for each letter it creates an object of the right class (c → Coin, s → Slime…) and adds it to the game."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def update(self, dt):",
   "note": {
    "ru": "Главный метод игры — тоже каждый кадр. Здесь встречаются все объекты.",
    "kk": "Ойынның басты әдісі — бұл да әр кадрда. Мұнда барлық объектілер кездеседі.",
    "en": "The main game method, also every frame. Here all the objects meet."
   }
  },
  {
   "code": "        if self.state != \"play\":\n            if self.pressed(\"enter\"):\n                self.restart()\n            return",
   "hide": {
    "ru": "Если игра уже закончилась, ждём Enter и начинаем заново.",
    "kk": "Ойын бітсе, Enter-ді күтіп, қайта бастаймыз.",
    "en": "If the game is over, wait for Enter and start again."
   }
  },
  {
   "code": "        super().update(dt)",
   "note": {
    "ru": "Родитель Game вызывает update(game, dt) у каждого объекта: герой ходит, враги патрулируют. Игре не нужно знать, кто как ходит.",
    "kk": "Game атасы әр объектінің update(game, dt)-ін шақырады: батыр жүреді, жаулар күзетеді. Ойынға кімнің қалай жүретінін білудің керегі жоқ.",
    "en": "The parent Game calls update(game, dt) on every object: the hero walks, enemies patrol. The game does not need to know how each one moves."
   }
  },
  {
   "code": "        for e in list(self.entities):",
   "note": {
    "ru": "Перебираем все объекты. list(…) — копия списка: во время цикла предметы исчезают, а менять список, по которому идёшь, нельзя.",
    "kk": "Барлық объектілерді аралаймыз. list(…) — тізімнің көшірмесі: цикл кезінде заттар жоғалады, ал өзің жүріп жатқан тізімді өзгертуге болмайды.",
    "en": "Go over every object. list(…) is a copy: items disappear during the loop, and you must not change a list while walking over it."
   }
  },
  {
   "code": "            if isinstance(e, Item) and e.collides(self.hero):\n                e.on_pick(self.hero)\n                e.kill()",
   "note": {
    "ru": "Если это любой предмет и герой на нём стоит: e.on_pick(hero), и предмет исчезает. Вот где работает полиморфизм: игра не спрашивает «монета или ловушка?», каждый класс сам знает, что делать.",
    "kk": "Егер бұл кез келген зат болса және батыр оның үстінде тұрса: e.on_pick(hero), зат жоғалады. Полиморфизм осы жерде жұмыс істейді: ойын «тиын ба, тұзақ па?» деп сұрамайды, әр класс не істеу керегін өзі біледі.",
    "en": "If it is any item and the hero stands on it: e.on_pick(hero), and the item disappears. This is where polymorphism works: the game never asks \"coin or trap?\", each class knows what to do."
   }
  },
  {
   "code": "            if isinstance(e, Enemy) and e.collides(self.hero):\n                if self.pressed(\"space\"):\n                    e.hit(20)\n                if e.alive:\n                    e.try_attack(self.hero)",
   "note": {
    "ru": "Если это враг рядом с героем: по пробелу герой бьёт его на 20. Если враг выжил, он пытается ударить в ответ. Игра просит, а враг сам решает (try_attack и таймер).",
    "kk": "Егер бұл батырдың жанындағы жау болса: бос орын басылса, батыр оны 20-ға соғады. Жау тірі қалса, жауап қайтаруға тырысады. Ойын сұрайды, ал жау өзі шешеді (try_attack және таймер).",
    "en": "If it is an enemy next to the hero: on space the hero hits it by 20. If the enemy survives, it tries to hit back. The game asks and the enemy decides (try_attack and the timer)."
   }
  },
  {
   "code": "        self.check_state()",
   "note": {
    "ru": "После всех встреч проверяем, не выиграл или не проиграл ли игрок.",
    "kk": "Барлық кездесулерден кейін ойыншы жеңді ме, жеңілді ме — тексереміз.",
    "en": "After all the meetings, check whether the player has won or lost."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def coins_left(self):\n        coins = [e for e in self.entities if isinstance(e, Coin) and e.alive]\n        return len(coins)",
   "hide": {
    "ru": "Считает, сколько монет ещё лежит на карте.",
    "kk": "Картада әлі қанша тиын жатқанын санайды.",
    "en": "Counts how many coins are still on the map."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def check_state(self):\n        if not self.hero.is_alive():\n            self.state = \"lose\"",
   "note": {
    "ru": "Герой погиб — проигрыш. Игра не лезет в __health, а спрашивает is_alive(): если правила здоровья поменяются, этот код останется прежним.",
    "kk": "Батыр өлді — жеңіліс. Ойын __health-ке кірмей, is_alive() деп сұрайды: денсаулық ережелері өзгерсе де, бұл код өзгермейді.",
    "en": "The hero died: game over. The game does not touch __health, it asks is_alive(): if the health rules change, this code stays the same."
   }
  },
  {
   "code": "        elif self.coins_left() == 0:\n            self.state = \"win\"\n            if not self.scored:\n                self.scored = True\n                self.report_score(self.hero.get_score())",
   "note": {
    "ru": "Монет не осталось — победа. scored следит, чтобы счёт отправили только один раз, а не 60 раз в секунду.",
    "kk": "Тиын қалмады — жеңіс. scored есептің секундына 60 рет емес, бір-ақ рет жіберілуін қадағалайды.",
    "en": "No coins left: victory. scored makes sure the score is sent only once, not 60 times a second."
   }
  },
  {
   "code": ""
  },
  {
   "code": "    def draw_ui(self, screen):\n        hp = self.hero.get_health()\n        screen.rect(0, 0, 640, 30, \"#0b1020\")\n        screen.rect(10, 8, 104, 16, \"#333\")\n        screen.rect(12, 10, hp, 12, \"#ef233c\")\n        screen.text(\"Score: \" + str(self.hero.get_score()), 130, 7, 16, \"#ffd166\")\n        screen.text(\"Coins left: \" + str(self.coins_left()), 300, 7, 16, \"white\")\n        if self.state != \"play\":\n            screen.rect(140, 125, 360, 110, \"#0b1020\")\n        if self.state == \"win\":\n            screen.text(\"YOU WIN!\", 320, 150, 40, \"#ffd166\", \"center\")\n        if self.state == \"lose\":\n            screen.text(\"GAME OVER\", 320, 150, 40, \"#ef233c\", \"center\")\n        if self.state != \"play\":\n            screen.text(\"Enter = play again\", 320, 200, 18, \"white\", \"center\")",
   "hide": {
    "ru": "Рисует полоску здоровья, счёт, число монет и надписи YOU WIN / GAME OVER. Здоровье и очки берёт через геттеры.",
    "kk": "Денсаулық жолағын, есепті, тиын санын және YOU WIN / GAME OVER жазуларын салады. Денсаулық пен ұпайды геттерлер арқылы алады.",
    "en": "Draws the health bar, the score, the coin count and the YOU WIN / GAME OVER texts. Health and score come through getters."
   }
  },
  {
   "code": "\n"
  },
  {
   "code": "TreasureGame().run()",
   "note": {
    "ru": "Последняя строка: создаём объект игры и запускаем цикл. Всё, что выше, — только чертежи; ожить они могут только здесь.",
    "kk": "Соңғы жол: ойын объектісін жасап, циклді іске қосамыз. Жоғарыдағының бәрі — тек сызбалар; олар тек осы жерде жанданады.",
    "en": "The last line: create the game object and start the loop. Everything above is only blueprints; they come alive only here."
   }
  }
 ]
};
