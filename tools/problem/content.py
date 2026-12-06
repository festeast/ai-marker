# Содержимое режима «Решение проблемы»: 3 игры × 7 проблем.
# Каждая проблема — ошибка (или недостающий метод) в одном методе класса игры. Ученик видит ошибку
# в игре, получает «сломанный» метод в блоках и исправляет его. Тесты проверяют только этот метод.
#
# Для каждой проблемы:
#   cls, method, params      — какой метод чинить
#   bug / ref                — «сломанный» метод и решение учителя (Python, def на верхнем уровне)
#   bug_b / ref_b            — те же методы в блоках (DSL из blocks.py); bug_b = None — пустой метод
#   values / sets / attrs / calls — что есть в блоках этой проблемы
#   deps                     — правильные версии других методов, которые нужны тестам
#   tests                    — [(название {ru,kk,en}, код теста)] — код печатает результат
#   title / story / goal / hint — тексты {ru, kk, en}
from blocks import *

# ------------------------------------------------------------------ Tower Defense
TD_LOGIC = '''
class Player:
    def __init__(self, gold=100, lives=10):
        self.gold = gold
        self.lives = lives
        self.kills = 0

#@td1
#@td3
#@td5


class Enemy:
    def __init__(self, x, y, hp=30, speed=40, reward=5):
        self.x = x
        self.y = y
        self.hp = hp
        self.max_hp = hp
        self.speed = speed
        self.reward = reward

#@td2

    def is_dead(self):
        return self.hp <= 0

    def move(self, dt):
        self.x = self.x + self.speed * dt


class Tower:
    count = 0

    def __init__(self, x, y, damage=10, radius=90, cost=30):
        self.x = x
        self.y = y
        self.damage = damage
        self.radius = radius
        self.cost = cost
        self.cooldown = 0
        Tower.count = Tower.count + 1

#@td4
#@td6

    def hit(self, enemy):
        enemy.take_damage(self.damage)


class IceTower(Tower):
    def __init__(self, x, y):
        super().__init__(x, y, damage=6, radius=110, cost=50)

#@td7
'''

TD_VIEW = '''
ROAD_Y = 160


class TDGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Tower Defense")
        self.restart()

    def restart(self):
        Tower.count = 0
        self.player = Player(100, 10)
        self.enemies = []
        self.towers = []
        self.shots = []
        self.pops = []
        self.wave = 0
        self.to_spawn = 0
        self.spawn_timer = 0
        self.wave_timer = 2.0
        self.kind = 1
        self.msg = ""
        self.msg_timer = 0
        self.state = "play"

    def say(self, text):
        self.msg = text
        self.msg_timer = 2.5

    def start_wave(self):
        self.wave = self.wave + 1
        self.to_spawn = 4 + self.wave * 2
        self.spawn_timer = 0

    def spawn(self):
        if self.to_spawn == 1 and self.wave % 2 == 0:
            e = Enemy(-30, ROAD_Y + 2, hp=60 + self.wave * 20, speed=28, reward=25)
            e.boss = True
        else:
            e = Enemy(-30, ROAD_Y + 8, hp=20 + self.wave * 8, speed=40 + self.wave * 4, reward=5)
            e.boss = False
        self.enemies.append(e)

    def place(self, mx, my):
        if ROAD_Y - 24 < my < ROAD_Y + 56 or my < 44:
            self.say("Build next to the road, not on it")
            return
        for t in self.towers:
            if abs(t.x - (mx - 16)) < 30 and abs(t.y - (my - 16)) < 30:
                return
        if self.kind == 1:
            t = Tower(mx - 16, my - 16)
        else:
            t = IceTower(mx - 16, my - 16)
        ok = self.player.buy(t)
        if ok is None:
            self.say("buy() returned nothing")
        elif ok:
            self.towers.append(t)
        else:
            self.say("Not enough gold")

    def update(self, dt):
        if self.state != "play":
            if self.pressed("enter"):
                self.restart()
            return
        self.time = self.time + dt
        self.msg_timer = max(0, self.msg_timer - dt)
        if self.pressed("1"):
            self.kind = 1
        if self.pressed("2"):
            self.kind = 2
        mx, my, clicked = self.mouse()
        if clicked:
            self.place(mx, my)
        if self.to_spawn == 0 and len(self.enemies) == 0:
            if self.wave >= 6:
                self.state = "win"
                return
            self.wave_timer = self.wave_timer - dt
            if self.wave_timer <= 0:
                self.start_wave()
                self.wave_timer = 3.0
        if self.to_spawn > 0:
            self.spawn_timer = self.spawn_timer - dt
            if self.spawn_timer <= 0:
                self.spawn()
                self.to_spawn = self.to_spawn - 1
                self.spawn_timer = 0.9
        for e in list(self.enemies):
            e.move(dt)
            if e.x > 600:
                self.enemies.remove(e)
                self.player.lives = self.player.lives - 1
        for t in self.towers:
            t.cooldown = max(0, t.cooldown - dt)
            if t.cooldown > 0:
                continue
            target = t.choose_target(list(self.enemies))
            if target is not None and target in self.enemies:
                t.hit(target)
                self.shots.append([t.x + 16, t.y + 16, target.x + 12, target.y + 12, 0.12, isinstance(t, IceTower)])
                t.cooldown = 0.6
        for e in list(self.enemies):
            if e.is_dead():
                self.enemies.remove(e)
                self.player.earn(e)
                self.pops.append([e.x, e.y, e.hp, 1.2])
        for s in self.shots:
            s[4] = s[4] - dt
        self.shots = [s for s in self.shots if s[4] > 0]
        for p in self.pops:
            p[3] = p[3] - dt
            p[1] = p[1] - 20 * dt
        self.pops = [p for p in self.pops if p[3] > 0]
        if self.player.lives <= 0:
            self.state = "lose"

    def draw(self):
        s = self.screen
        s.clear("#2d6a4f")
        s.rect(0, ROAD_Y, 640, 40, "#b08968")
        s.rect(600, ROAD_Y - 10, 40, 60, "#6c757d")
        s.text("BASE", 620, ROAD_Y + 14, 12, "white", "center")
        mx, my, c = self.mouse()
        for t in self.towers:
            ice = isinstance(t, IceTower)
            s.rect(t.x, t.y, 32, 32, "#90e0ef" if ice else "#adb5bd")
            s.rect(t.x + 10, t.y - 6, 12, 12, "#0077b6" if ice else "#495057")
            if abs(mx - (t.x + 16)) < 16 and abs(my - (t.y + 16)) < 16:
                s.circle(t.x + 16, t.y + 16, 3, "white")
                for e in self.enemies:
                    if t.in_range(e):
                        s.rect(e.x - 3, e.y - 3, 30, 30, "#ffd166")
        for e in self.enemies:
            s.image("boss" if e.boss else "slime", e.x, e.y, 24 if not e.boss else 32, 24 if not e.boss else 32)
            w = 24 * e.hp / max(1, e.max_hp)
            s.rect(e.x, e.y - 6, 24, 4, "#333")
            s.rect(e.x, e.y - 6, w, 4, "#ef233c")
            if e.speed < 20:
                s.text("*", e.x + 8, e.y - 18, 12, "#90e0ef")
        for sh in self.shots:
            s.line(sh[0], sh[1], sh[2], sh[3], "#90e0ef" if sh[5] else "#ffd166", 3)
        for p in self.pops:
            s.text("hp " + str(p[2]), p[0], p[1], 12, "#ff4d6d" if p[2] < 0 else "white")
        self.draw_ui(s)

    def draw_ui(self, s):
        pl = self.player
        s.rect(0, 0, 640, 30, "#0b1020")
        s.text("Gold: " + str(pl.gold), 10, 7, 16, "#ffd166" if pl.gold >= 0 else "#ff4d6d")
        s.text("Lives: " + str(pl.lives), 150, 7, 16, "#ef233c")
        s.text("Wave: " + str(self.wave) + "/6", 270, 7, 16, "white")
        s.text("Kills: " + str(pl.kills), 400, 7, 16, "white")
        y = 330
        for k in [1, 2]:
            cost = 30 if k == 1 else 50
            can = pl.can_afford(cost)
            col = "#2b9348" if can else "#9d0208"
            if can is None:
                col = "#6c757d"
            s.rect(10 + (k - 1) * 170, y, 160, 24, col if self.kind == k else "#1b263b")
            s.text(str(k) + ": " + ("Tower 30" if k == 1 else "Ice tower 50"), 18 + (k - 1) * 170, y + 4, 14, col if self.kind != k else "white")
        s.text("click = build", 360, y + 4, 14, "#dee2e6")
        if self.msg_timer > 0:
            s.rect(140, 50, 360, 30, "#0b1020")
            s.text(self.msg, 320, 57, 14, "#ffd166", "center")
        if self.state != "play":
            s.rect(140, 125, 360, 110, "#0b1020")
            s.text("YOU WIN!" if self.state == "win" else "GAME OVER", 320, 150, 36, "#ffd166" if self.state == "win" else "#ef233c", "center")
            s.text("Enter = play again", 320, 200, 18, "white", "center")


TDGame().run()
'''

E = dict  # короткая запись текстов {ru, kk, en}

