# Набор ООП-задач (IB CS B3.1) для хакатона: условие, эталон, тесты с кодом проверки.
# Запуск: python3 tools/oop-tasks.py public/oop-tasks.js
# Выход: JS-файл public/oop-tasks.js с ожидаемым выводом, посчитанным по эталону.
import io, json, sys, contextlib

TASKS = []

def task(title, points, text, reference, drivers):
    TASKS.append(dict(title=title, points=points, text=text.strip(), reference=reference.strip() + '\n', drivers=[d.strip() + '\n' for d in drivers]))

RULES = """
Rules: write only the class. Hidden tests create your objects and call your methods, and compare what is printed.
Do not print anything outside the class. To test your own code, put it under  if __name__ == "__main__":  (the hidden tests do not run that part).
"""

task('Student (UML to Python)', 100, """
Write the class Student from this UML class diagram.

  Student
  - name: String
  - score: int
  + Student(name, score)
  + getName(): String
  + getScore(): int
  + setScore(s: int): void

• Both attributes must be private (two underscores).
• setScore only accepts a score from 0 to 100. Otherwise it prints  Invalid score  and keeps the old score.

Example:
  s = Student("Aruzhan", 85)
  s.setScore(120)        → prints Invalid score
  print(s.getScore())    → 85
""" + RULES, '''
class Student:
    def __init__(self, name, score):
        self.__name = name
        self.__score = score

    def getName(self):
        return self.__name

    def getScore(self):
        return self.__score

    def setScore(self, s):
        if 0 <= s <= 100:
            self.__score = s
        else:
            print("Invalid score")
''', [
'''
s = Student("Aruzhan", 85)
s.setScore(120)
print(s.getScore())
s.setScore(92)
print(s.getName(), s.getScore())
''', '''
s = Student("Dana", 50)
s.setScore(0)
print(s.getScore())
s.setScore(100)
print(s.getScore())
s.setScore(-1)
print(s.getScore())
''', '''
a = Student("Arman", 70)
b = Student("Aigerim", 95)
a.setScore(80)
print(a.getName(), a.getScore())
print(b.getName(), b.getScore())
''', '''
s = Student("Timur", 60)
try:
    print(s.__score)
except AttributeError:
    print("private")
try:
    print(s.__name)
except AttributeError:
    print("private")
'''])

task('BankAccount', 100, """
Write the class BankAccount.

• BankAccount(owner) — private attributes owner and balance. A new account has balance 0.
• deposit(amount) — adds the amount only if it is greater than 0.
• withdraw(amount) — if amount <= balance, takes the money; otherwise prints  Not enough money  and the balance does not change.
• getBalance() and getOwner() return the values.
• There must be no setBalance method: the balance changes only through deposit and withdraw.
""" + RULES, '''
class BankAccount:
    def __init__(self, owner):
        self.__owner = owner
        self.__balance = 0

    def deposit(self, amount):
        if amount > 0:
            self.__balance = self.__balance + amount

    def withdraw(self, amount):
        if amount <= self.__balance:
            self.__balance = self.__balance - amount
        else:
            print("Not enough money")

    def getBalance(self):
        return self.__balance

    def getOwner(self):
        return self.__owner
''', [
'''
acc = BankAccount("Dana")
acc.deposit(5000)
acc.withdraw(2000)
acc.deposit(-300)
acc.withdraw(4000)
print(acc.getBalance())
''', '''
acc = BankAccount("Askar")
print(acc.getOwner(), acc.getBalance())
acc.withdraw(1)
acc.deposit(0)
acc.deposit(700)
acc.withdraw(700)
print(acc.getBalance())
''', '''
a = BankAccount("A")
b = BankAccount("B")
a.deposit(100)
b.deposit(250)
b.withdraw(50)
print(a.getBalance(), b.getBalance())
''', '''
acc = BankAccount("Nurlan")
acc.deposit(1000)
try:
    acc.__balance = 1000000
except AttributeError:
    pass
print(acc.getBalance())
print(hasattr(acc, "setBalance"))
'''])

