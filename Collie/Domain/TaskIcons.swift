import Foundation

struct TaskIcon: Equatable, Identifiable {
    var id: String { key }
    var key: String
    var emoji: String
    var background: String
    var keywords: [String]
    var group: String
}

let taskIconGroups = [
    "hygiene", "home", "kitchen", "school", "play", "sport", "pets", "family", "health", "media", "out", "other",
]

let taskIconMatchOrder = [
    "toys", "puzzle", "robot", "chess", "game", "theater", "camera", "art", "music", "dishes", "table", "veggies", "milk", "cake", "laundry", "iron", "coat", "trash", "recycle", "window", "tools", "key", "shower", "soap", "hair", "nails", "tooth", "glasses", "pill", "doctor", "backpack", "math", "globe", "pencil", "laptop", "book", "bus", "cat", "fish", "bird", "rabbit", "paw", "bike", "swim", "dance", "martial", "ski", "skate", "gym", "run", "ball", "gift", "party", "mail", "baby", "heart", "phone", "headphones", "battery", "tv", "clock", "bed", "moon", "shirt", "shoes", "water", "apple", "sandwich", "cook", "cart", "plant", "toilet", "light", "umbrella", "snow", "sun", "camping", "beach", "car", "home", "walk", "broom",
]

let taskIcons: [TaskIcon] = [
    icon("tooth", "🦷", "#e3f0ff", ["зуб", "teeth", "brush teeth"], "hygiene"),
    icon("shower", "🚿", "#e3f0ff", ["душ", "мыться", "купа", "shower", "bath"], "hygiene"),
    icon("soap", "🧼", "#e3f0ff", ["руки", "мыло", "wash hands", "soap"], "hygiene"),
    icon("hair", "💇", "#ece9ff", ["волос", "причес", "hair", "comb"], "hygiene"),
    icon("nails", "💅", "#ece9ff", ["ногт", "маникюр", "nails"], "hygiene"),
    icon("glasses", "👓", "#e3f0ff", ["очки", "очков", "glasses"], "hygiene"),
    icon("toilet", "🚽", "#e3f0ff", ["туалет", "унитаз", "toilet", "bathroom"], "hygiene"),
    icon("bed", "🛏️", "#e3f0ff", ["кроват", "постел", "заправ", "bed", "make the bed"], "home"),
    icon("moon", "🌙", "#ece9ff", ["спать", "сон", "выключ", "sleep", "bedtime"], "home"),
    icon("clock", "⏰", "#fff2df", ["будильн", "встать", "просну", "alarm", "wake up"], "home"),
    icon("light", "💡", "#fff2df", ["свет", "ламп", "light", "lamp"], "home"),
    icon("broom", "🧹", "#fff2df", ["убор", "убрать", "пылесос", "комнат", "чист", "tidy", "vacuum", "clean", "room"], "home"),
    icon("trash", "🗑️", "#fff2df", ["мусор", "вынести", "trash", "garbage", "bin"], "home"),
    icon("recycle", "♻️", "#e3f8ee", ["вторсыр", "переработ", "раздельный сбор", "recycle"], "home"),
    icon("window", "🪟", "#e3f0ff", ["окон", "подокон", "window"], "home"),
    icon("laundry", "🧺", "#e3f0ff", ["стирк", "бель", "развесить", "laundry", "wash clothes"], "home"),
    icon("iron", "👔", "#e3f0ff", ["глад", "утюг", "iron", "ironing"], "home"),
    icon("shirt", "👕", "#e3f0ff", ["одеть", "одежд", "одеться", "dress", "clothes"], "home"),
    icon("coat", "🧥", "#e3f0ff", ["куртк", "пальто", "шапк", "вареж", "coat", "jacket", "hat"], "home"),
    icon("shoes", "👟", "#fff2df", ["обув", "кроссов", "ботин", "shoes"], "home"),
    icon("tools", "🔧", "#fff2df", ["починить", "ремонт", "отвёрт", "fix", "repair"], "home"),
    icon("key", "🔑", "#fff2df", ["ключи", "запереть", "закрыть дверь", "keys", "lock the"], "home"),
    icon("dishes", "🍽️", "#e3f8ee", ["посуд", "тарел", "dishes", "wash up"], "kitchen"),
    icon("table", "🍴", "#e3f8ee", ["накрыть стол", "сервир", "прибор", "set the table"], "kitchen"),
    icon("cook", "🍳", "#e3f8ee", ["завтрак", "ужин", "кухн", "готов", "еда", "cook", "kitchen", "breakfast", "dinner"], "kitchen"),
    icon("sandwich", "🥪", "#e3f8ee", ["обед", "бутер", "ланч", "lunch", "sandwich"], "kitchen"),
    icon("apple", "🍎", "#e3f8ee", ["фрукт", "яблок", "перекус", "fruit", "snack", "apple"], "kitchen"),
    icon("veggies", "🥦", "#e3f8ee", ["овощ", "салат", "veg", "salad"], "kitchen"),
    icon("milk", "🥛", "#e3f0ff", ["молоко", "кефир", "йогурт", "milk", "yogurt"], "kitchen"),
    icon("water", "🚰", "#e3f0ff", ["пить воду", "стакан воды", "попить", "water", "drink water"], "kitchen"),
    icon("cake", "🎂", "#ece9ff", ["торт", "пирожн", "cake", "birthday cake"], "kitchen"),
    icon("cart", "🛒", "#fff2df", ["магазин", "покуп", "продукт", "shop", "buy", "grocery"], "kitchen"),
    icon("backpack", "🎒", "#e3f0ff", ["рюкзак", "портфель", "собрать", "backpack", "pack"], "school"),
    icon("book", "📚", "#e3f0ff", ["урок", "домашк", "школ", "тетрад", "чита", "книг", "homework", "school", "read", "book", "study"], "school"),
    icon("pencil", "✏️", "#ece9ff", ["писа", "пропис", "каранд", "write", "pencil"], "school"),
    icon("laptop", "💻", "#e3f0ff", ["компьютер", "ноут", "планшет", "computer", "laptop", "tablet"], "school"),
    icon("math", "🔢", "#e3f0ff", ["математик", "примеры", "сложен", "вычита", "math", "arithmetic"], "school"),
    icon("globe", "🌍", "#e3f8ee", ["английск", "испанск", "китайск", "иностран", "географ", "языки", "english", "spanish", "language"], "school"),
    icon("chess", "♟️", "#e3f0ff", ["шахмат", "шашки", "chess", "checkers"], "school"),
    icon("bus", "🚌", "#e3f0ff", ["автобус", "школьн", "bus"], "school"),
    icon("toys", "🧸", "#ece9ff", ["игруш", "конструктор", "машинк", "toy", "lego"], "play"),
    icon("puzzle", "🧩", "#ece9ff", ["пазл", "головолом", "puzzle"], "play"),
    icon("art", "🎨", "#ece9ff", ["рисова", "лепк", "поделк", "творч", "draw", "craft", "art"], "play"),
    icon("music", "🎵", "#ece9ff", ["музык", "пианино", "скрипк", "гитар", "песня", "piano", "music"], "play"),
    icon("game", "🎮", "#ece9ff", ["видеоигр", "приставк", "консол", "console", "xbox", "playstation"], "play"),
    icon("robot", "🤖", "#e3f0ff", ["робот", "robot"], "play"),
    icon("theater", "🎭", "#ece9ff", ["театр", "спектакл", "theater", "drama"], "play"),
    icon("camera", "📷", "#e3f0ff", ["фотоаппарат", "снимать фото", "камера", "camera"], "play"),
    icon("ball", "⚽", "#e3f8ee", ["спорт", "зарядк", "футбол", "тренир", "sport", "exercise", "soccer"], "sport"),
    icon("run", "🏃", "#e3f8ee", ["пробеж", "бег", "run", "jog"], "sport"),
    icon("bike", "🚲", "#e3f8ee", ["велосипед", "самокат", "bike", "cycle"], "sport"),
    icon("swim", "🏊", "#e3f0ff", ["плав", "бассейн", "swim", "pool"], "sport"),
    icon("dance", "💃", "#ece9ff", ["танц", "dance"], "sport"),
    icon("gym", "🤸", "#e3f8ee", ["гимнаст", "акробат", "растяжк", "gymnastics"], "sport"),
    icon("martial", "🥋", "#fff2df", ["карате", "дзюдо", "тхеквон", "единоборств", "айкидо", "ушу", "karate", "judo"], "sport"),
    icon("ski", "⛷️", "#e3f0ff", ["лыж", "ski"], "sport"),
    icon("skate", "⛸️", "#e3f0ff", ["коньк", "фигур", "skate", "ice skate"], "sport"),
    icon("walk", "🚶", "#e3f0ff", ["прогул", "на улиц", "в парк", "walk", "outside", "stroll"], "out"),
    icon("plant", "🪴", "#e3f8ee", ["полив", "цвет", "растен", "water the", "plant"], "home"),
    icon("cat", "🐱", "#fff2df", ["кошк", "котик", "кота", "кошку", "котёнок", "котенк", "cat", "kitten"], "pets"),
    icon("paw", "🐕", "#fff2df", ["пёс", "пёсик", "собак", "корм", "выгул", "питом", "dog", "pet", "walk the"], "pets"),
    icon("fish", "🐠", "#e3f0ff", ["рыбк", "аквариум", "fish", "aquarium"], "pets"),
    icon("bird", "🐦", "#e3f0ff", ["попуга", "птичк", "канарейк", "bird", "parrot"], "pets"),
    icon("rabbit", "🐰", "#ece9ff", ["кролик", "хомяк", "морская свин", "rabbit", "hamster"], "pets"),
    icon("baby", "👶", "#ece9ff", ["младш", "братик", "сестрён", "сестрен", "малыш", "sibling", "baby", "brother", "sister"], "family"),
    icon("heart", "💛", "#ece9ff", ["помочь", "добро", "обнять", "help", "kind"], "family"),
    icon("gift", "🎁", "#ece9ff", ["подарок", "подари", "gift", "present"], "family"),
    icon("party", "🎉", "#ece9ff", ["праздник", "день рожден", "гостей", "party", "birthday"], "family"),
    icon("mail", "✉️", "#e3f0ff", ["написать письмо", "открытк", "почта", "letter", "postcard"], "family"),
    icon("phone", "📱", "#e3f0ff", ["телефон", "экран", "phone", "screen"], "media"),
    icon("tv", "📺", "#e3f0ff", ["телевиз", "мульт", "tv", "cartoon"], "media"),
    icon("headphones", "🎧", "#ece9ff", ["наушник", "громкость", "headphones"], "media"),
    icon("battery", "🔋", "#fff2df", ["зарядк", "зарядить", "charge", "charger"], "media"),
    icon("pill", "💊", "#e3f8ee", ["витамин", "лекарств", "таблетк", "vitamin", "medicine"], "health"),
    icon("doctor", "🩺", "#e3f0ff", ["врач", "поликлин", "больниц", "осмотр", "прививк", "doctor", "clinic"], "health"),
    icon("car", "🚗", "#fff2df", ["машин", "поездк", "car", "trip"], "out"),
    icon("home", "🏠", "#fff2df", ["домой", "прийти домой", "home"], "out"),
    icon("umbrella", "☔", "#e3f0ff", ["зонтик", "дожд", "umbrella", "rain"], "out"),
    icon("snow", "❄️", "#e3f0ff", ["снег", "снеговик", "снежк", "snow"], "out"),
    icon("sun", "☀️", "#fff2df", ["солнцезащит", "крем от солнца", "sunscreen"], "out"),
    icon("camping", "⛺", "#e3f8ee", ["палатк", "поход", "костёр", "костер", "camp", "hike"], "out"),
    icon("beach", "🏖️", "#fff2df", ["пляж", "на море", "beach"], "out"),
    icon("spark", "✨", "#ece9ff", [], "other"),
]

func taskIcon(_ key: String?) -> TaskIcon {
    taskIcons.first { $0.key == key } ?? taskIcons.first { $0.key == "spark" }!
}

func suggestTaskIcon(_ title: String) -> String {
    let text = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if text.isEmpty { return "spark" }
    for key in taskIconMatchOrder {
        guard let words = taskIcons.first(where: { $0.key == key })?.keywords else { continue }
        if words.contains(where: { !$0.isEmpty && text.contains($0) }) { return key }
    }
    return "spark"
}

func taskIconsMatching(_ query: String, label: (String) -> String) -> [TaskIcon] {
    let text = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if text.isEmpty { return taskIcons }
    return taskIcons.filter { icon in
        label(icon.key).lowercased().contains(text) || icon.keywords.contains { $0.lowercased().contains(text) }
    }
}

private func icon(_ key: String, _ emoji: String, _ background: String, _ keywords: [String], _ group: String) -> TaskIcon {
    TaskIcon(key: key, emoji: emoji, background: background, keywords: keywords, group: group)
}