TD = dict(
    id='td', sprite='boss',
    title=E(ru='Tower Defense', kk='Tower Defense', en='Tower Defense'),
    about=E(ru='Враги идут по дороге к базе. Игрок ставит башни (клик мышью; 1 — обычная, 2 — ледяная), башни стреляют сами. Нужно выстоять 6 волн.',
            kk='Жаулар жолмен базаға қарай жүреді. Ойыншы мұнара қояды (тышқанмен басу; 1 — қарапайым, 2 — мұзды), мұнаралар өздері атады. 6 толқынға төтеп беру керек.',
            en='Enemies walk along the road to the base. The player builds towers (mouse click; 1 = normal, 2 = ice) and the towers shoot by themselves. Survive 6 waves.'),
    logic=TD_LOGIC, view=TD_VIEW,
    problems=[
        dict(n=1, cls='Player', method='can_afford', params=['cost'],
             title=E(ru='Ровно хватает золота', kk='Алтын дәл жетеді', en='Exactly enough gold'),
             story=E(ru='Когда у игрока ровно 30 золота, кнопка «Tower 30» красная: игра думает, что денег не хватает.',
                     kk='Ойыншыда дәл 30 алтын болғанда «Tower 30» батырмасы қызыл: ойын ақша жетпейді деп ойлайды.',
                     en='When the player has exactly 30 gold, the "Tower 30" button is red: the game thinks there is not enough money.'),
             goal=E(ru='can_afford(cost) возвращает True, если золота столько же или больше, чем cost. Иначе False.',
                    kk='can_afford(cost) алтын cost-қа тең немесе одан көп болса True, әйтпесе False қайтарады.',
                    en='can_afford(cost) returns True if the gold is equal to or greater than cost, otherwise False.'),
             hint=E(ru='Посмотрите на знак сравнения. «Хватает» — это «больше или равно».',
                    kk='Салыстыру белгісіне қараңыз. «Жетеді» — «үлкен немесе тең».',
                    en='Look at the comparison sign. "Enough" means "greater than or equal".'),
             values=['self', 'self.gold', 'cost'], sets=[], attrs=[], calls=[],
             bug='def can_afford(self, cost):\n    return self.gold > cost\n',
             ref='def can_afford(self, cost):\n    return self.gold >= cost\n',
             bug_b=[ret(cmp('GT', get('self.gold'), get('cost')))],
             ref_b=[ret(cmp('GTE', get('self.gold'), get('cost')))],
             deps='',
             tests=[
                 (E(ru='50 золота, цена 30 → можно', kk='50 алтын, бағасы 30 → болады', en='50 gold, price 30 → yes'),
                  'p = Player(gold=50)\nprint(p.can_afford(30))'),
                 (E(ru='30 золота, цена 30 → можно (ровно)', kk='30 алтын, бағасы 30 → болады (дәл)', en='30 gold, price 30 → yes (exactly)'),
                  'p = Player(gold=30)\nprint(p.can_afford(30))'),
                 (E(ru='20 золота, цена 30 → нельзя', kk='20 алтын, бағасы 30 → болмайды', en='20 gold, price 30 → no'),
                  'p = Player(gold=20)\nprint(p.can_afford(30))'),
             ]),
        dict(n=2, cls='Enemy', method='take_damage', params=['amount'],
             title=E(ru='Здоровье в минус', kk='Денсаулық минусқа кетеді', en='Health below zero'),
             story=E(ru='Когда врага добивают, над ним видно «hp -4» или «hp -15»: здоровье уходит ниже нуля.',
                     kk='Жау жеңілгенде үстінде «hp -4» немесе «hp -15» көрінеді: денсаулық нөлден төмен түседі.',
                     en='When an enemy is defeated you see "hp -4" or "hp -15" above it: health goes below zero.'),
             goal=E(ru='take_damage(amount) уменьшает self.hp на amount, но здоровье не может стать меньше 0.',
                    kk='take_damage(amount) self.hp-ты amount-қа азайтады, бірақ денсаулық 0-ден аз бола алмайды.',
                    en='take_damage(amount) lowers self.hp by amount, but health can never go below 0.'),
             hint=E(ru='После вычитания проверьте: если self.hp меньше 0 — присвойте 0.',
                    kk='Азайтқаннан кейін тексеріңіз: self.hp 0-ден аз болса — 0 деп қойыңыз.',
                    en='After subtracting, check: if self.hp is less than 0, set it to 0.'),
             values=['self', 'self.hp', 'self.max_hp', 'amount'], sets=['self.hp'], attrs=[], calls=[],
             bug='def take_damage(self, amount):\n    self.hp = self.hp - amount\n',
             ref='def take_damage(self, amount):\n    self.hp = self.hp - amount\n    if self.hp < 0:\n        self.hp = 0\n',
             bug_b=[setx('self.hp', arith('MINUS', get('self.hp'), get('amount')))],
             ref_b=[setx('self.hp', arith('MINUS', get('self.hp'), get('amount'))),
                    if_(cmp('LT', get('self.hp'), num(0)), [setx('self.hp', num(0))])],
             deps='',
             tests=[
                 (E(ru='30 hp, урон 10 → 20', kk='30 hp, зақым 10 → 20', en='30 hp, damage 10 → 20'),
                  'e = Enemy(0, 0, hp=30)\ne.take_damage(10)\nprint(e.hp)'),
                 (E(ru='30 hp, урон 40 → 0, не −10', kk='30 hp, зақым 40 → 0, −10 емес', en='30 hp, damage 40 → 0, not −10'),
                  'e = Enemy(0, 0, hp=30)\ne.take_damage(40)\nprint(e.hp)'),
                 (E(ru='Два удара 10 и 5 → 15', kk='Екі соққы 10 және 5 → 15', en='Two hits 10 and 5 → 15'),
                  'e = Enemy(0, 0, hp=30)\ne.take_damage(10)\ne.take_damage(5)\nprint(e.hp)'),
                 (E(ru='Удары 25 и 25 → 0', kk='Соққылар 25 және 25 → 0', en='Hits 25 and 25 → 0'),
                  'e = Enemy(0, 0, hp=30)\ne.take_damage(25)\ne.take_damage(25)\nprint(e.hp)'),
             ]),
        dict(n=3, cls='Player', method='earn', params=['enemy'],
             title=E(ru='Награда за врага', kk='Жау үшін сыйақы', en='Reward for an enemy'),
             story=E(ru='За любого врага дают 5 золота, даже за босса, у которого награда 25. А счётчик Kills всегда 0.',
                     kk='Кез келген жау үшін 5 алтын береді, тіпті сыйақысы 25 болатын босс үшін де. Ал Kills санағышы әрқашан 0.',
                     en='Every enemy gives 5 gold, even the boss whose reward is 25. And the Kills counter is always 0.'),
             goal=E(ru='earn(enemy) прибавляет к self.gold награду этого врага (enemy.reward) и увеличивает self.kills на 1.',
                    kk='earn(enemy) self.gold-қа осы жаудың сыйақысын (enemy.reward) қосады және self.kills-ті 1-ге арттырады.',
                    en='earn(enemy) adds this enemy\'s reward (enemy.reward) to self.gold and increases self.kills by 1.'),
             hint=E(ru='Число 5 написано «намертво». Возьмите награду у объекта enemy. И не забудьте второй блок для kills.',
                    kk='5 саны қатаң жазылған. Сыйақыны enemy объектісінен алыңыз. kills үшін екінші блокты ұмытпаңыз.',
                    en='The number 5 is hard-coded. Take the reward from the enemy object. And add a second block for kills.'),
             values=['self', 'self.gold', 'self.kills', 'enemy', 'enemy.reward'], sets=['self.gold', 'self.kills'], attrs=[], calls=[],
             bug='def earn(self, enemy):\n    self.gold = self.gold + 5\n',
             ref='def earn(self, enemy):\n    self.gold = self.gold + enemy.reward\n    self.kills = self.kills + 1\n',
             bug_b=[setx('self.gold', arith('ADD', get('self.gold'), num(5)))],
             ref_b=[setx('self.gold', arith('ADD', get('self.gold'), get('enemy.reward'))),
                    change('self.kills', num(1))],
             deps='',
             tests=[
                 (E(ru='Обычный враг (5) → 105 золота, 1 победа', kk='Қарапайым жау (5) → 105 алтын, 1 жеңіс', en='Normal enemy (5) → 105 gold, 1 kill'),
                  'p = Player(gold=100)\np.earn(Enemy(0, 0, reward=5))\nprint(p.gold, p.kills)'),
                 (E(ru='Босс (25) → 125 золота', kk='Босс (25) → 125 алтын', en='Boss (25) → 125 gold'),
                  'p = Player(gold=100)\np.earn(Enemy(0, 0, reward=25))\nprint(p.gold, p.kills)'),
                 (E(ru='Два врага (5 и 25) → 130, 2 победы', kk='Екі жау (5 және 25) → 130, 2 жеңіс', en='Two enemies (5 and 25) → 130, 2 kills'),
                  'p = Player(gold=100)\np.earn(Enemy(0, 0, reward=5))\np.earn(Enemy(0, 0, reward=25))\nprint(p.gold, p.kills)'),
             ]),
        dict(n=4, cls='Tower', method='in_range', params=['enemy'],
             title=E(ru='Радиус башни', kk='Мұнараның радиусы', en='Tower radius'),
             story=E(ru='Наведите мышь на башню: жёлтым подсвечены враги «в радиусе». Башня далеко над дорогой всё равно считает их близкими — она смотрит только на x.',
                     kk='Тышқанды мұнараға апарыңыз: «радиустағы» жаулар сарымен белгіленеді. Жолдан алыс тұрған мұнара да оларды жақын санайды — ол тек x-ке қарайды.',
                     en='Hover over a tower: enemies "in range" are highlighted yellow. A tower far above the road still thinks they are close: it only looks at x.'),
             goal=E(ru='in_range(enemy) возвращает True, если расстояние от башни до врага не больше self.radius. Считайте по x и по y: dx² + dy² ≤ radius².',
                    kk='in_range(enemy) мұнарадан жауға дейінгі қашықтық self.radius-тан аспаса True қайтарады. x және y бойынша есептеңіз: dx² + dy² ≤ radius².',
                    en='in_range(enemy) returns True if the distance from the tower to the enemy is not more than self.radius. Use both x and y: dx² + dy² ≤ radius².'),
             hint=E(ru='dx = enemy.x − self.x, dy = enemy.y − self.y. Возведите в квадрат блоком «^ 2» и сложите. Сравните с self.radius ^ 2.',
                    kk='dx = enemy.x − self.x, dy = enemy.y − self.y. «^ 2» блогымен квадратқа шығарып, қосыңыз. self.radius ^ 2-мен салыстырыңыз.',
                    en='dx = enemy.x − self.x, dy = enemy.y − self.y. Square them with "^ 2" and add. Compare with self.radius ^ 2.'),
             values=['self', 'self.x', 'self.y', 'self.radius', 'enemy', 'enemy.x', 'enemy.y'], sets=[], attrs=[], calls=[],
             bug='def in_range(self, enemy):\n    return abs(enemy.x - self.x) <= self.radius\n',
             ref='def in_range(self, enemy):\n    return (enemy.x - self.x) ** 2 + (enemy.y - self.y) ** 2 <= self.radius ** 2\n',
             bug_b=[ret(cmp('LTE', absv(arith('MINUS', get('enemy.x'), get('self.x'))), get('self.radius')))],
             ref_b=[ret(cmp('LTE', arith('ADD', arith('POWER', arith('MINUS', get('enemy.x'), get('self.x')), num(2)),
                                          arith('POWER', arith('MINUS', get('enemy.y'), get('self.y')), num(2))),
                            arith('POWER', get('self.radius'), num(2))))],
             deps='',
             tests=[
                 (E(ru='Враг в 50 px справа → да', kk='Жау оңда 50 px → иә', en='Enemy 50 px to the right → yes'),
                  't = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(50, 0)))'),
                 (E(ru='Ровно на границе (90) → да', kk='Дәл шекарада (90) → иә', en='Exactly on the edge (90) → yes'),
                  't = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(90, 0)))'),
                 (E(ru='Прямо под башней, но в 200 px → нет', kk='Мұнараның дәл астында, бірақ 200 px → жоқ', en='Straight below, but 200 px away → no'),
                  't = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(0, 200)))'),
                 (E(ru='По диагонали 60 и 80 (это 100) → нет', kk='Диагональ 60 және 80 (бұл 100) → жоқ', en='Diagonal 60 and 80 (that is 100) → no'),
                  't = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(60, 80)))'),
                 (E(ru='По диагонали −60 и −60 (≈85) → да', kk='Диагональ −60 және −60 (≈85) → иә', en='Diagonal −60 and −60 (≈85) → yes'),
                  't = Tower(0, 0, radius=90)\nprint(t.in_range(Enemy(-60, -60)))'),
             ]),
        dict(n=5, cls='Player', method='buy', params=['tower'],
             title=E(ru='Покупка в долг', kk='Қарызға сатып алу', en='Buying on credit'),
             story=E(ru='Башни можно ставить, даже когда денег нет: золото уходит в минус (Gold: −40).',
                     kk='Ақша болмаса да мұнара қоюға болады: алтын минусқа кетеді (Gold: −40).',
                     en='You can build towers with no money: gold goes negative (Gold: −40).'),
             goal=E(ru='buy(tower): если золота хватает (вызовите self.can_afford(tower.cost)), отнимите tower.cost и верните True. Иначе ничего не меняйте и верните False.',
                    kk='buy(tower): алтын жетсе (self.can_afford(tower.cost) шақырыңыз), tower.cost-ты алып тастап, True қайтарыңыз. Әйтпесе ештеңе өзгертпей, False қайтарыңыз.',
                    en='buy(tower): if there is enough gold (call self.can_afford(tower.cost)), subtract tower.cost and return True. Otherwise change nothing and return False.'),
             hint=E(ru='Нужен блок «если … иначе». Проверку не пишите заново: у игрока уже есть метод can_afford.',
                    kk='«егер … әйтпесе» блогы керек. Тексеруді қайта жазбаңыз: ойыншыда can_afford әдісі бар.',
                    en='You need an "if … else" block. Do not write the check again: the player already has can_afford.'),
             values=['self', 'self.gold', 'tower', 'tower.cost'], sets=['self.gold'], attrs=[], calls=[('can_afford', 1)],
             bug='def buy(self, tower):\n    self.gold = self.gold - tower.cost\n    return True\n',
             ref='def buy(self, tower):\n    if self.can_afford(tower.cost):\n        self.gold = self.gold - tower.cost\n        return True\n    return False\n',
             bug_b=[setx('self.gold', arith('MINUS', get('self.gold'), get('tower.cost'))), ret(TRUE)],
             ref_b=[if_(call('can_afford', get('self'), [get('tower.cost')]),
                        [setx('self.gold', arith('MINUS', get('self.gold'), get('tower.cost'))), ret(TRUE)]),
                    ret(FALSE)],
             deps='Player.can_afford = lambda self, cost: not (self.gold < cost)\n',
             tests=[
                 (E(ru='100 золота, башня 30 → True, осталось 70', kk='100 алтын, мұнара 30 → True, 70 қалды', en='100 gold, tower 30 → True, 70 left'),
                  'p = Player(gold=100)\nprint(p.buy(Tower(0, 0, cost=30)), p.gold)'),
                 (E(ru='20 золота, башня 30 → False, золото не меняется', kk='20 алтын, мұнара 30 → False, алтын өзгермейді', en='20 gold, tower 30 → False, gold unchanged'),
                  'p = Player(gold=20)\nprint(p.buy(Tower(0, 0, cost=30)), p.gold)'),
                 (E(ru='Ровно 30 → True, осталось 0', kk='Дәл 30 → True, 0 қалды', en='Exactly 30 → True, 0 left'),
                  'p = Player(gold=30)\nprint(p.buy(Tower(0, 0, cost=30)), p.gold)'),
                 (E(ru='50 золота, две башни по 30 → вторую нельзя', kk='50 алтын, 30-дан екі мұнара → екіншісі болмайды', en='50 gold, two towers of 30 → the second one fails'),
                  'p = Player(gold=50)\na = p.buy(Tower(0, 0, cost=30))\nb = p.buy(Tower(0, 0, cost=30))\nprint(a, b, p.gold)'),
             ]),
        dict(n=6, cls='Tower', method='choose_target', params=['enemies'],
             title=E(ru='Выбор цели', kk='Нысананы таңдау', en='Choosing a target'),
             story=E(ru='Башни стреляют в первого врага в списке, даже если он на другом конце карты. Выстрелы летят через всё поле.',
                     kk='Мұнаралар тізімдегі бірінші жауға атады, ол картаның арғы шетінде болса да. Оқтар бүкіл алаң арқылы ұшады.',
                     en='Towers shoot the first enemy in the list, even if it is on the other side of the map. Shots fly across the whole field.'),
             goal=E(ru='choose_target(enemies) возвращает врага, который в радиусе башни (self.in_range(e)) и прошёл дальше всех (самый большой x). Если в радиусе никого нет — None.',
                    kk='choose_target(enemies) мұнара радиусындағы (self.in_range(e)) және ең алысқа жеткен (x ең үлкен) жауды қайтарады. Радиуста ешкім болмаса — None.',
                    en='choose_target(enemies) returns the enemy that is in range (self.in_range(e)) and has gone the furthest (largest x). If nobody is in range, None.'),
             hint=E(ru='Заведите переменную best = None. Переберите врагов циклом «для каждого». Если враг в радиусе и (best пустой или x врага больше x у best) — запомните его в best. После цикла верните best.',
                    kk='best = None айнымалысын жасаңыз. Жауларды «әрбір үшін» циклімен қараңыз. Жау радиуста және (best бос немесе жаудың x-і best-тің x-інен үлкен) болса — оны best-ке сақтаңыз. Циклден кейін best қайтарыңыз.',
                    en='Make a variable best = None. Loop over the enemies with "for each". If the enemy is in range and (best is empty or its x is bigger than best\'s x), remember it in best. After the loop return best.'),
             values=['self', 'enemies'], sets=[], attrs=['x', 'y', 'hp'], calls=[('in_range', 1)], loops=True,
             bug='def choose_target(self, enemies):\n    for e in enemies:\n        return e\n    return None\n',
             ref='def choose_target(self, enemies):\n    best = None\n    for e in enemies:\n        if self.in_range(e) and (best is None or e.x > best.x):\n            best = e\n    return best\n',
             bug_b=[foreach('e', get('enemies'), [ret(var('e'))]), ret(NONE)],
             ref_b=[setv('best', NONE),
                    foreach('e', get('enemies'), [
                        if_(logic('AND', call('in_range', get('self'), [var('e')]),
                                  logic('OR', cmp('EQ', var('best'), NONE), cmp('GT', attr('x', var('e')), attr('x', var('best'))))),
                            [setv('best', var('e'))])]),
                    ret(var('best'))],
             deps='Tower.in_range = lambda self, e: (e.x - self.x) ** 2 + (e.y - self.y) ** 2 <= self.radius * self.radius\n',
             tests=[
                 (E(ru='Врагов нет → None', kk='Жау жоқ → None', en='No enemies → None'),
                  't = Tower(300, 100)\nr = t.choose_target([])\nprint(r.x if r else None)'),
                 (E(ru='Единственный враг далеко → None', kk='Жалғыз жау алыста → None', en='The only enemy is far away → None'),
                  't = Tower(300, 100)\nr = t.choose_target([Enemy(0, 100)])\nprint(r.x if r else None)'),
                 (E(ru='Двое в радиусе → тот, у кого x больше (320)', kk='Екеуі радиуста → x-і үлкені (320)', en='Two in range → the one with bigger x (320)'),
                  't = Tower(300, 100)\nr = t.choose_target([Enemy(250, 100), Enemy(320, 100)])\nprint(r.x if r else None)'),
                 (E(ru='Дальний (600) вне радиуса → 380', kk='Алыстағы (600) радиустан тыс → 380', en='The far one (600) is out of range → 380'),
                  't = Tower(300, 100)\nr = t.choose_target([Enemy(600, 100), Enemy(250, 100), Enemy(380, 100)])\nprint(r.x if r else None)'),
             ]),
        dict(n=7, cls='IceTower', method='hit', params=['enemy'], override=True,
             title=E(ru='Ледяная башня', kk='Мұзды мұнара', en='Ice tower'),
             story=E(ru='Ледяная башня стоит 50, а не 30, но работает как обычная: враги не замедляются (нет снежинки *).',
                     kk='Мұзды мұнара 30 емес, 50 тұрады, бірақ қарапайым сияқты жұмыс істейді: жаулар баяуламайды (* қар ұшқыны жоқ).',
                     en='The ice tower costs 50 instead of 30 but works like a normal one: enemies do not slow down (no * snowflake).'),
             goal=E(ru='IceTower — наследник Tower. Переопределите hit(enemy): нанесите урон как обычно (enemy.take_damage(self.damage)) и, если скорость врага больше 10, уменьшите её в 2 раза.',
                    kk='IceTower — Tower-дің мұрагері. hit(enemy) әдісін қайта анықтаңыз: әдеттегідей зақым келтіріңіз (enemy.take_damage(self.damage)) және жаудың жылдамдығы 10-нан көп болса, оны 2 есе азайтыңыз.',
                    en='IceTower inherits from Tower. Override hit(enemy): deal damage as usual (enemy.take_damage(self.damage)) and, if the enemy\'s speed is more than 10, halve it.'),
             hint=E(ru='Это полиморфизм: у Tower свой hit, у IceTower свой. Первый блок уже есть, добавьте «если enemy.speed > 10 → enemy.speed = enemy.speed / 2».',
                    kk='Бұл полиморфизм: Tower-де өз hit-і, IceTower-де өзінікі. Бірінші блок бар, «егер enemy.speed > 10 → enemy.speed = enemy.speed / 2» қосыңыз.',
                    en='This is polymorphism: Tower has its hit, IceTower has its own. The first block is there; add "if enemy.speed > 10 → enemy.speed = enemy.speed / 2".'),
             values=['self', 'self.damage', 'enemy', 'enemy.speed', 'enemy.hp'], sets=['enemy.speed'], attrs=[], calls=[('take_damage', 1)],
             bug='def hit(self, enemy):\n    enemy.take_damage(self.damage)\n',
             ref='def hit(self, enemy):\n    enemy.take_damage(self.damage)\n    if enemy.speed > 10:\n        enemy.speed = enemy.speed / 2\n',
             bug_b=[do('take_damage', get('enemy'), [get('self.damage')])],
             ref_b=[do('take_damage', get('enemy'), [get('self.damage')]),
                    if_(cmp('GT', get('enemy.speed'), num(10)), [setx('enemy.speed', arith('DIVIDE', get('enemy.speed'), num(2)))])],
             deps='def _td_take(self, amount):\n    self.hp = max(0, self.hp - amount)\nEnemy.take_damage = _td_take\n',
             tests=[
                 (E(ru='Один удар: hp 30 → 24, скорость 40 → 20', kk='Бір соққы: hp 30 → 24, жылдамдық 40 → 20', en='One hit: hp 30 → 24, speed 40 → 20'),
                  'e = Enemy(0, 0, hp=30, speed=40)\nIceTower(0, 0).hit(e)\nprint(e.hp, e.speed)'),
                 (E(ru='Три удара: скорость 40 → 20 → 10 → 10', kk='Үш соққы: жылдамдық 40 → 20 → 10 → 10', en='Three hits: speed 40 → 20 → 10 → 10'),
                  'e = Enemy(0, 0, hp=30, speed=40)\nt = IceTower(0, 0)\nt.hit(e)\nt.hit(e)\nt.hit(e)\nprint(e.hp, e.speed)'),
                 (E(ru='Медленный враг (8) не замедляется', kk='Баяу жау (8) баяуламайды', en='A slow enemy (8) is not slowed'),
                  'e = Enemy(0, 0, hp=30, speed=8)\nIceTower(0, 0).hit(e)\nprint(e.hp, e.speed)'),
                 (E(ru='Обычная башня Tower по-прежнему не замедляет', kk='Қарапайым Tower бұрынғыдай баяулатпайды', en='A normal Tower still does not slow'),
                  'e = Enemy(0, 0, hp=30, speed=40)\nTower(0, 0).hit(e)\nprint(e.hp, e.speed)'),
             ]),
    ])

