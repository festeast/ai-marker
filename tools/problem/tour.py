# Разбор Treasure Hunter для этапа 1: объяснение каждой строки «зачем так».
# Каждая запись: (вид, первая строка куска без отступа, сколько строк, текст).
#   'n' — строки с объяснением {ru, kk, en};
#   'h' — служебная часть: свёрнута, «знать не обязательно» (текст — что она делает).
# Пустые строки между кусками добавляются сами. build.py проверяет,
# что разбор покрывает весь файл treasure-hunter.py строка в строку.

def T(ru, kk, en):
    return {'ru': ru, 'kk': kk, 'en': en}


TOUR = [
    ('n', 'from engine import *', 1, T(
        'Берём готовый игровой движок: окно, клавиши, картинки, класс Entity (всё, что двигается) и класс Game. Без него пришлось бы самим рисовать каждый пиксель — сотни строк, не связанных с ООП.',
        'Дайын ойын қозғалтқышын аламыз: терезе, пернелер, суреттер, Entity класы (қозғалатынның бәрі) және Game класы. Онсыз әр пиксельді өзіміз салуға тура келер еді — ООП-қа қатысы жоқ жүздеген жол.',
        'We take a ready game engine: the window, keys, pictures, the Entity class (anything that moves) and the Game class. Without it we would draw every pixel ourselves — hundreds of lines that have nothing to do with OOP.')),
    ('h', 'MAP = """', 13, T(
        'Карта уровня текстом: # — стена, . — пол, h — герой, c — монета, p — зелье, t — ловушка, s — слизень, g — призрак. Игра читает её в place().',
        'Деңгей картасы мәтінмен: # — қабырға, . — еден, h — батыр, c — тиын, p — сусын, t — тұзақ, s — шламм, g — елес. Ойын оны place() ішінде оқиды.',
        'The level map as text: # wall, . floor, h hero, c coin, p potion, t trap, s slime, g ghost. The game reads it in place().')),

    # ---------- Hero ----------
    ('n', 'class Hero(Entity):', 1, T(
        'Чертёж героя. В скобках Entity: герой — наследник, поэтому у него уже есть x, y, картинка и столкновения. Нам остаётся дописать только то, что отличает героя от остальных.',
        'Батырдың сызбасы. Жақшада Entity: батыр — мұрагер, сондықтан оның x, y, суреті және соқтығысуы бар. Бізге тек батырды басқалардан ерекшелейтінді жазу қалады.',
        'The blueprint of the hero. Entity in brackets: the hero is a child class, so it already has x, y, a picture and collisions. We only write what makes the hero different.')),
    ('n', 'def __init__(self, x, y):', 2, T(
        '__init__ запускается один раз, когда создают героя: Hero(40, 40). super().__init__ — «сначала сделай всё, что делает родитель Entity»: место, размер 28×28 и картинку hero. Если забыть super(), у героя не будет x и y.',
        '__init__ батыр жасалғанда бір рет іске қосылады: Hero(40, 40). super().__init__ — «алдымен Entity атасы істейтіннің бәрін істе»: орын, 28×28 өлшем және hero суреті. super() ұмытылса, батырда x пен y болмайды.',
        '__init__ runs once when a hero is created: Hero(40, 40). super().__init__ means "first do everything the parent Entity does": position, size 28×28 and the hero picture. Forget super() and the hero has no x or y.')),
    ('n', 'self.__health = 100', 2, T(
        'Два поля героя: здоровье и очки. Два подчёркивания __ делают поле закрытым. Зачем? Чтобы никакой код снаружи не написал hero.__health = 9999. Менять здоровье можно только через методы героя — и там мы проверим правила.',
        'Батырдың екі өрісі: денсаулық және ұпай. Екі астын сызу __ өрісті жабық етеді. Неге? Сырттағы ешбір код hero.__health = 9999 деп жаза алмауы үшін. Денсаулықты тек батыр әдістері арқылы өзгертуге болады — сонда ережелерді тексереміз.',
        'Two fields of the hero: health and score. The double underscore __ makes a field private. Why? So that no code outside can write hero.__health = 9999. Health changes only through the hero\'s methods, and there we check the rules.')),
    ('n', 'def get_health(self):', 2, T(
        'Геттер: поле закрыто, но посмотреть на него можно. Полоска здоровья в draw_ui читает его именно так. Смотреть — можно, менять — только через методы.',
        'Геттер: өріс жабық, бірақ оған қарауға болады. draw_ui ішіндегі денсаулық жолағы оны дәл осылай оқиды. Қарауға болады, өзгерту — тек әдістер арқылы.',
        'A getter: the field is private but you may look at it. The health bar in draw_ui reads it exactly like this. Looking is allowed; changing goes through methods.')),
    ('n', 'def get_score(self):', 2, T(
        'Такой же геттер для очков: счёт наверху экрана берёт число отсюда.',
        'Ұпайға арналған дәл осындай геттер: экран жоғарысындағы есеп санды осы жерден алады.',
        'The same kind of getter for the score: the score at the top of the screen comes from here.')),
    ('n', 'def hurt(self, n):', 2, T(
        'Герою больно на n. max(0, …) — это правило «здоровье не бывает меньше 0». Без него после ловушки было бы −15, и полоска рисовалась бы влево. Правило живёт в одном месте, и обойти его нельзя.',
        'Батыр n-ге жараланады. max(0, …) — «денсаулық 0-ден аз болмайды» ережесі. Онсыз тұзақтан кейін −15 болар еді, жолақ солға қарай сызылар еді. Ереже бір жерде тұр, оны айналып өту мүмкін емес.',
        'The hero is hurt by n. max(0, …) is the rule "health is never below 0". Without it, after a trap you could get −15 and the bar would draw backwards. The rule lives in one place and cannot be skipped.')),
    ('n', 'def heal(self, n):', 2, T(
        'Лечение на n, но min(100, …) не даёт подняться выше 100. Это и есть инкапсуляция: зелье не знает про предел — предел знает сам герой.',
        'n-ге емдеу, бірақ min(100, …) 100-ден асырмайды. Инкапсуляция дегеніміз осы: сусын шекті білмейді — шекті батырдың өзі біледі.',
        'Healing by n, but min(100, …) never lets it go above 100. This is encapsulation: the potion does not know the limit — the hero itself does.')),
    ('n', 'def add_score(self, n):', 2, T(
        'Добавить очки. Монета вызывает этот метод, а не меняет __score сама: так все очки проходят через одну дверь.',
        'Ұпай қосу. Тиын __score-ды өзі өзгертпей, осы әдісті шақырады: барлық ұпай бір есіктен өтеді.',
        'Add points. A coin calls this method instead of changing __score itself, so every point goes through one door.')),
    ('n', 'def is_alive(self):', 2, T(
        'Вопрос «жив ли герой?» с ответом True или False. Игра в check_state спрашивает это, чтобы решить, не пора ли показать GAME OVER.',
        '«Батыр тірі ме?» деген сұрақ, жауабы True не False. Ойын check_state ішінде GAME OVER көрсету керек пе екенін осылай сұрайды.',
        'The question "is the hero alive?" answered with True or False. The game asks it in check_state to decide whether to show GAME OVER.')),
    ('n', 'def update(self, game, dt):', 2, T(
        'update вызывается каждый кадр, около 60 раз в секунду. dt — сколько секунд прошло с прошлого кадра (≈0.016). Скорость 150 пикселей в секунду × dt = сколько пройти за этот кадр. Так герой идёт одинаково и на быстром, и на медленном компьютере.',
        'update әр кадрда, секундына 60-қа жуық рет шақырылады. dt — алдыңғы кадрдан бері қанша секунд өткені (≈0.016). Секундына 150 пиксель × dt = осы кадрда қанша жүру керек. Осылайша батыр жылдам да, баяу да компьютерде бірдей жүреді.',
        'update runs every frame, about 60 times a second. dt is how many seconds passed since the last frame (≈0.016). Speed 150 pixels per second × dt = how far to move this frame. So the hero walks the same on a fast or a slow computer.')),
    ('n', 'dx = 0', 2, T(
        'dx и dy — на сколько сдвинуться по x и по y. Сначала 0: если ничего не нажато, герой стоит.',
        'dx пен dy — x және y бойынша қаншаға жылжу. Алдымен 0: ештеңе басылмаса, батыр тұрады.',
        'dx and dy are how far to move in x and y. They start at 0: if nothing is pressed, the hero stands still.')),
    ('n', 'if game.key("left"):', 8, T(
        'Спрашиваем у игры, какие клавиши зажаты. Влево — x уменьшается, вниз — y увеличивается (на экране y растёт вниз). Каждое направление проверяется отдельным if, поэтому можно идти наискосок.',
        'Ойыннан қай пернелер басылғанын сұраймыз. Солға — x азаяды, төмен — y артады (экранда y төмен қарай өседі). Әр бағыт жеке if-пен тексеріледі, сондықтан қиғаш жүруге болады.',
        'We ask the game which keys are held. Left makes x smaller, down makes y bigger (on screen y grows downward). Each direction is its own if, so you can walk diagonally.')),
    ('h', 'walls = game.tilemap', 5, T(
        'Проверка стен: сначала пробуем сдвинуться по x, потом по y, и только если там не стена. Так герой скользит вдоль стены, а не застревает.',
        'Қабырғаны тексеру: алдымен x бойынша, сосын y бойынша жылжып көреміз, тек сол жерде қабырға болмаса. Осылайша батыр қабырғаға тұрып қалмай, бойымен сырғиды.',
        'Wall check: first try to move in x, then in y, and only if there is no wall. So the hero slides along walls instead of getting stuck.')),

    # ---------- предметы ----------
    ('n', 'class Item(Entity):', 1, T(
        'Общий чертёж для всех предметов на полу. Зачем он, если у каждого предмета свой класс? Чтобы игра могла сказать «любой предмет» одним словом: isinstance(e, Item).',
        'Еденде жатқан барлық заттардың ортақ сызбасы. Әр заттың өз класы болса, ол не үшін? Ойын «кез келген зат» деп бір сөзбен айта алуы үшін: isinstance(e, Item).',
        'A shared blueprint for every item on the floor. Why have it if each item has its own class? So the game can say "any item" in one word: isinstance(e, Item).')),
    ('n', 'def __init__(self, x, y, image):', 2, T(
        'Все предметы 24×24, отличается только картинка — поэтому картинку передаём параметром image.',
        'Барлық заттар 24×24, тек суреті ғана өзгеше — сондықтан суретті image параметрімен береміз.',
        'Every item is 24×24; only the picture differs, so the picture comes in as the image parameter.')),
    ('n', 'def on_pick(self, hero):', 2, T(
        'Что случится, когда герой наступит на предмет. Здесь pass — «ничего». Это обещание: у каждого предмета есть on_pick, а что он делает — решат наследники.',
        'Батыр затқа басқанда не болады. Мұнда pass — «ештеңе». Бұл уәде: әр затта on_pick бар, ал оның не істейтінін мұрагерлер шешеді.',
        'What happens when the hero steps on the item. Here pass means "nothing". It is a promise: every item has on_pick, and the children decide what it does.')),
    ('n', 'class Coin(Item):', 1, T(
        'Монета — это Item. Всё, что есть у Item, у монеты уже есть.',
        'Тиын — бұл Item. Item-де бардың бәрі тиында бар.',
        'A coin is an Item. Everything Item has, the coin already has.')),
    ('n', 'def __init__(self, x, y):', 2, T(
        'Монета передаёт родителю свою картинку "coin". Снаружи пишут просто Coin(x, y) — про картинку думать не нужно.',
        'Тиын атасына өз суретін "coin" береді. Сырттан жай ғана Coin(x, y) деп жазады — сурет туралы ойлаудың керегі жоқ.',
        'The coin hands its picture "coin" to the parent. Outside you just write Coin(x, y) and never think about the picture.')),
    ('n', 'def on_pick(self, hero):', 2, T(
        'Монета переопределяет on_pick: +10 очков. Метод называется так же, как у Item, но делает своё — это полиморфизм.',
        'Тиын on_pick-ті қайта анықтайды: +10 ұпай. Әдіс Item-дегідей аталады, бірақ өзінікін жасайды — бұл полиморфизм.',
        'The coin overrides on_pick: +10 points. The method has the same name as in Item but does its own thing — that is polymorphism.')),
    ('n', 'class Potion(Item):', 3, T(
        'Зелье: тоже Item, со своей картинкой.',
        'Сусын: бұл да Item, өз суретімен.',
        'The potion: also an Item, with its own picture.')),
    ('n', 'def on_pick(self, hero):', 2, T(
        'Зелье лечит на 25. Оно просит героя: heal(25). Предел 100 проверит сам герой.',
        'Сусын 25-ке емдейді. Ол батырдан сұрайды: heal(25). 100 шегін батырдың өзі тексереді.',
        'The potion heals by 25. It asks the hero: heal(25). The hero itself checks the 100 limit.')),
    ('n', 'class Trap(Item):', 3, T(
        'Ловушка: тоже Item. Игра не различает, монета это или ловушка, пока не вызовет on_pick.',
        'Тұзақ: бұл да Item. Ойын on_pick шақырмайынша, тиын ба, тұзақ па — ажыратпайды.',
        'The trap: also an Item. The game does not care whether it is a coin or a trap until it calls on_pick.')),
    ('n', 'def on_pick(self, hero):', 2, T(
        'Ловушка ранит на 20. Три класса — три разных on_pick, а в игре один и тот же вызов e.on_pick(hero).',
        'Тұзақ 20-ға жаралайды. Үш класс — үш түрлі on_pick, ал ойында бір ғана e.on_pick(hero) шақыруы.',
        'The trap hurts by 20. Three classes, three different on_pick methods, and the game makes one and the same call e.on_pick(hero).')),

    # ---------- враги ----------
    ('n', 'class Enemy(Entity):', 1, T(
        'Общий чертёж врага: здоровье, урон, атака и ходьба. Слизень и призрак будут его наследниками.',
        'Жаудың ортақ сызбасы: денсаулық, зақым, шабуыл және жүру. Шламм мен елес оның мұрагерлері болады.',
        'A shared blueprint for enemies: health, damage, attack and walking. The slime and the ghost will be its children.')),
    ('n', 'count = 0', 1, T(
        'Поле класса, а не объекта: нет self. Одно число на всех врагов сразу. Так удобно считать, сколько врагов живо, не перебирая их.',
        'Объектінің емес, класстың өрісі: self жоқ. Барлық жауларға бір ғана сан. Осылайша тірі жауларды бір-бірлеп санамай-ақ білуге болады.',
        'A class field, not an object field: no self. One number shared by all enemies. Handy to know how many enemies are alive without looping over them.')),
    ('n', 'def __init__(self, x, y, image, hp, damage):', 2, T(
        'Враг получает картинку, здоровье hp и урон damage параметрами. Поэтому слизню и призраку не нужно копировать этот код — они передадут свои числа.',
        'Жау суретті, денсаулық hp және зақым damage параметрлермен алады. Сондықтан шламм мен елеске бұл кодты көшірудің керегі жоқ — олар өз сандарын береді.',
        'The enemy gets its picture, health hp and damage as parameters. So the slime and the ghost do not copy this code — they pass in their own numbers.')),
    ('n', 'self.__hp = hp', 4, T(
        'Закрытые поля врага: здоровье, урон, таймер атаки и направление ходьбы. __timer — «перезарядка»: без неё враг бил бы 60 раз в секунду и герой погибал бы мгновенно.',
        'Жаудың жабық өрістері: денсаулық, зақым, шабуыл таймері және жүру бағыты. __timer — «қайта оқтау»: онсыз жау секундына 60 рет соғып, батыр бірден өлер еді.',
        'The enemy\'s private fields: health, damage, attack timer and walking direction. __timer is a "cooldown": without it the enemy would hit 60 times a second and the hero would die instantly.')),
    ('n', 'Enemy.count = Enemy.count + 1', 1, T(
        'Родился новый враг — общий счётчик +1. Пишем Enemy.count, а не self.count, чтобы менялось одно общее число.',
        'Жаңа жау туды — ортақ санауыш +1. Бір ортақ сан өзгеруі үшін self.count емес, Enemy.count деп жазамыз.',
        'A new enemy is born: the shared counter goes +1. We write Enemy.count, not self.count, so the one shared number changes.')),
    ('n', 'def get_hp(self):', 2, T(
        'Геттер здоровья врага.',
        'Жау денсаулығының геттері.',
        'A getter for the enemy\'s health.')),
    ('n', 'def hit(self, n):', 7, T(
        'Удар по врагу на n. Сначала проверка: если враг уже побеждён — выходим, иначе счётчик уменьшился бы дважды. Если здоровье дошло до 0: kill() убирает врага с экрана и счётчик −1.',
        'Жауға n соққы. Алдымен тексеру: жау жеңіліп қойса — шығамыз, әйтпесе санауыш екі рет азаяр еді. Денсаулық 0-ге жетсе: kill() жауды экраннан алады және санауыш −1.',
        'Hit the enemy by n. First a check: if it is already defeated, stop, or the counter would go down twice. When health reaches 0, kill() removes the enemy from the screen and the counter goes −1.')),
    ('n', 'def try_attack(self, hero):', 4, T(
        '«Попробовать» ударить: только если таймер на нуле. Ударил — таймер снова 1 секунда. Враг сам решает, может ли он бить; игре это знать не нужно.',
        'Соғып «көру»: тек таймер нөлде болса. Соқты — таймер қайтадан 1 секунд. Жау соға ала ма — өзі шешеді, ойынға оны білудің керегі жоқ.',
        '"Try" to hit: only when the timer is zero. After a hit the timer is 1 second again. The enemy decides on its own whether it can hit; the game does not need to know.')),
    ('n', 'def update(self, game, dt):', 3, T(
        'Каждый кадр враг уменьшает таймер на dt и ходит. Обратите внимание: здесь self.walk(…), а не сама ходьба. Поэтому наследник может заменить только walk и ходить по-своему.',
        'Әр кадрда жау таймерді dt-ге азайтып, жүреді. Назар аударыңыз: мұнда жүрудің өзі емес, self.walk(…). Сондықтан мұрагер тек walk-ты ауыстырып, өзінше жүре алады.',
        'Every frame the enemy lowers its timer by dt and walks. Note: here it is self.walk(…), not the walking itself. That is why a child can replace just walk and move its own way.')),
    ('h', 'def walk(self, game, dt):', 8, T(
        'Обычная ходьба врага: влево-вправо, разворот у стены или края экрана. flip поворачивает картинку.',
        'Жаудың қарапайым жүрісі: солға-оңға, қабырғада немесе экран шетінде бұрылады. flip суретті айналдырады.',
        'Ordinary enemy walking: left and right, turning at a wall or the screen edge. flip mirrors the picture.')),
    ('n', 'class Slime(Enemy):', 3, T(
        'Слизень — это Enemy с числами 20 здоровья и 5 урона. Весь класс в три строки: всё остальное он унаследовал.',
        'Шламм — бұл 20 денсаулық және 5 зақымы бар Enemy. Бүкіл класс үш жолда: қалғанының бәрін мұраға алды.',
        'The slime is an Enemy with 20 health and 5 damage. The whole class is three lines: everything else is inherited.')),
    ('n', 'class Ghost(Enemy):', 3, T(
        'Призрак сильнее: 40 здоровья и 10 урона.',
        'Елес күштірек: 40 денсаулық және 10 зақым.',
        'The ghost is stronger: 40 health and 10 damage.')),
    ('n', 'def walk(self, game, dt):  # override: fly to hero', 1, T(
        'Призрак переопределяет walk: не ходит туда-сюда, а летит к герою сквозь стены. update он не трогает — его вызовет update родителя Enemy.',
        'Елес walk-ты қайта анықтайды: ары-бері жүрмей, қабырғалар арқылы батырға ұшады. update-ке тимейді — оны Enemy атасының update-і шақырады.',
        'The ghost overrides walk: instead of pacing it flies to the hero through walls. It leaves update alone — the parent Enemy\'s update will call it.')),
    ('h', 'hx, hy = game.hero.center()', 6, T(
        'Математика полёта: находим расстояние до героя и делаем шаг 40 пикселей в секунду в его сторону.',
        'Ұшу математикасы: батырға дейінгі қашықтықты тауып, оған қарай секундына 40 пиксель қадам жасаймыз.',
        'Flight maths: find the distance to the hero and step 40 pixels per second toward them.')),

    # ---------- игра ----------
    ('n', 'class TreasureGame(Game):', 1, T(
        'Сама игра — тоже объект. Наследник Game: окно, список entities и игровой цикл уже есть в движке.',
        'Ойынның өзі де — объект. Game мұрагері: терезе, entities тізімі және ойын циклі қозғалтқышта бар.',
        'The game itself is an object too. A child of Game: the window, the entities list and the game loop already exist in the engine.')),
    ('n', 'def __init__(self):', 3, T(
        'Окно 640×360 с заголовком, потом restart() — расставить всё по местам. Отдельный restart нужен, чтобы по Enter начать заново тем же кодом.',
        '640×360 терезе тақырыбымен, сосын restart() — бәрін орнына қою. Enter басқанда сол кодпен қайта бастау үшін жеке restart керек.',
        'A 640×360 window with a title, then restart() puts everything in place. A separate restart lets Enter start again with the same code.')),
    ('h', 'def restart(self):', 7, T(
        'Новая игра: обнулить Enemy.count, очистить список, состояние "play", загрузить карту и расставить объекты.',
        'Жаңа ойын: Enemy.count-ты нөлдеу, тізімді тазалау, "play" күйі, картаны жүктеп, объектілерді орналастыру.',
        'New game: reset Enemy.count, clear the list, set state "play", load the map and place the objects.')),
    ('h', 'def place(self):', 10, T(
        'Читает карту: на месте каждой буквы создаёт объект нужного класса (c → Coin, s → Slime…) и добавляет его в игру.',
        'Картаны оқиды: әр әріптің орнына керекті класс объектісін жасайды (c → Coin, s → Slime…) және ойынға қосады.',
        'Reads the map: for each letter it creates an object of the right class (c → Coin, s → Slime…) and adds it to the game.')),
    ('n', 'def update(self, dt):', 1, T(
        'Главный метод игры — тоже каждый кадр. Здесь встречаются все объекты.',
        'Ойынның басты әдісі — бұл да әр кадрда. Мұнда барлық объектілер кездеседі.',
        'The main game method, also every frame. Here all the objects meet.')),
    ('h', 'if self.state != "play":', 4, T(
        'Если игра уже закончилась, ждём Enter и начинаем заново.',
        'Ойын бітсе, Enter-ді күтіп, қайта бастаймыз.',
        'If the game is over, wait for Enter and start again.')),
    ('n', 'super().update(dt)', 1, T(
        'Родитель Game вызывает update(game, dt) у каждого объекта: герой ходит, враги патрулируют. Игре не нужно знать, кто как ходит.',
        'Game атасы әр объектінің update(game, dt)-ін шақырады: батыр жүреді, жаулар күзетеді. Ойынға кімнің қалай жүретінін білудің керегі жоқ.',
        'The parent Game calls update(game, dt) on every object: the hero walks, enemies patrol. The game does not need to know how each one moves.')),
    ('n', 'for e in list(self.entities):', 1, T(
        'Перебираем все объекты. list(…) — копия списка: во время цикла предметы исчезают, а менять список, по которому идёшь, нельзя.',
        'Барлық объектілерді аралаймыз. list(…) — тізімнің көшірмесі: цикл кезінде заттар жоғалады, ал өзің жүріп жатқан тізімді өзгертуге болмайды.',
        'Go over every object. list(…) is a copy: items disappear during the loop, and you must not change a list while walking over it.')),
    ('n', 'if isinstance(e, Item) and e.collides(self.hero):', 3, T(
        'Если это любой предмет и герой на нём стоит: e.on_pick(hero), и предмет исчезает. Вот где работает полиморфизм: игра не спрашивает «монета или ловушка?», каждый класс сам знает, что делать.',
        'Егер бұл кез келген зат болса және батыр оның үстінде тұрса: e.on_pick(hero), зат жоғалады. Полиморфизм осы жерде жұмыс істейді: ойын «тиын ба, тұзақ па?» деп сұрамайды, әр класс не істеу керегін өзі біледі.',
        'If it is any item and the hero stands on it: e.on_pick(hero), and the item disappears. This is where polymorphism works: the game never asks "coin or trap?", each class knows what to do.')),
    ('n', 'if isinstance(e, Enemy) and e.collides(self.hero):', 5, T(
        'Если это враг рядом с героем: по пробелу герой бьёт его на 20. Если враг выжил, он пытается ударить в ответ. Игра просит, а враг сам решает (try_attack и таймер).',
        'Егер бұл батырдың жанындағы жау болса: бос орын басылса, батыр оны 20-ға соғады. Жау тірі қалса, жауап қайтаруға тырысады. Ойын сұрайды, ал жау өзі шешеді (try_attack және таймер).',
        'If it is an enemy next to the hero: on space the hero hits it by 20. If the enemy survives, it tries to hit back. The game asks and the enemy decides (try_attack and the timer).')),
    ('n', 'self.check_state()', 1, T(
        'После всех встреч проверяем, не выиграл или не проиграл ли игрок.',
        'Барлық кездесулерден кейін ойыншы жеңді ме, жеңілді ме — тексереміз.',
        'After all the meetings, check whether the player has won or lost.')),
    ('h', 'def coins_left(self):', 3, T(
        'Считает, сколько монет ещё лежит на карте.',
        'Картада әлі қанша тиын жатқанын санайды.',
        'Counts how many coins are still on the map.')),
    ('n', 'def check_state(self):', 3, T(
        'Герой погиб — проигрыш. Игра не лезет в __health, а спрашивает is_alive(): если правила здоровья поменяются, этот код останется прежним.',
        'Батыр өлді — жеңіліс. Ойын __health-ке кірмей, is_alive() деп сұрайды: денсаулық ережелері өзгерсе де, бұл код өзгермейді.',
        'The hero died: game over. The game does not touch __health, it asks is_alive(): if the health rules change, this code stays the same.')),
    ('n', 'elif self.coins_left() == 0:', 5, T(
        'Монет не осталось — победа. scored следит, чтобы счёт отправили только один раз, а не 60 раз в секунду.',
        'Тиын қалмады — жеңіс. scored есептің секундына 60 рет емес, бір-ақ рет жіберілуін қадағалайды.',
        'No coins left: victory. scored makes sure the score is sent only once, not 60 times a second.')),
    ('h', 'def draw_ui(self, screen):', 15, T(
        'Рисует полоску здоровья, счёт, число монет и надписи YOU WIN / GAME OVER. Здоровье и очки берёт через геттеры.',
        'Денсаулық жолағын, есепті, тиын санын және YOU WIN / GAME OVER жазуларын салады. Денсаулық пен ұпайды геттерлер арқылы алады.',
        'Draws the health bar, the score, the coin count and the YOU WIN / GAME OVER texts. Health and score come through getters.')),
    ('n', 'TreasureGame().run()', 1, T(
        'Последняя строка: создаём объект игры и запускаем цикл. Всё, что выше, — только чертежи; ожить они могут только здесь.',
        'Соңғы жол: ойын объектісін жасап, циклді іске қосамыз. Жоғарыдағының бәрі — тек сызбалар; олар тек осы жерде жанданады.',
        'The last line: create the game object and start the loop. Everything above is only blueprints; they come alive only here.')),
]


def build_tour(src):
    """Разбить код на куски по TOUR. Возвращает [{code, note|hide}] и проверяет покрытие."""
    lines = src.rstrip('\n').split('\n')
    i = 0
    out = []

    def blanks():
        nonlocal i
        start = i
        while i < len(lines) and lines[i].strip() == '':
            i += 1
        if i > start:
            out.append({'code': '\n'.join(lines[start:i])})

    for kind, first, count, text in TOUR:
        blanks()
        assert i < len(lines), 'разбор длиннее кода: ' + first
        assert lines[i].strip().startswith(first), 'строка %d: ждали %r, а там %r' % (i + 1, first, lines[i].strip())
        chunk = lines[i:i + count]
        assert len(chunk) == count, first
        item = {'code': '\n'.join(chunk)}
        item['note' if kind == 'n' else 'hide'] = text
        out.append(item)
        i += count
    blanks()
    assert i == len(lines), 'не разобраны строки с %d: %r' % (i + 1, lines[i])
    assert '\n'.join(x['code'] for x in out) == '\n'.join(lines)
    return out