task('Library book: static counter', 150, """
Write the class Book.

• Book(title, author) — private attributes title, author and borrowed (False at the start).
• getTitle(), getBorrowed().
• A static (class) variable booksBorrowed counts how many books are borrowed right now. It is one number shared by all Book objects.
• setBorrowed(b) sets borrowed to b. The counter goes up by 1 when a book becomes borrowed and down by 1 when it is returned. If the state does not really change (borrowing a book that is already borrowed, returning a book that is not borrowed), the counter must not change.
• A static method getNumberOfBooksBorrowed() returns the counter. It is called on the class: Book.getNumberOfBooksBorrowed().
• __str__ returns  title by author , for example  Abai Zholy by Mukhtar Auezov .
""" + RULES, '''
class Book:
    booksBorrowed = 0

    def __init__(self, title, author):
        self.__title = title
        self.__author = author
        self.__borrowed = False

    def getTitle(self):
        return self.__title

    def getBorrowed(self):
        return self.__borrowed

    def setBorrowed(self, b):
        if b == self.__borrowed:
            return
        self.__borrowed = b
        if b:
            Book.booksBorrowed = Book.booksBorrowed + 1
        else:
            Book.booksBorrowed = Book.booksBorrowed - 1

    @staticmethod
    def getNumberOfBooksBorrowed():
        return Book.booksBorrowed

    def __str__(self):
        return self.__title + " by " + self.__author
''', [
'''
one = Book("A", "D Larkin")
two = Book("B", "C Rington")
three = Book("C", "A Abed")
one.setBorrowed(True)
two.setBorrowed(True)
one.setBorrowed(False)
print(Book.getNumberOfBooksBorrowed())
three.setBorrowed(False)
print(Book.getNumberOfBooksBorrowed())
''', '''
b = Book("Abai Zholy", "Mukhtar Auezov")
print(b)
b.setBorrowed(True)
b.setBorrowed(True)
print(Book.getNumberOfBooksBorrowed(), b.getBorrowed())
''', '''
books = [Book("T" + str(i), "X") for i in range(5)]
for k in books:
    k.setBorrowed(True)
books[0].setBorrowed(False)
books[0].setBorrowed(False)
print(Book.getNumberOfBooksBorrowed())
print(books[1].getTitle(), books[0].getBorrowed())
''', '''
b = Book("Kok Bori", "Ilyas Esenberlin")
print(Book.getNumberOfBooksBorrowed())
print(b.getBorrowed())
'''])

task('Phone battery', 100, """
Write the class Phone.

• Phone(model) — private attributes model and battery. The battery starts at 100.
• use(minutes) — lowers the battery by 1 for every full 2 minutes (5 minutes → 2). The battery never goes below 0.
• charge() — sets the battery back to 100.
• getBattery() and getModel().
""" + RULES, '''
class Phone:
    def __init__(self, model):
        self.__model = model
        self.__battery = 100

    def use(self, minutes):
        self.__battery = self.__battery - minutes // 2
        if self.__battery < 0:
            self.__battery = 0

    def charge(self):
        self.__battery = 100

    def getBattery(self):
        return self.__battery

    def getModel(self):
        return self.__model
''', [
'''
p = Phone("Galaxy")
p.use(30)
print(p.getModel(), p.getBattery())
''', '''
p = Phone("iPhone")
p.use(5)
p.use(1)
print(p.getBattery())
''', '''
p = Phone("Redmi")
p.use(500)
print(p.getBattery())
p.charge()
p.use(9)
print(p.getBattery())
''', '''
a = Phone("A")
b = Phone("B")
a.use(40)
print(a.getBattery(), b.getBattery())
'''])