# ------------------------------------------------------------------ Racing
RC_LOGIC = '''
class Track:
    def __init__(self, length=1000, laps=3):
        self.length = length
        self.laps = laps


class Car:
    def __init__(self, name, power=20, max_speed=200, fuel=100):
        self.name = name
        self.power = power
        self.max_speed = max_speed
        self.fuel = fuel
        self.speed = 0
        self.distance = 0
        self.lap = 0

#@rc1
#@rc2
#@rc3
#@rc4
#@rc5

    def progress(self, track):
        return self.lap * track.length + self.distance


class TurboCar(Car):
    def __init__(self, name):
        super().__init__(name, power=25, max_speed=240)
        self.turbo = 3

#@rc7


class Race:
    def __init__(self, track, cars):
        self.track = track
        self.cars = cars

#@rc6
'''

RC_VIEW = '''
LANES = [90, 170, 250]
COLORS = ["#4cc9f0", "#f72585", "#ffd166"]


class RaceGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Racing")
        self.restart()

    def restart(self):
        self.track = Track(1000, 3)
        self.me = Car("You", power=20, max_speed=220, fuel=100)
        self.bot = Car("Bot", power=12, max_speed=170, fuel=100)
        self.turbo = TurboCar("Turbo")
        self.turbo.max_speed = 205
        self.race = Race(self.track, [self.me, self.bot, self.turbo])
        self.start = 2.0
        self.tick = 0
        self.order = []
        self.state = "play"

    def update(self, dt):
        if self.state != "play":
            if self.pressed("enter"):
                self.restart()
            return
        if self.start > 0:
            self.start = self.start - dt
            return
        self.time = self.time + dt
        self.tick = self.tick + dt
        if self.tick >= 0.1:
            self.tick = 0
            if self.key("up") and self.me.has_fuel():
                self.me.accelerate()
            elif self.key("down"):
                self.me.brake()
            for c in [self.bot, self.turbo]:
                if c in self.order:
                    c.speed = max(0, c.speed - 20)
                elif c.has_fuel():
                    c.accelerate()
        if not self.key("up") and not self.key("down"):
            self.me.speed = max(0, self.me.speed - 30 * dt) if self.me.speed > 0 else self.me.speed
        for c in self.race.cars:
            c.move(self.track, dt)
            c.fuel = max(0, c.fuel - abs(c.speed) * dt * 0.02)
            if c not in self.order and c.finished(self.track):
                self.order.append(c)
        if self.me in self.order:
            self.state = "win" if self.order[0] is self.me else "lose"

    def car_x(self, c):
        return 40 + c.distance / self.track.length * 540

    def draw(self):
        s = self.screen
        s.clear("#343a40")
        for y in LANES:
            s.rect(0, y - 8, 640, 48, "#495057")
        s.rect(40, 70, 4, 220, "white")
        s.rect(580, 70, 4, 220, "#ffd166")
        s.text("START / FINISH", 40, 52, 12, "white")
        for i, c in enumerate(self.race.cars):
            x = self.car_x(c)
            y = LANES[i]
            s.rect(x - 30, y, 34, 18, COLORS[i])
            s.rect(x - 26, y + 3, 10, 12, "#0b1020")
            s.circle(x - 24, y + 20, 4, "black")
            s.circle(x - 2, y + 20, 4, "black")
            s.text(c.name + "  lap " + str(c.lap) + "/" + str(self.track.laps), 8, y + 24, 12, COLORS[i])
            s.rect(500, y + 26, 60, 6, "#212529")
            s.rect(500, y + 26, max(0, c.fuel) * 0.6, 6, "#80ed99")
            s.text("fuel", 568, y + 22, 10, "#80ed99")
        self.draw_ui(s)

    def draw_ui(self, s):
        s.rect(0, 0, 640, 30, "#0b1020")
        s.text("Speed: " + str(int(self.me.speed)), 10, 7, 16, "#ff4d6d" if self.me.speed > self.me.max_speed or self.me.speed < 0 else "white")
        s.text("Fuel: " + str(int(self.me.fuel)), 170, 7, 16, "#80ed99")
        lead = self.race.leader()
        s.text("Leader: " + (lead.name if lead is not None else "?"), 320, 7, 16, "#ffd166")
        s.text("up = gas, down = brake", 320, 335, 14, "#dee2e6", "center")
        if self.start > 0:
            s.text(str(int(self.start) + 1), 320, 150, 48, "white", "center")
        if self.state != "play":
            s.rect(140, 125, 360, 110, "#0b1020")
            s.text("YOU WIN!" if self.state == "win" else "YOU LOSE", 320, 150, 36, "#ffd166" if self.state == "win" else "#ef233c", "center")
            s.text("Enter = race again", 320, 200, 18, "white", "center")


RaceGame().run()
'''

