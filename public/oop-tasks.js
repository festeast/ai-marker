// Готовый набор задач ООП (IB Computer Science, B3.1: классы, инкапсуляция, static, UML,
// задача в стиле Paper 2) для хакатона и классной работы. Только условия — без заготовок кода.
// Тесты скрытые: код проверки создаёт объекты ученика и вызывает методы; ожидаемый вывод
// посчитан по эталонному решению. Сгенерировано скриптом; тексты на английском, как в курсе.
const OOP_TASKS = [
 {
  "kind": "code",
  "lang": "python",
  "title": "Student (UML to Python)",
  "text": "Write the class Student from this UML class diagram.\n\n  Student\n  - name: String\n  - score: int\n  + Student(name, score)\n  + getName(): String\n  + getScore(): int\n  + setScore(s: int): void\n\n• Both attributes must be private (two underscores).\n• setScore only accepts a score from 0 to 100. Otherwise it prints  Invalid score  and keeps the old score.\n\nExample:\n  s = Student(\"Aruzhan\", 85)\n  s.setScore(120)        → prints Invalid score\n  print(s.getScore())    → 85\n\nRules: write only the class. Hidden tests create your objects and call your methods, and compare what is printed.\nDo not print anything outside the class. To test your own code, put it under  if __name__ == \"__main__\":  (the hidden tests do not run that part).",
  "points": 100,
  "starter": "",
  "reference": "class Student:\n    def __init__(self, name, score):\n        self.__name = name\n        self.__score = score\n\n    def getName(self):\n        return self.__name\n\n    def getScore(self):\n        return self.__score\n\n    def setScore(self, s):\n        if 0 <= s <= 100:\n            self.__score = s\n        else:\n            print(\"Invalid score\")\n",
  "tests": [
   {
    "input": "",
    "output": "Invalid score\n85\nAruzhan 92",
    "visible": false,
    "code": "s = Student(\"Aruzhan\", 85)\ns.setScore(120)\nprint(s.getScore())\ns.setScore(92)\nprint(s.getName(), s.getScore())\n"
   },
   {
    "input": "",
    "output": "0\n100\nInvalid score\n100",
    "visible": false,
    "code": "s = Student(\"Dana\", 50)\ns.setScore(0)\nprint(s.getScore())\ns.setScore(100)\nprint(s.getScore())\ns.setScore(-1)\nprint(s.getScore())\n"
   },
   {
    "input": "",
    "output": "Arman 80\nAigerim 95",
    "visible": false,
    "code": "a = Student(\"Arman\", 70)\nb = Student(\"Aigerim\", 95)\na.setScore(80)\nprint(a.getName(), a.getScore())\nprint(b.getName(), b.getScore())\n"
   },
   {
    "input": "",
    "output": "private\nprivate",
    "visible": false,
    "code": "s = Student(\"Timur\", 60)\ntry:\n    print(s.__score)\nexcept AttributeError:\n    print(\"private\")\ntry:\n    print(s.__name)\nexcept AttributeError:\n    print(\"private\")\n"
   }
  ]
 },
 {
  "kind": "code",
  "lang": "python",
  "title": "BankAccount",
  "text": "Write the class BankAccount.\n\n• BankAccount(owner) — private attributes owner and balance. A new account has balance 0.\n• deposit(amount) — adds the amount only if it is greater than 0.\n• withdraw(amount) — if amount <= balance, takes the money; otherwise prints  Not enough money  and the balance does not change.\n• getBalance() and getOwner() return the values.\n• There must be no setBalance method: the balance changes only through deposit and withdraw.\n\nRules: write only the class. Hidden tests create your objects and call your methods, and compare what is printed.\nDo not print anything outside the class. To test your own code, put it under  if __name__ == \"__main__\":  (the hidden tests do not run that part).",
  "points": 100,
  "starter": "",
  "reference": "class BankAccount:\n    def __init__(self, owner):\n        self.__owner = owner\n        self.__balance = 0\n\n    def deposit(self, amount):\n        if amount > 0:\n            self.__balance = self.__balance + amount\n\n    def withdraw(self, amount):\n        if amount <= self.__balance:\n            self.__balance = self.__balance - amount\n        else:\n            print(\"Not enough money\")\n\n    def getBalance(self):\n        return self.__balance\n\n    def getOwner(self):\n        return self.__owner\n",
  "tests": [
   {
    "input": "",
    "output": "Not enough money\n3000",
    "visible": false,
    "code": "acc = BankAccount(\"Dana\")\nacc.deposit(5000)\nacc.withdraw(2000)\nacc.deposit(-300)\nacc.withdraw(4000)\nprint(acc.getBalance())\n"
   },
   {
    "input": "",
    "output": "Askar 0\nNot enough money\n0",
    "visible": false,
    "code": "acc = BankAccount(\"Askar\")\nprint(acc.getOwner(), acc.getBalance())\nacc.withdraw(1)\nacc.deposit(0)\nacc.deposit(700)\nacc.withdraw(700)\nprint(acc.getBalance())\n"
   },
   {
    "input": "",
    "output": "100 200",
    "visible": false,
    "code": "a = BankAccount(\"A\")\nb = BankAccount(\"B\")\na.deposit(100)\nb.deposit(250)\nb.withdraw(50)\nprint(a.getBalance(), b.getBalance())\n"
   },
   {
    "input": "",
    "output": "1000\nFalse",
    "visible": false,
    "code": "acc = BankAccount(\"Nurlan\")\nacc.deposit(1000)\ntry:\n    acc.__balance = 1000000\nexcept AttributeError:\n    pass\nprint(acc.getBalance())\nprint(hasattr(acc, \"setBalance\"))\n"
   }
  ]
 },
 {
  "kind": "code",
  "lang": "python",
  "title": "Library book: static counter",
  "text": "Write the class Book.\n\n• Book(title, author) — private attributes title, author and borrowed (False at the start).\n• getTitle(), getBorrowed().\n• A static (class) variable booksBorrowed counts how many books are borrowed right now. It is one number shared by all Book objects.\n• setBorrowed(b) sets borrowed to b. The counter goes up by 1 when a book becomes borrowed and down by 1 when it is returned. If the state does not really change (borrowing a book that is already borrowed, returning a book that is not borrowed), the counter must not change.\n• A static method getNumberOfBooksBorrowed() returns the counter. It is called on the class: Book.getNumberOfBooksBorrowed().\n• __str__ returns  title by author , for example  Abai Zholy by Mukhtar Auezov .\n\nRules: write only the class. Hidden tests create your objects and call your methods, and compare what is printed.\nDo not print anything outside the class. To test your own code, put it under  if __name__ == \"__main__\":  (the hidden tests do not run that part).",
  "points": 150,
  "starter": "",
  "reference": "class Book:\n    booksBorrowed = 0\n\n    def __init__(self, title, author):\n        self.__title = title\n        self.__author = author\n        self.__borrowed = False\n\n    def getTitle(self):\n        return self.__title\n\n    def getBorrowed(self):\n        return self.__borrowed\n\n    def setBorrowed(self, b):\n        if b == self.__borrowed:\n            return\n        self.__borrowed = b\n        if b:\n            Book.booksBorrowed = Book.booksBorrowed + 1\n        else:\n            Book.booksBorrowed = Book.booksBorrowed - 1\n\n    @staticmethod\n    def getNumberOfBooksBorrowed():\n        return Book.booksBorrowed\n\n    def __str__(self):\n        return self.__title + \" by \" + self.__author\n",
  "tests": [
   {
    "input": "",
    "output": "1\n1",
    "visible": false,
    "code": "one = Book(\"A\", \"D Larkin\")\ntwo = Book(\"B\", \"C Rington\")\nthree = Book(\"C\", \"A Abed\")\none.setBorrowed(True)\ntwo.setBorrowed(True)\none.setBorrowed(False)\nprint(Book.getNumberOfBooksBorrowed())\nthree.setBorrowed(False)\nprint(Book.getNumberOfBooksBorrowed())\n"
   },
   {
    "input": "",
    "output": "Abai Zholy by Mukhtar Auezov\n1 True",
    "visible": false,
    "code": "b = Book(\"Abai Zholy\", \"Mukhtar Auezov\")\nprint(b)\nb.setBorrowed(True)\nb.setBorrowed(True)\nprint(Book.getNumberOfBooksBorrowed(), b.getBorrowed())\n"
   },
   {
    "input": "",
    "output": "4\nT1 False",
    "visible": false,
    "code": "books = [Book(\"T\" + str(i), \"X\") for i in range(5)]\nfor k in books:\n    k.setBorrowed(True)\nbooks[0].setBorrowed(False)\nbooks[0].setBorrowed(False)\nprint(Book.getNumberOfBooksBorrowed())\nprint(books[1].getTitle(), books[0].getBorrowed())\n"
   },
   {
    "input": "",
    "output": "0\nFalse",
    "visible": false,
    "code": "b = Book(\"Kok Bori\", \"Ilyas Esenberlin\")\nprint(Book.getNumberOfBooksBorrowed())\nprint(b.getBorrowed())\n"
   }
  ]
 },
 {
  "kind": "code",
  "lang": "python",
  "title": "Phone battery",
  "text": "Write the class Phone.\n\n• Phone(model) — private attributes model and battery. The battery starts at 100.\n• use(minutes) — lowers the battery by 1 for every full 2 minutes (5 minutes → 2). The battery never goes below 0.\n• charge() — sets the battery back to 100.\n• getBattery() and getModel().\n\nRules: write only the class. Hidden tests create your objects and call your methods, and compare what is printed.\nDo not print anything outside the class. To test your own code, put it under  if __name__ == \"__main__\":  (the hidden tests do not run that part).",
  "points": 100,
  "starter": "",
  "reference": "class Phone:\n    def __init__(self, model):\n        self.__model = model\n        self.__battery = 100\n\n    def use(self, minutes):\n        self.__battery = self.__battery - minutes // 2\n        if self.__battery < 0:\n            self.__battery = 0\n\n    def charge(self):\n        self.__battery = 100\n\n    def getBattery(self):\n        return self.__battery\n\n    def getModel(self):\n        return self.__model\n",
  "tests": [
   {
    "input": "",
    "output": "Galaxy 85",
    "visible": false,
    "code": "p = Phone(\"Galaxy\")\np.use(30)\nprint(p.getModel(), p.getBattery())\n"
   },
   {
    "input": "",
    "output": "98",
    "visible": false,
    "code": "p = Phone(\"iPhone\")\np.use(5)\np.use(1)\nprint(p.getBattery())\n"
   },
   {
    "input": "",
    "output": "0\n96",
    "visible": false,
    "code": "p = Phone(\"Redmi\")\np.use(500)\nprint(p.getBattery())\np.charge()\np.use(9)\nprint(p.getBattery())\n"
   },
   {
    "input": "",
    "output": "80 100",
    "visible": false,
    "code": "a = Phone(\"A\")\nb = Phone(\"B\")\na.use(40)\nprint(a.getBattery(), b.getBattery())\n"
   }
  ]
 },
 {
  "kind": "code",
  "lang": "python",
  "title": "SalesPerson (Paper 2 style)",
  "text": "A company stores the monthly sales of each salesperson.\n\nWrite the class SalesPerson.\n\n• SalesPerson(id) — private attributes id and sales. sales starts as an empty list.\n• Static variables: bonus1 = 5000 and bonus2 = 2000 (the same for every salesperson).\n• get_id() returns the id.\n• add_sales(amount) adds one month's sales to the end of the list.\n• calculate_total() returns the sum of all sales.\n• calculate_highest() returns the highest monthly sales (0 if there are none). Do not use max() or sum() — use a loop.\n• calculate_bonus() returns the bonus: bonus1 if the total is more than 300000, plus bonus2 if the highest month is more than 20000. Otherwise 0.\n\nRules: write only the class. Hidden tests create your objects and call your methods, and compare what is printed.\nDo not print anything outside the class. To test your own code, put it under  if __name__ == \"__main__\":  (the hidden tests do not run that part).",
  "points": 150,
  "starter": "",
  "reference": "class SalesPerson:\n    bonus1 = 5000\n    bonus2 = 2000\n\n    def __init__(self, id):\n        self.__id = id\n        self.__sales = []\n\n    def get_id(self):\n        return self.__id\n\n    def add_sales(self, amount):\n        self.__sales.append(amount)\n\n    def calculate_total(self):\n        total = 0\n        for x in self.__sales:\n            total = total + x\n        return total\n\n    def calculate_highest(self):\n        highest = 0\n        for x in self.__sales:\n            if x > highest:\n                highest = x\n        return highest\n\n    def calculate_bonus(self):\n        bonus = 0\n        if self.calculate_total() > 300000:\n            bonus = bonus + SalesPerson.bonus1\n        if self.calculate_highest() > 20000:\n            bonus = bonus + SalesPerson.bonus2\n        return bonus\n",
  "tests": [
   {
    "input": "",
    "output": "A6457098 55000 25000",
    "visible": false,
    "code": "e = SalesPerson(\"A6457098\")\nfor x in [12000, 25000, 18000]:\n    e.add_sales(x)\nprint(e.get_id(), e.calculate_total(), e.calculate_highest())\n"
   },
   {
    "input": "",
    "output": "0 0 0",
    "visible": false,
    "code": "e = SalesPerson(\"B1\")\nprint(e.calculate_total(), e.calculate_highest(), e.calculate_bonus())\n"
   },
   {
    "input": "",
    "output": "S0 7000\nS1 0\nS2 2000",
    "visible": false,
    "code": "team = []\nfor i in range(3):\n    team.append(SalesPerson(\"S\" + str(i)))\nfor m in range(12):\n    team[0].add_sales(30000)\n    team[1].add_sales(20000)\n    team[2].add_sales(26000 if m == 0 else 10000)\nfor e in team:\n    print(e.get_id(), e.calculate_bonus())\n"
   },
   {
    "input": "",
    "output": "5000 2000\n7",
    "visible": false,
    "code": "print(SalesPerson.bonus1, SalesPerson.bonus2)\ne = SalesPerson(\"Z\")\ne.add_sales(5)\ne.add_sales(7)\nprint(e.calculate_highest())\n"
   }
  ]
 },
 {
  "kind": "code",
  "lang": "python",
  "title": "Ticket numbers (static)",
  "text": "A cinema gives every ticket a unique number: 1, 2, 3, …\n\nWrite the class Ticket.\n\n• A static variable count — how many tickets have been made. It starts at 0.\n• Ticket(name) — private attributes name and number. The constructor adds 1 to count and gives the new ticket the next number.\n• get_name(), get_number().\n• A static method total() returns how many tickets have been made. It is called on the class: Ticket.total().\n\nRules: write only the class. Hidden tests create your objects and call your methods, and compare what is printed.\nDo not print anything outside the class. To test your own code, put it under  if __name__ == \"__main__\":  (the hidden tests do not run that part).",
  "points": 100,
  "starter": "",
  "reference": "class Ticket:\n    count = 0\n\n    def __init__(self, name):\n        Ticket.count = Ticket.count + 1\n        self.__name = name\n        self.__number = Ticket.count\n\n    def get_name(self):\n        return self.__name\n\n    def get_number(self):\n        return self.__number\n\n    @staticmethod\n    def total():\n        return Ticket.count\n",
  "tests": [
   {
    "input": "",
    "output": "Aliya 1\nBekzat 2",
    "visible": false,
    "code": "a = Ticket(\"Aliya\")\nb = Ticket(\"Bekzat\")\nprint(a.get_name(), a.get_number())\nprint(b.get_name(), b.get_number())\n"
   },
   {
    "input": "",
    "output": "0\n7",
    "visible": false,
    "code": "print(Ticket.total())\nfor i in range(7):\n    Ticket(\"guest\")\nprint(Ticket.total())\n"
   },
   {
    "input": "",
    "output": "3 1 3",
    "visible": false,
    "code": "t = [Ticket(\"p\" + str(i)) for i in range(3)]\nprint(t[2].get_number(), t[0].get_number(), Ticket.total())\n"
   },
   {
    "input": "",
    "output": "private\n1",
    "visible": false,
    "code": "t = Ticket(\"Dias\")\ntry:\n    print(t.__number)\nexcept AttributeError:\n    print(\"private\")\nprint(t.get_number())\n"
   }
  ]
 }
];