task('SalesPerson (Paper 2 style)', 150, """
A company stores the monthly sales of each salesperson.

Write the class SalesPerson.

• SalesPerson(id) — private attributes id and sales. sales starts as an empty list.
• Static variables: bonus1 = 5000 and bonus2 = 2000 (the same for every salesperson).
• get_id() returns the id.
• add_sales(amount) adds one month's sales to the end of the list.
• calculate_total() returns the sum of all sales.
• calculate_highest() returns the highest monthly sales (0 if there are none). Do not use max() or sum() — use a loop.
• calculate_bonus() returns the bonus: bonus1 if the total is more than 300000, plus bonus2 if the highest month is more than 20000. Otherwise 0.
""" + RULES, '''
class SalesPerson:
    bonus1 = 5000
    bonus2 = 2000

    def __init__(self, id):
        self.__id = id
        self.__sales = []

    def get_id(self):
        return self.__id

    def add_sales(self, amount):
        self.__sales.append(amount)

    def calculate_total(self):
        total = 0
        for x in self.__sales:
            total = total + x
        return total

    def calculate_highest(self):
        highest = 0
        for x in self.__sales:
            if x > highest:
                highest = x
        return highest

    def calculate_bonus(self):
        bonus = 0
        if self.calculate_total() > 300000:
            bonus = bonus + SalesPerson.bonus1
        if self.calculate_highest() > 20000:
            bonus = bonus + SalesPerson.bonus2
        return bonus
''', [
'''
e = SalesPerson("A6457098")
for x in [12000, 25000, 18000]:
    e.add_sales(x)
print(e.get_id(), e.calculate_total(), e.calculate_highest())
''', '''
e = SalesPerson("B1")
print(e.calculate_total(), e.calculate_highest(), e.calculate_bonus())
''', '''
team = []
for i in range(3):
    team.append(SalesPerson("S" + str(i)))
for m in range(12):
    team[0].add_sales(30000)
    team[1].add_sales(20000)
    team[2].add_sales(26000 if m == 0 else 10000)
for e in team:
    print(e.get_id(), e.calculate_bonus())
''', '''
print(SalesPerson.bonus1, SalesPerson.bonus2)
e = SalesPerson("Z")
e.add_sales(5)
e.add_sales(7)
print(e.calculate_highest())
'''])

task('Ticket numbers (static)', 100, """
A cinema gives every ticket a unique number: 1, 2, 3, …

Write the class Ticket.

• A static variable count — how many tickets have been made. It starts at 0.
• Ticket(name) — private attributes name and number. The constructor adds 1 to count and gives the new ticket the next number.
• get_name(), get_number().
• A static method total() returns how many tickets have been made. It is called on the class: Ticket.total().
""" + RULES, '''
class Ticket:
    count = 0

    def __init__(self, name):
        Ticket.count = Ticket.count + 1
        self.__name = name
        self.__number = Ticket.count

    def get_name(self):
        return self.__name

    def get_number(self):
        return self.__number

    @staticmethod
    def total():
        return Ticket.count
''', [
'''
a = Ticket("Aliya")
b = Ticket("Bekzat")
print(a.get_name(), a.get_number())
print(b.get_name(), b.get_number())
''', '''
print(Ticket.total())
for i in range(7):
    Ticket("guest")
print(Ticket.total())
''', '''
t = [Ticket("p" + str(i)) for i in range(3)]
print(t[2].get_number(), t[0].get_number(), Ticket.total())
''', '''
t = Ticket("Dias")
try:
    print(t.__number)
except AttributeError:
    print("private")
print(t.get_number())
'''])

out = []
for tk in TASKS:
    tests = []
    for d in tk['drivers']:
        src = "__name__ = 'solution'\n" + tk['reference'] + "\n\n__name__ = '__main__'\n" + d
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            exec(compile(src, 'main.py', 'exec'), {'__name__': '__main__'})
        tests.append({'input': '', 'output': buf.getvalue().rstrip(), 'visible': False, 'code': d})
    out.append({'kind': 'code', 'lang': 'python', 'title': tk['title'], 'text': tk['text'], 'points': tk['points'],
                'starter': '', 'reference': tk['reference'], 'tests': tests})
js = ("// Готовый набор задач ООП (IB Computer Science, B3.1: классы, инкапсуляция, static, UML,\n"
      "// задача в стиле Paper 2) для хакатона и классной работы. Только условия — без заготовок кода.\n"
      "// Тесты скрытые: код проверки создаёт объекты ученика и вызывает методы; ожидаемый вывод\n"
      "// посчитан по эталонному решению. Сгенерировано скриптом; тексты на английском, как в курсе.\n"
      "const OOP_TASKS = " + json.dumps(out, ensure_ascii=False, indent=1) + ";\n")
open(sys.argv[1], 'w').write(js)
for tk in out:
    print(tk['title'], [x['output'] for x in tk['tests']])