RC = dict(
    id='rc', sprite='key',
    title=E(ru='Racing Game', kk='Racing Game', en='Racing Game'),
    about=E(ru='Три машины едут 3 круга. Игрок жмёт ↑ (газ) и ↓ (тормоз), у машин кончается бензин, у TurboCar есть турбо. Нужно приехать первым.',
            kk='Үш көлік 3 айналым жүреді. Ойыншы ↑ (газ) және ↓ (тежегіш) басады, көліктердің бензині таусылады, TurboCar-да турбо бар. Бірінші келу керек.',
            en='Three cars race 3 laps. The player presses ↑ (gas) and ↓ (brake), cars run out of fuel, the TurboCar has turbo. Finish first.'),
    logic=RC_LOGIC, view=RC_VIEW,
    problems=[
        dict(n=1, cls='Car', method='has_fuel', params=[],
             title=E(ru='Едет без бензина', kk='Бензинсіз жүреді', en='Driving with no fuel'),
             story=E(ru='Бензин кончился (Fuel: 0), а машина всё равно разгоняется по ↑.',
                     kk='Бензин таусылды (Fuel: 0), бірақ көлік ↑ басқанда бәрібір үдейді.',
                     en='Fuel is empty (Fuel: 0) but the car still speeds up when you press ↑.'),
             goal=E(ru='has_fuel() возвращает True, только если бензина больше 0.',
                    kk='has_fuel() бензин 0-ден көп болғанда ғана True қайтарады.',
                    en='has_fuel() returns True only if fuel is more than 0.'),
             hint=E(ru='Сейчас стоит «≥ 0», поэтому при 0 тоже True. Нужно строго «больше».',
                    kk='Қазір «≥ 0» тұр, сондықтан 0 болғанда да True. Қатаң «үлкен» керек.',
                    en='Now it says "≥ 0", so 0 also gives True. You need strictly "greater".'),
             values=['self', 'self.fuel'], sets=[], attrs=[], calls=[],
             bug='def has_fuel(self):\n    return self.fuel >= 0\n',
             ref='def has_fuel(self):\n    return self.fuel > 0\n',
             bug_b=[ret(cmp('GTE', get('self.fuel'), num(0)))],
             ref_b=[ret(cmp('GT', get('self.fuel'), num(0)))],
             deps='',
             tests=[
                 (E(ru='Бензин 50 → True', kk='Бензин 50 → True', en='Fuel 50 → True'), 'c = Car("a", fuel=50)\nprint(c.has_fuel())'),
                 (E(ru='Бензин 0 → False', kk='Бензин 0 → False', en='Fuel 0 → False'), 'c = Car("a", fuel=0)\nprint(c.has_fuel())'),
                 (E(ru='Бензин 0.5 → True', kk='Бензин 0.5 → True', en='Fuel 0.5 → True'), 'c = Car("a", fuel=0.5)\nprint(c.has_fuel())'),
             ]),
        dict(n=2, cls='Car', method='accelerate', params=[],
             title=E(ru='Быстрее максимума', kk='Шектен жылдам', en='Faster than the maximum'),
             story=E(ru='Если долго держать ↑, скорость растёт без конца: 300, 500, 900 — хотя у машины max_speed = 200.',
                     kk='↑ ұзақ басып тұрса, жылдамдық шексіз өседі: 300, 500, 900 — көліктің max_speed = 200 болса да.',
                     en='If you hold ↑, the speed keeps growing: 300, 500, 900, although the car\'s max_speed is 200.'),
             goal=E(ru='accelerate() прибавляет к self.speed значение self.power, но скорость не может стать больше self.max_speed.',
                    kk='accelerate() self.speed-ке self.power қосады, бірақ жылдамдық self.max_speed-тен аса алмайды.',
                    en='accelerate() adds self.power to self.speed, but the speed can never go above self.max_speed.'),
             hint=E(ru='После прибавления: если self.speed > self.max_speed — присвойте self.max_speed.',
                    kk='Қосқаннан кейін: self.speed > self.max_speed болса — self.max_speed деп қойыңыз.',
                    en='After adding: if self.speed > self.max_speed, set it to self.max_speed.'),
             values=['self', 'self.speed', 'self.power', 'self.max_speed'], sets=['self.speed'], attrs=[], calls=[],
             bug='def accelerate(self):\n    self.speed = self.speed + self.power\n',
             ref='def accelerate(self):\n    self.speed = self.speed + self.power\n    if self.speed > self.max_speed:\n        self.speed = self.max_speed\n',
             bug_b=[setx('self.speed', arith('ADD', get('self.speed'), get('self.power')))],
             ref_b=[setx('self.speed', arith('ADD', get('self.speed'), get('self.power'))),
                    if_(cmp('GT', get('self.speed'), get('self.max_speed')), [setx('self.speed', get('self.max_speed'))])],
             deps='',
             tests=[
                 (E(ru='Один раз → 20', kk='Бір рет → 20', en='Once → 20'), 'c = Car("a", power=20, max_speed=200)\nc.accelerate()\nprint(c.speed)'),
                 (E(ru='10 раз → 200', kk='10 рет → 200', en='10 times → 200'), 'c = Car("a", power=20, max_speed=200)\nfor i in range(10):\n    c.accelerate()\nprint(c.speed)'),
                 (E(ru='15 раз → всё ещё 200', kk='15 рет → әлі де 200', en='15 times → still 200'), 'c = Car("a", power=20, max_speed=200)\nfor i in range(15):\n    c.accelerate()\nprint(c.speed)'),
                 (E(ru='Было 190 → 200, не 210', kk='190 болды → 200, 210 емес', en='Was 190 → 200, not 210'), 'c = Car("a", power=20, max_speed=200)\nc.speed = 190\nc.accelerate()\nprint(c.speed)'),
             ]),
        dict(n=3, cls='Car', method='brake', params=[],
             title=E(ru='Тормоз назад', kk='Тежегіш артқа', en='Brake goes backwards'),
             story=E(ru='Если держать ↓, машина останавливается и едет назад: скорость становится отрицательной.',
                     kk='↓ басып тұрса, көлік тоқтап, артқа жүреді: жылдамдық теріс болады.',
                     en='If you hold ↓, the car stops and then drives backwards: the speed becomes negative.'),
             goal=E(ru='brake() уменьшает self.speed на 30, но скорость не может стать меньше 0.',
                    kk='brake() self.speed-ті 30-ға азайтады, бірақ жылдамдық 0-ден аз бола алмайды.',
                    en='brake() lowers self.speed by 30, but the speed can never go below 0.'),
             hint=E(ru='Та же идея, что и с максимумом, только снизу: если меньше 0 — сделайте 0.',
                    kk='Шекпен бірдей идея, тек төменнен: 0-ден аз болса — 0 қылыңыз.',
                    en='Same idea as the maximum, but from below: if it is less than 0, make it 0.'),
             values=['self', 'self.speed'], sets=['self.speed'], attrs=[], calls=[],
             bug='def brake(self):\n    self.speed = self.speed - 30\n',
             ref='def brake(self):\n    self.speed = self.speed - 30\n    if self.speed < 0:\n        self.speed = 0\n',
             bug_b=[setx('self.speed', arith('MINUS', get('self.speed'), num(30)))],
             ref_b=[setx('self.speed', arith('MINUS', get('self.speed'), num(30))),
                    if_(cmp('LT', get('self.speed'), num(0)), [setx('self.speed', num(0))])],
             deps='',
             tests=[
                 (E(ru='100 → 70', kk='100 → 70', en='100 → 70'), 'c = Car("a")\nc.speed = 100\nc.brake()\nprint(c.speed)'),
                 (E(ru='20 → 0, не −10', kk='20 → 0, −10 емес', en='20 → 0, not −10'), 'c = Car("a")\nc.speed = 20\nc.brake()\nprint(c.speed)'),
                 (E(ru='Стоит (0) → 0', kk='Тұр (0) → 0', en='Standing (0) → 0'), 'c = Car("a")\nc.brake()\nprint(c.speed)'),
             ]),
        dict(n=4, cls='Car', method='move', params=['track', 'dt'],
             title=E(ru='Круги не считаются', kk='Айналымдар саналмайды', en='Laps are not counted'),
             story=E(ru='Машины уезжают за правый край экрана и не возвращаются. Счётчик lap всегда 0.',
                     kk='Көліктер экранның оң жағынан шығып кетеді де, қайтпайды. lap санағышы әрқашан 0.',
                     en='The cars drive off the right edge of the screen and never come back. The lap counter is always 0.'),
             goal=E(ru='move(track, dt) прибавляет к self.distance путь self.speed * dt. Если distance дошла до track.length или больше — отнимите track.length и прибавьте 1 к self.lap.',
                    kk='move(track, dt) self.distance-ке self.speed * dt жолын қосады. distance track.length-ке жетсе немесе асса — track.length-ті алып, self.lap-қа 1 қосыңыз.',
                    en='move(track, dt) adds self.speed * dt to self.distance. If distance reaches track.length or more, subtract track.length and add 1 to self.lap.'),
             hint=E(ru='После первого блока добавьте «если self.distance ≥ track.length» и внутри два блока.',
                    kk='Бірінші блоктан кейін «егер self.distance ≥ track.length» қосып, ішіне екі блок салыңыз.',
                    en='After the first block add "if self.distance ≥ track.length" with two blocks inside.'),
             values=['self', 'self.distance', 'self.speed', 'self.lap', 'track', 'track.length', 'dt'], sets=['self.distance', 'self.lap'], attrs=[], calls=[],
             bug='def move(self, track, dt):\n    self.distance = self.distance + self.speed * dt\n',
             ref='def move(self, track, dt):\n    self.distance = self.distance + self.speed * dt\n    if self.distance >= track.length:\n        self.distance = self.distance - track.length\n        self.lap = self.lap + 1\n',
             bug_b=[setx('self.distance', arith('ADD', get('self.distance'), arith('MULTIPLY', get('self.speed'), get('dt'))))],
             ref_b=[setx('self.distance', arith('ADD', get('self.distance'), arith('MULTIPLY', get('self.speed'), get('dt')))),
                    if_(cmp('GTE', get('self.distance'), get('track.length')),
                        [setx('self.distance', arith('MINUS', get('self.distance'), get('track.length'))), change('self.lap', num(1))])],
             deps='',
             tests=[
                 (E(ru='Скорость 100, 1 секунда → 100 м, круг 0', kk='Жылдамдық 100, 1 секунд → 100 м, айналым 0', en='Speed 100, 1 second → 100 m, lap 0'),
                  'c = Car("a")\nc.speed = 100\nc.move(Track(1000), 1)\nprint(c.distance, c.lap)'),
                 (E(ru='950 + 100 → 50 м, круг 1', kk='950 + 100 → 50 м, айналым 1', en='950 + 100 → 50 m, lap 1'),
                  'c = Car("a")\nc.distance = 950\nc.speed = 100\nc.move(Track(1000), 1)\nprint(c.distance, c.lap)'),
                 (E(ru='Ровно до финиша (900 + 100) → 0 м, круг 1', kk='Мәреге дәл (900 + 100) → 0 м, айналым 1', en='Exactly to the finish (900 + 100) → 0 m, lap 1'),
                  'c = Car("a")\nc.distance = 900\nc.speed = 100\nc.move(Track(1000), 1)\nprint(c.distance, c.lap)'),
                 (E(ru='Полсекунды (dt = 0.5) → 50 м', kk='Жарты секунд (dt = 0.5) → 50 м', en='Half a second (dt = 0.5) → 50 m'),
                  'c = Car("a")\nc.speed = 100\nc.move(Track(1000), 0.5)\nprint(c.distance, c.lap)'),
             ]),
        dict(n=5, cls='Car', method='finished', params=['track'],
             title=E(ru='Лишний круг', kk='Артық айналым', en='One lap too many'),
             story=E(ru='Гонка на 3 круга, но после «lap 3/3» машины едут ещё круг, и только потом гонка заканчивается.',
                     kk='Жарыс 3 айналымға, бірақ «lap 3/3»-тен кейін көліктер тағы бір айналым жүреді, содан кейін ғана жарыс бітеді.',
                     en='The race is 3 laps, but after "lap 3/3" the cars drive one more lap before the race ends.'),
             goal=E(ru='finished(track) возвращает True, когда машина проехала все круги: self.lap не меньше track.laps.',
                    kk='finished(track) көлік барлық айналымды жүріп өткенде True қайтарады: self.lap track.laps-тан кем емес.',
                    en='finished(track) returns True when the car has done all laps: self.lap is at least track.laps.'),
             hint=E(ru='«Проехал 3 из 3» — это уже конец. Какой знак включает равенство?',
                    kk='«3-тен 3 жүрді» — бұл соңы. Қай белгі теңдікті қамтиды?',
                    en='"Done 3 of 3" is already the end. Which sign includes equality?'),
             values=['self', 'self.lap', 'track', 'track.laps'], sets=[], attrs=[], calls=[],
             bug='def finished(self, track):\n    return self.lap > track.laps\n',
             ref='def finished(self, track):\n    return self.lap >= track.laps\n',
             bug_b=[ret(cmp('GT', get('self.lap'), get('track.laps')))],
             ref_b=[ret(cmp('GTE', get('self.lap'), get('track.laps')))],
             deps='',
             tests=[
                 (E(ru='3 круга из 3 → True', kk='3-тен 3 айналым → True', en='3 laps of 3 → True'), 'c = Car("a")\nc.lap = 3\nprint(c.finished(Track(1000, 3)))'),
                 (E(ru='2 круга из 3 → False', kk='3-тен 2 айналым → False', en='2 laps of 3 → False'), 'c = Car("a")\nc.lap = 2\nprint(c.finished(Track(1000, 3)))'),
                 (E(ru='1 круг из 1 → True', kk='1-ден 1 айналым → True', en='1 lap of 1 → True'), 'c = Car("a")\nc.lap = 1\nprint(c.finished(Track(500, 1)))'),
             ]),
        dict(n=6, cls='Race', method='leader', params=[],
             title=E(ru='Кто лидирует?', kk='Кім алда?', en='Who is leading?'),
             story=E(ru='Вверху всегда написано «Leader: You», даже когда вы стоите на старте, а другие уже на втором круге.',
                     kk='Жоғарыда әрқашан «Leader: You» жазылған, сіз мәреде тұрсаңыз да, ал басқалар екінші айналымда.',
                     en='The top bar always says "Leader: You", even when you are standing at the start and the others are on lap 2.'),
             goal=E(ru='leader() возвращает машину из self.cars, у которой больше всего car.progress(self.track) (круги и метры вместе). Если машин нет — None.',
                    kk='leader() self.cars ішінен car.progress(self.track) ең көп көлікті қайтарады (айналым мен метр бірге). Көлік жоқ болса — None.',
                    en='leader() returns the car in self.cars with the largest car.progress(self.track) (laps and metres together). If there are no cars, None.'),
             hint=E(ru='Как поиск максимума: best = None, цикл по машинам, если best пустой или прогресс машины больше прогресса best — best = машина.',
                    kk='Максимумды іздеу сияқты: best = None, көліктер бойынша цикл, best бос немесе көліктің прогресі best-тен үлкен болса — best = көлік.',
                    en='Like finding a maximum: best = None, loop over cars, if best is empty or the car\'s progress is bigger than best\'s, best = car.'),
             values=['self', 'self.cars', 'self.track'], sets=[], attrs=['name', 'lap', 'distance'], calls=[('progress', 1)], loops=True,
             bug='def leader(self):\n    return self.cars[0]\n',
             ref='def leader(self):\n    best = None\n    for car in self.cars:\n        if best is None or car.progress(self.track) > best.progress(self.track):\n            best = car\n    return best\n',
             bug_b=[ret(first(get('self.cars')))],
             ref_b=[setv('best', NONE),
                    foreach('car', get('self.cars'), [
                        if_(logic('OR', cmp('EQ', var('best'), NONE),
                                  cmp('GT', call('progress', var('car'), [get('self.track')]), call('progress', var('best'), [get('self.track')]))),
                            [setv('best', var('car'))])]),
                    ret(var('best'))],
             deps='',
             tests=[
                 (E(ru='b проехал 300 м, a — 100 → b', kk='b 300 м жүрді, a — 100 → b', en='b drove 300 m, a 100 → b'),
                  'a = Car("a")\na.distance = 100\nb = Car("b")\nb.distance = 300\nr = Race(Track(1000), [a, b]).leader()\nprint(r.name if r else None)'),
                 (E(ru='a на 2-м круге, b ещё на 1-м (900 м) → a', kk='a 2-айналымда, b әлі 1-де (900 м) → a', en='a on lap 2, b still on lap 1 (900 m) → a'),
                  'a = Car("a")\na.lap = 1\nb = Car("b")\nb.distance = 900\nr = Race(Track(1000), [b, a]).leader()\nprint(r.name if r else None)'),
                 (E(ru='Нет машин → None', kk='Көлік жоқ → None', en='No cars → None'),
                  'r = Race(Track(1000), []).leader()\nprint(r.name if r else None)'),
                 (E(ru='Три машины, лидер в середине списка', kk='Үш көлік, көшбасшы тізімнің ортасында', en='Three cars, the leader is in the middle'),
                  'a = Car("a")\nb = Car("b")\nb.lap = 2\nc = Car("c")\nc.lap = 1\nc.distance = 999\nr = Race(Track(1000), [a, b, c]).leader()\nprint(r.name if r else None)'),
             ]),
        dict(n=7, cls='TurboCar', method='accelerate', params=[], override=True,
             title=E(ru='Турбо не работает', kk='Турбо жұмыс істемейді', en='Turbo does not work'),
             story=E(ru='У жёлтой TurboCar есть 3 заряда турбо (self.turbo = 3), но она разгоняется как обычная машина и может ехать быстрее своего максимума.',
                     kk='Сары TurboCar-да 3 турбо заряды бар (self.turbo = 3), бірақ ол қарапайым көлік сияқты үдейді және өз шегінен жылдам жүре алады.',
                     en='The yellow TurboCar has 3 turbo charges (self.turbo = 3), but it speeds up like a normal car and can go above its maximum.'),
             goal=E(ru='Переопределите accelerate() для TurboCar: если self.turbo > 0 — прибавьте self.power * 2 и потратьте 1 заряд (self.turbo − 1), иначе прибавьте self.power. В конце скорость не больше self.max_speed.',
                    kk='TurboCar үшін accelerate()-ті қайта анықтаңыз: self.turbo > 0 болса — self.power * 2 қосып, 1 заряд жұмсаңыз (self.turbo − 1), әйтпесе self.power қосыңыз. Соңында жылдамдық self.max_speed-тен аспасын.',
                    en='Override accelerate() for TurboCar: if self.turbo > 0, add self.power * 2 and use 1 charge (self.turbo − 1), otherwise add self.power. At the end the speed must not exceed self.max_speed.'),
             hint=E(ru='Нужен блок «если … иначе» (шестерёнка на блоке «если» добавляет «иначе»). Проверку максимума поставьте после него.',
                    kk='«егер … әйтпесе» блогы керек («егер» блогындағы тісті доңғалақ «әйтпесе» қосады). Шекті тексеруді одан кейін қойыңыз.',
                    en='You need an "if … else" block (the gear on the "if" block adds "else"). Put the maximum check after it.'),
             values=['self', 'self.speed', 'self.power', 'self.max_speed', 'self.turbo'], sets=['self.speed', 'self.turbo'], attrs=[], calls=[],
             bug='def accelerate(self):\n    self.speed = self.speed + self.power\n',
             ref='def accelerate(self):\n    if self.turbo > 0:\n        self.speed = self.speed + self.power * 2\n        self.turbo = self.turbo - 1\n    else:\n        self.speed = self.speed + self.power\n    if self.speed > self.max_speed:\n        self.speed = self.max_speed\n',
             bug_b=[setx('self.speed', arith('ADD', get('self.speed'), get('self.power')))],
             ref_b=[if_(cmp('GT', get('self.turbo'), num(0)),
                        [change('self.speed', arith('MULTIPLY', get('self.power'), num(2))), setx('self.turbo', arith('MINUS', get('self.turbo'), num(1)))],
                        [change('self.speed', get('self.power'))]),
                    if_(cmp('GT', get('self.speed'), get('self.max_speed')), [setx('self.speed', get('self.max_speed'))])],
             deps='',
             tests=[
                 (E(ru='Первый раз: +50 (турбо), осталось 2 заряда', kk='Бірінші рет: +50 (турбо), 2 заряд қалды', en='First time: +50 (turbo), 2 charges left'),
                  'c = TurboCar("t")\nc.accelerate()\nprint(c.speed, c.turbo)'),
                 (E(ru='4 раза: 50 + 50 + 50 + 25 = 175, зарядов 0', kk='4 рет: 50 + 50 + 50 + 25 = 175, заряд 0', en='4 times: 50 + 50 + 50 + 25 = 175, 0 charges'),
                  'c = TurboCar("t")\nfor i in range(4):\n    c.accelerate()\nprint(c.speed, c.turbo)'),
                 (E(ru='12 раз → не больше 240', kk='12 рет → 240-тан аспайды', en='12 times → not more than 240'),
                  'c = TurboCar("t")\nfor i in range(12):\n    c.accelerate()\nprint(c.speed, c.turbo)'),
                 (E(ru='Турбо 0 → только +25', kk='Турбо 0 → тек +25', en='Turbo 0 → only +25'),
                  'c = TurboCar("t")\nc.turbo = 0\nc.accelerate()\nprint(c.speed, c.turbo)'),
             ]),
    ])

# ------------------------------------------------------------------ Farm Simulator
FM_LOGIC = '''
class Plant:
    def __init__(self, name="wheat", grow_time=3, price=10):
        self.name = name
        self.grow_time = grow_time
        self.price = price
        self.age = 0
        self.water = 0

#@fm1
#@fm2
#@fm3

    def value(self):
        return self.price


class Tree(Plant):
    def __init__(self):
        super().__init__("apple", grow_time=4, price=6)
        self.fruits = 0

    def is_ready(self):
        return self.fruits > 0

    def value(self):
        return self.price * self.fruits

#@fm7


class Farm:
    def __init__(self, coins=30):
        self.coins = coins
        self.plants = []
        self.day = 1

#@fm4
#@fm5
#@fm6
'''

FM_VIEW = '''
PLOT_W = 180
PLOT_H = 110
GOAL = 150
COST = {1: 5, 2: 15}
TOOLS = {1: "1: wheat 5", 2: "2: apple tree 15", 3: "3: water", 4: "4: sell"}


class FarmGame(Game):
    def __init__(self):
        super().__init__(640, 360, "Farm Simulator")
        self.restart()

    def restart(self):
        self.farm = Farm(30)
        self.plots = [None, None, None, None, None, None]
        self.tool = 1
        self.timer = 4.0
        self.msg = ""
        self.msg_timer = 0
        self.state = "play"

    def say(self, text):
        self.msg = text
        self.msg_timer = 2.0

    def plot_at(self, mx, my):
        for i in range(6):
            x = 30 + (i % 3) * (PLOT_W + 15)
            y = 70 + (i // 3) * (PLOT_H + 15)
            if x <= mx <= x + PLOT_W and y <= my <= y + PLOT_H:
                return i
        return None

    def use(self, i):
        p = self.plots[i]
        if self.tool in COST:
            if p is not None:
                return
            if self.farm.coins < COST[self.tool]:
                self.say("Not enough coins")
                return
            self.farm.coins = self.farm.coins - COST[self.tool]
            p = Plant() if self.tool == 1 else Tree()
            self.farm.plants.append(p)
            self.plots[i] = p
        elif p is None:
            return
        elif self.tool == 3:
            p.water_it(40)
        elif self.tool == 4:
            ok = self.farm.sell(p)
            if ok:
                self.plots[i] = None
            else:
                self.say("Not ready yet")

    def update(self, dt):
        if self.state != "play":
            if self.pressed("enter"):
                self.restart()
            return
        self.time = self.time + dt
        self.msg_timer = max(0, self.msg_timer - dt)
        for k in [1, 2, 3, 4]:
            if self.pressed(str(k)):
                self.tool = k
        mx, my, clicked = self.mouse()
        if clicked:
            i = self.plot_at(mx, my)
            if i is not None:
                self.use(i)
        for i in range(6):
            if self.plots[i] is not None and self.plots[i] not in self.farm.plants:
                self.plots[i] = None
        self.timer = self.timer - dt
        if self.timer <= 0:
            self.timer = 4.0
            self.farm.next_day()
        if self.farm.coins >= GOAL:
            self.state = "win"
        elif self.farm.day > 30:
            self.state = "lose"

    def draw(self):
        s = self.screen
        s.clear("#6a994e")
        for i in range(6):
            x = 30 + (i % 3) * (PLOT_W + 15)
            y = 70 + (i // 3) * (PLOT_H + 15)
            s.rect(x, y, PLOT_W, PLOT_H, "#7f5539")
            p = self.plots[i]
            if p is None:
                s.text("empty", x + PLOT_W / 2, y + 45, 14, "#ddb892", "center")
                continue
            ready = p.is_ready()
            if isinstance(p, Tree):
                size = 24 + min(p.age, 6) * 8
                s.image("tree", x + PLOT_W / 2 - size / 2, y + PLOT_H - 14 - size, size, size)
                for f in range(min(p.fruits, 6)):
                    s.circle(x + 20 + f * 12, y + 14, 5, "#e63946")
            else:
                h = min(p.age, 8) * 10 + 4
                for k in range(6):
                    s.rect(x + 20 + k * 26, y + PLOT_H - 14 - h, 6, h, "#ffd166" if ready else "#95d5b2")
            s.rect(x + 6, y + PLOT_H - 10, PLOT_W - 12, 6, "#3a2a1a")
            s.rect(x + 6, y + PLOT_H - 10, (PLOT_W - 12) * p.water / 100, 6, "#4cc9f0")
            s.text("age " + str(p.age), x + 6, y + 4, 12, "white")
            if ready:
                s.text("READY", x + PLOT_W - 6, y + 4, 12, "#ffd166", "right")
        self.draw_ui(s)

    def draw_ui(self, s):
        f = self.farm
        s.rect(0, 0, 640, 30, "#0b1020")
        s.text("Coins: " + str(f.coins) + "/" + str(GOAL), 10, 7, 16, "#ffd166")
        s.text("Day: " + str(f.day) + "/30", 210, 7, 16, "white")
        s.text("Ready: " + str(f.ready_count()), 360, 7, 16, "#80ed99")
        s.rect(0, 320, 640, 40, "#0b1020")
        for k in [1, 2, 3, 4]:
            s.text(TOOLS[k], 10 + (k - 1) * 158, 332, 14, "#ffd166" if self.tool == k else "#adb5bd")
        if self.msg_timer > 0:
            s.rect(170, 36, 300, 26, "#0b1020")
            s.text(self.msg, 320, 41, 14, "#ffd166", "center")
        if self.state != "play":
            s.rect(140, 125, 360, 110, "#0b1020")
            s.text("YOU WIN!" if self.state == "win" else "TIME IS UP", 320, 150, 36, "#ffd166" if self.state == "win" else "#ef233c", "center")
            s.text("Enter = play again", 320, 200, 18, "white", "center")


FarmGame().run()
'''

FM_GROW = 'def _fm_grow(self):\n    if self.water >= 10:\n        self.age = self.age + 1\n        self.water = self.water - 10\nPlant.grow = _fm_grow\n'
FM_READY = 'Plant.is_ready = lambda self: not (self.age < self.grow_time)\n'

FM = dict(
    id='fm', sprite='tree',
    title=E(ru='Farm Simulator', kk='Farm Simulator', en='Farm Simulator'),
    about=E(ru='На 6 грядках сажаем пшеницу (1) и яблони (2), поливаем (3) и продаём урожай (4). Каждые 4 секунды проходит день. Нужно заработать 150 монет за 30 дней.',
            kk='6 атызға бидай (1) мен алма ағашын (2) егеміз, суарамыз (3) және өнімді сатамыз (4). Әр 4 секунд сайын бір күн өтеді. 30 күнде 150 тиын табу керек.',
            en='Plant wheat (1) and apple trees (2) on 6 plots, water them (3) and sell the harvest (4). A day passes every 4 seconds. Earn 150 coins in 30 days.'),
    logic=FM_LOGIC, view=FM_VIEW,
    problems=[
        dict(n=1, cls='Plant', method='is_ready', params=[],
             title=E(ru='Урожай на день позже', kk='Өнім бір күн кеш', en='Harvest one day late'),
             story=E(ru='Пшеница растёт 3 дня, но надпись READY появляется только на 4-й день.',
                     kk='Бидай 3 күн өседі, бірақ READY жазуы тек 4-ші күні шығады.',
                     en='Wheat grows for 3 days, but READY only appears on day 4.'),
             goal=E(ru='is_ready() возвращает True, когда возраст растения (self.age) не меньше self.grow_time.',
                    kk='is_ready() өсімдіктің жасы (self.age) self.grow_time-тен кем болмағанда True қайтарады.',
                    en='is_ready() returns True when the plant\'s age (self.age) is at least self.grow_time.'),
             hint=E(ru='3 дня из 3 — уже готово. Замените знак.', kk='3-тен 3 күн — дайын. Белгіні ауыстырыңыз.', en='3 days of 3 is already ready. Change the sign.'),
             values=['self', 'self.age', 'self.grow_time'], sets=[], attrs=[], calls=[],
             bug='def is_ready(self):\n    return self.age > self.grow_time\n',
             ref='def is_ready(self):\n    return self.age >= self.grow_time\n',
             bug_b=[ret(cmp('GT', get('self.age'), get('self.grow_time')))],
             ref_b=[ret(cmp('GTE', get('self.age'), get('self.grow_time')))],
             deps='',
             tests=[
                 (E(ru='Возраст 3, растёт 3 дня → True', kk='Жасы 3, 3 күн өседі → True', en='Age 3, grows 3 days → True'), 'p = Plant(grow_time=3)\np.age = 3\nprint(p.is_ready())'),
                 (E(ru='Возраст 2 → False', kk='Жасы 2 → False', en='Age 2 → False'), 'p = Plant(grow_time=3)\np.age = 2\nprint(p.is_ready())'),
                 (E(ru='Возраст 5 → True', kk='Жасы 5 → True', en='Age 5 → True'), 'p = Plant(grow_time=3)\np.age = 5\nprint(p.is_ready())'),
             ]),
        dict(n=2, cls='Plant', method='water_it', params=['amount'],
             title=E(ru='Перелив воды', kk='Су асып кетеді', en='Too much water'),
             story=E(ru='Если поливать грядку много раз, синяя полоска воды вылезает за грядку: воды становится 160, 200…',
                     kk='Атызды көп рет суарса, көк су жолағы атыздан шығып кетеді: су 160, 200… болады.',
                     en='If you water a plot many times, the blue water bar runs past the plot: water becomes 160, 200…'),
             goal=E(ru='water_it(amount) прибавляет amount к self.water, но воды не может быть больше 100.',
                    kk='water_it(amount) self.water-ге amount қосады, бірақ су 100-ден көп бола алмайды.',
                    en='water_it(amount) adds amount to self.water, but water can never be more than 100.'),
             hint=E(ru='После прибавления: если self.water > 100 — присвойте 100.', kk='Қосқаннан кейін: self.water > 100 болса — 100 деп қойыңыз.', en='After adding: if self.water > 100, set it to 100.'),
             values=['self', 'self.water', 'amount'], sets=['self.water'], attrs=[], calls=[],
             bug='def water_it(self, amount):\n    self.water = self.water + amount\n',
             ref='def water_it(self, amount):\n    self.water = self.water + amount\n    if self.water > 100:\n        self.water = 100\n',
             bug_b=[setx('self.water', arith('ADD', get('self.water'), get('amount')))],
             ref_b=[setx('self.water', arith('ADD', get('self.water'), get('amount'))),
                    if_(cmp('GT', get('self.water'), num(100)), [setx('self.water', num(100))])],
             deps='',
             tests=[
                 (E(ru='0 + 30 → 30', kk='0 + 30 → 30', en='0 + 30 → 30'), 'p = Plant()\np.water_it(30)\nprint(p.water)'),
                 (E(ru='90 + 30 → 100', kk='90 + 30 → 100', en='90 + 30 → 100'), 'p = Plant()\np.water = 90\np.water_it(30)\nprint(p.water)'),
                 (E(ru='Три раза по 40 → 100', kk='Үш рет 40-тан → 100', en='Three times 40 → 100'), 'p = Plant()\np.water_it(40)\np.water_it(40)\np.water_it(40)\nprint(p.water)'),
             ]),
        dict(n=3, cls='Plant', method='grow', params=[],
             title=E(ru='Растёт без воды', kk='Сусыз өседі', en='Grows without water'),
             story=E(ru='Пшеница растёт, даже если её ни разу не полили, а вода в грядке никогда не тратится.',
                     kk='Бидай бір рет те суарылмаса да өседі, ал атыздағы су ешқашан жұмсалмайды.',
                     en='Wheat grows even if it was never watered, and the water in the plot is never used up.'),
             goal=E(ru='grow() (вызывается раз в день): если воды не меньше 10 — возраст +1, а вода −10. Если воды меньше 10, растение не растёт.',
                    kk='grow() (күніне бір рет шақырылады): су 10-нан кем болмаса — жасы +1, су −10. Су 10-нан аз болса, өсімдік өспейді.',
                    en='grow() (called once a day): if there is at least 10 water, age +1 and water −10. With less than 10 water the plant does not grow.'),
             hint=E(ru='Оберните рост в «если self.water ≥ 10» и добавьте второй блок, который тратит воду.',
                    kk='Өсуді «егер self.water ≥ 10» ішіне салып, суды жұмсайтын екінші блок қосыңыз.',
                    en='Wrap the growth in "if self.water ≥ 10" and add a second block that uses the water.'),
             values=['self', 'self.age', 'self.water'], sets=['self.age', 'self.water'], attrs=[], calls=[],
             bug='def grow(self):\n    self.age = self.age + 1\n',
             ref='def grow(self):\n    if self.water >= 10:\n        self.age = self.age + 1\n        self.water = self.water - 10\n',
             bug_b=[change('self.age', num(1))],
             ref_b=[if_(cmp('GTE', get('self.water'), num(10)), [change('self.age', num(1)), setx('self.water', arith('MINUS', get('self.water'), num(10)))])],
             deps='',
             tests=[
                 (E(ru='Вода 30 → возраст 1, вода 20', kk='Су 30 → жасы 1, су 20', en='Water 30 → age 1, water 20'), 'p = Plant()\np.water = 30\np.grow()\nprint(p.age, p.water)'),
                 (E(ru='Без воды → не растёт', kk='Сусыз → өспейді', en='No water → does not grow'), 'p = Plant()\np.grow()\nprint(p.age, p.water)'),
                 (E(ru='Вода 25, три дня → возраст 2, вода 5', kk='Су 25, үш күн → жасы 2, су 5', en='Water 25, three days → age 2, water 5'), 'p = Plant()\np.water = 25\np.grow()\np.grow()\np.grow()\nprint(p.age, p.water)'),
             ]),
        dict(n=4, cls='Farm', method='sell', params=['plant'],
             title=E(ru='Продаём зелёное', kk='Шикісін сатамыз', en='Selling unripe plants'),
             story=E(ru='Инструментом 4 можно продать только что посаженную пшеницу и сразу получить деньги. Так любой выиграет за минуту.',
                     kk='4-құралмен жаңа егілген бидайды сатып, бірден ақша алуға болады. Осылай кез келген адам бір минутта жеңеді.',
                     en='With tool 4 you can sell wheat you just planted and get money at once. Anyone can win in a minute this way.'),
             goal=E(ru='sell(plant): если plant.is_ready() — прибавьте plant.value() к self.coins, уберите растение из self.plants и верните True. Иначе верните False и ничего не меняйте.',
                    kk='sell(plant): plant.is_ready() болса — self.coins-қа plant.value() қосып, өсімдікті self.plants-тан алып тастаңыз да, True қайтарыңыз. Әйтпесе False қайтарып, ештеңе өзгертпеңіз.',
                    en='sell(plant): if plant.is_ready(), add plant.value() to self.coins, remove the plant from self.plants and return True. Otherwise return False and change nothing.'),
             hint=E(ru='Все три блока уже есть, но они выполняются всегда. Положите их внутрь «если plant.is_ready()», а после — «вернуть False».',
                    kk='Үш блок та бар, бірақ олар әрқашан орындалады. Оларды «егер plant.is_ready()» ішіне салып, кейін «False қайтару» қойыңыз.',
                    en='All three blocks are there, but they always run. Put them inside "if plant.is_ready()" and after it "return False".'),
             values=['self', 'self.coins', 'self.plants', 'plant'], sets=['self.coins'], attrs=[], calls=[('is_ready', 0), ('value', 0), ('remove', 1)],
             bug='def sell(self, plant):\n    self.coins = self.coins + plant.value()\n    self.plants.remove(plant)\n    return True\n',
             ref='def sell(self, plant):\n    if plant.is_ready():\n        self.coins = self.coins + plant.value()\n        self.plants.remove(plant)\n        return True\n    return False\n',
             bug_b=[change('self.coins', call('value', get('plant'), [])), do('remove', get('self.plants'), [get('plant')]), ret(TRUE)],
             ref_b=[if_(call('is_ready', get('plant'), []),
                        [change('self.coins', call('value', get('plant'), [])), do('remove', get('self.plants'), [get('plant')]), ret(TRUE)]),
                    ret(FALSE)],
             deps=FM_READY,
             tests=[
                 (E(ru='Готовая пшеница → True, 30 + 10 = 40 монет', kk='Дайын бидай → True, 30 + 10 = 40 тиын', en='Ripe wheat → True, 30 + 10 = 40 coins'),
                  'f = Farm(30)\np = Plant()\np.age = 3\nf.plants.append(p)\nprint(f.sell(p), f.coins, len(f.plants))'),
                 (E(ru='Зелёная пшеница → False, всё как было', kk='Шикі бидай → False, бәрі бұрынғыдай', en='Unripe wheat → False, nothing changes'),
                  'f = Farm(30)\np = Plant()\nf.plants.append(p)\nprint(f.sell(p), f.coins, len(f.plants))'),
                 (E(ru='Яблоня с 2 яблоками → 30 + 12 = 42', kk='2 алмасы бар ағаш → 30 + 12 = 42', en='Apple tree with 2 apples → 30 + 12 = 42'),
                  'f = Farm(30)\nt = Tree()\nt.fruits = 2\nf.plants.append(t)\nprint(f.sell(t), f.coins, len(f.plants))'),
             ]),
        dict(n=5, cls='Farm', method='next_day', params=[],
             title=E(ru='Растёт только одна грядка', kk='Тек бір атыз өседі', en='Only one plot grows'),
             story=E(ru='Посадите две пшеницы и полейте обе: растёт только та, что посажена первой. Остальные навсегда «age 0».',
                     kk='Екі бидай егіп, екеуін де суарыңыз: тек бірінші егілгені өседі. Қалғандары мәңгі «age 0».',
                     en='Plant two wheats and water both: only the first one grows. The others stay at "age 0" forever.'),
             goal=E(ru='next_day() увеличивает self.day на 1 и вызывает grow() у КАЖДОГО растения в self.plants.',
                    kk='next_day() self.day-ді 1-ге арттырып, self.plants ішіндегі ӘРБІР өсімдіктің grow() әдісін шақырады.',
                    en='next_day() increases self.day by 1 and calls grow() on EVERY plant in self.plants.'),
             hint=E(ru='Вместо «первый элемент списка» нужен цикл «для каждого растения из self.plants».',
                    kk='«Тізімнің бірінші элементі» орнына «self.plants ішіндегі әрбір өсімдік үшін» циклі керек.',
                    en='Instead of "the first item of the list" you need a loop "for each plant in self.plants".'),
             values=['self', 'self.day', 'self.plants'], sets=['self.day'], attrs=['age', 'water'], calls=[('grow', 0)], loops=True,
             bug='def next_day(self):\n    self.day = self.day + 1\n    if len(self.plants) > 0:\n        self.plants[0].grow()\n',
             ref='def next_day(self):\n    self.day = self.day + 1\n    for p in self.plants:\n        p.grow()\n',
             bug_b=[change('self.day', num(1)),
                    if_(cmp('GT', length(get('self.plants')), num(0)), [do('grow', first(get('self.plants')), [])])],
             ref_b=[change('self.day', num(1)), foreach('p', get('self.plants'), [do('grow', var('p'), [])])],
             deps=FM_GROW,
             tests=[
                 (E(ru='Пустая ферма → день 2', kk='Бос ферма → 2-күн', en='Empty farm → day 2'), 'f = Farm()\nf.next_day()\nprint(f.day)'),
                 (E(ru='Две политые пшеницы → обе возраст 1', kk='Суарылған екі бидай → екеуінің де жасы 1', en='Two watered wheats → both age 1'),
                  'f = Farm()\nfor i in range(2):\n    p = Plant()\n    p.water = 30\n    f.plants.append(p)\nf.next_day()\nprint(f.day, [p.age for p in f.plants])'),
                 (E(ru='Три растения, два дня', kk='Үш өсімдік, екі күн', en='Three plants, two days'),
                  'f = Farm()\nfor w in [50, 0, 15]:\n    p = Plant()\n    p.water = w\n    f.plants.append(p)\nf.next_day()\nf.next_day()\nprint(f.day, [p.age for p in f.plants])'),
             ]),
        dict(n=6, cls='Farm', method='ready_count', params=[],
             title=E(ru='Неверный счётчик Ready', kk='Ready санағышы қате', en='Wrong Ready counter'),
             story=E(ru='Наверху «Ready: 3», хотя все три растения только что посажены и ни одно не готово.',
                     kk='Жоғарыда «Ready: 3», бірақ үш өсімдік те жаңа ғана егілген, біреуі де дайын емес.',
                     en='The top bar says "Ready: 3" although all three plants were just planted and none is ready.'),
             goal=E(ru='ready_count() возвращает, сколько растений в self.plants готово к продаже (p.is_ready()).',
                    kk='ready_count() self.plants ішінде сатуға дайын (p.is_ready()) қанша өсімдік бар екенін қайтарады.',
                    en='ready_count() returns how many plants in self.plants are ready to sell (p.is_ready()).'),
             hint=E(ru='Сейчас считается длина всего списка. Заведите n = 0, переберите растения и прибавляйте 1 только к готовым.',
                    kk='Қазір бүкіл тізімнің ұзындығы саналады. n = 0 жасап, өсімдіктерді қарап, тек дайындарына 1 қосыңыз.',
                    en='It now counts the whole list. Make n = 0, loop over the plants and add 1 only for ready ones.'),
             values=['self', 'self.plants'], sets=[], attrs=['age', 'name'], calls=[('is_ready', 0)], loops=True,
             bug='def ready_count(self):\n    return len(self.plants)\n',
             ref='def ready_count(self):\n    n = 0\n    for p in self.plants:\n        if p.is_ready():\n            n = n + 1\n    return n\n',
             bug_b=[ret(length(get('self.plants')))],
             ref_b=[setv('n', num(0)), foreach('p', get('self.plants'), [if_(call('is_ready', var('p'), []), [changev('n', num(1))])]), ret(var('n'))],
             deps=FM_READY,
             tests=[
                 (E(ru='Нет растений → 0', kk='Өсімдік жоқ → 0', en='No plants → 0'), 'f = Farm()\nprint(f.ready_count())'),
                 (E(ru='3 растения, готово одно → 1', kk='3 өсімдік, біреуі дайын → 1', en='3 plants, one ready → 1'),
                  'f = Farm()\nfor a in [0, 3, 1]:\n    p = Plant()\n    p.age = a\n    f.plants.append(p)\nprint(f.ready_count())'),
                 (E(ru='Пшеница и яблоня с яблоком → 2', kk='Бидай және алмасы бар ағаш → 2', en='Wheat and a tree with an apple → 2'),
                  'f = Farm()\np = Plant()\np.age = 4\nt = Tree()\nt.fruits = 1\nf.plants = [p, t]\nprint(f.ready_count())'),
             ]),
        dict(n=7, cls='Tree', method='grow', params=[], override=True,
             title=E(ru='Яблоня без яблок', kk='Алмасыз алма ағашы', en='An apple tree with no apples'),
             story=E(ru='Яблоня растёт, но яблоки (красные точки) не появляются никогда, и продать её нельзя.',
                     kk='Алма ағашы өседі, бірақ алма (қызыл нүктелер) ешқашан шықпайды, оны сатуға болмайды.',
                     en='The apple tree grows but apples (red dots) never appear, so you can never sell it.'),
             goal=E(ru='Tree — наследник Plant. Напишите свой grow() для Tree: если воды не меньше 20 — возраст +1, вода −20, и если возраст уже не меньше self.grow_time — прибавьте 1 яблоко (self.fruits).',
                    kk='Tree — Plant-тың мұрагері. Tree үшін өз grow()-ын жазыңыз: су 20-дан кем болмаса — жасы +1, су −20, және жасы self.grow_time-тен кем болмаса — 1 алма қосыңыз (self.fruits).',
                    en='Tree inherits from Plant. Write Tree\'s own grow(): if there is at least 20 water, age +1, water −20, and if age is at least self.grow_time, add 1 apple (self.fruits).'),
             hint=E(ru='Метод пустой: Tree пока берёт grow() у Plant. Внутри первого «если» нужен второй «если» для яблок.',
                    kk='Әдіс бос: Tree әзірге grow()-ды Plant-тан алады. Бірінші «егер» ішінде алма үшін екінші «егер» керек.',
                    en='The method is empty: Tree still uses Plant\'s grow(). Inside the first "if" you need a second "if" for the apples.'),
             values=['self', 'self.age', 'self.water', 'self.grow_time', 'self.fruits'], sets=['self.age', 'self.water', 'self.fruits'], attrs=[], calls=[],
             bug=None,
             ref='def grow(self):\n    if self.water >= 20:\n        self.age = self.age + 1\n        self.water = self.water - 20\n        if self.age >= self.grow_time:\n            self.fruits = self.fruits + 1\n',
             bug_b=None,
             ref_b=[if_(cmp('GTE', get('self.water'), num(20)), [
                 change('self.age', num(1)), setx('self.water', arith('MINUS', get('self.water'), num(20))),
                 if_(cmp('GTE', get('self.age'), get('self.grow_time')), [change('self.fruits', num(1))])])],
             deps=FM_GROW,
             tests=[
                 (E(ru='Вода 50 → возраст 1, вода 30, яблок 0', kk='Су 50 → жасы 1, су 30, алма 0', en='Water 50 → age 1, water 30, 0 apples'), 't = Tree()\nt.water = 50\nt.grow()\nprint(t.age, t.water, t.fruits)'),
                 (E(ru='Вода 10 → не растёт', kk='Су 10 → өспейді', en='Water 10 → does not grow'), 't = Tree()\nt.water = 10\nt.grow()\nprint(t.age, t.water, t.fruits)'),
                 (E(ru='Вода 100, 5 дней → 2 яблока', kk='Су 100, 5 күн → 2 алма', en='Water 100, 5 days → 2 apples'), 't = Tree()\nt.water = 100\nfor i in range(5):\n    t.grow()\nprint(t.age, t.water, t.fruits)'),
                 (E(ru='Пшеница растёт по-старому (своим grow)', kk='Бидай бұрынғыша өседі (өз grow-ымен)', en='Wheat still grows its own way'), 'p = Plant()\np.water = 30\np.grow()\nprint(p.age, p.water)'),
             ]),
    ])

GAMES = [TD, RC, FM]
