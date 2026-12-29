import Foundation

enum CopyKey {
    case login, register, password, phone, smsCode, next, save, cancel, forgot
    case home, branches, branch, book, packages, profile, logout, deleteAccount
    case cars, addCar, plate, brand, model, year, points, shop, buy, showQR
    case scan, approve, name, surname, settings, language, privacy, retry
    case empty, network, sessionExpired, conflict, resetRequired, smsHint, testSms
    case passwordChanged, deleteConfirm, noCars, remaining, renewal, openMaps, call
    case agenda, pending, confirmed, cancelled, done, expired, moved
    case month, search, service, date, time, car, booked, remove
    case cameraNeeded, cameraDenied, myVouchers, voucher, male, female, sex
    case signOutTitle, offline, errorGeneric, washes, price, invalidPhone, invalidPlate
    case shortPassword, badLogin, choose, bookAction, rescan, loading, code
    case welcome, welcomeSub, noAccount, pickPackage, list, days, washesLeft, packageEnds, activePackage, add
    case chooseMap
    case myPoints, history, referrals, share, buyPoints, amount, toPay
    case noHistory, yourLink, copyLink, copied, how
    case refEarn
    case discounts, qty, total, notEnough, limitReached, all
    case balance, coins, buyMore, noVouchers
    case yourCode, termsTitle, take, currentBalance, newBalance, bought
    case qrExpired
    case removePassConfirm, removeCarConfirm, saved, approved, paymentClosed, paymentFailed, otherMaps, pointPurpose
}

enum Copy {
    static func text(_ lang: String, _ key: CopyKey) -> String {
        switch key {
        case .login: return pick(lang, "შესვლა", "Sign in", "Вход")
        case .register: return pick(lang, "რეგისტრაცია", "Register", "Регистрация")
        case .password: return pick(lang, "პაროლი", "Password", "Пароль")
        case .phone: return pick(lang, "ტელეფონი", "Phone", "Телефон")
        case .smsCode: return pick(lang, "SMS კოდი", "SMS code", "Код из SMS")
        case .next: return pick(lang, "გაგრძელება", "Continue", "Далее")
        case .save: return pick(lang, "შენახვა", "Save", "Сохранить")
        case .cancel: return pick(lang, "გაუქმება", "Cancel", "Отмена")
        case .forgot: return pick(lang, "დაგავიწყდათ პაროლი?", "Forgot password?", "Забыли пароль?")
        case .home: return pick(lang, "მთავარი", "Home", "Главная")
        case .branches: return pick(lang, "რუკა", "Map", "Карта")
        case .branch: return pick(lang, "ფილიალი", "Branch", "Филиал")
        case .book: return pick(lang, "ჯავშანი", "Book", "Запись")
        case .packages: return pick(lang, "პაკეტი", "Package", "Пакет")
        case .profile: return pick(lang, "პროფილი", "Profile", "Профиль")
        case .logout: return pick(lang, "გასვლა", "Sign out", "Выйти")
        case .deleteAccount: return pick(lang, "ანგარიშის წაშლა", "Delete account", "Удалить аккаунт")
        case .cars: return pick(lang, "მანქანები", "Cars", "Машины")
        case .addCar: return pick(lang, "მანქანის დამატება", "Add a car", "Добавить машину")
        case .plate: return pick(lang, "ნომერი", "Plate", "Номер")
        case .brand: return pick(lang, "მარკა", "Brand", "Марка")
        case .model: return pick(lang, "მოდელი", "Model", "Модель")
        case .year: return pick(lang, "წელი", "Year", "Год")
        case .points: return pick(lang, "ქულა", "Points", "Баллы")
        case .shop: return pick(lang, "მაღაზია", "Shop", "Магазин")
        case .buy: return pick(lang, "ყიდვა", "Buy", "Купить")
        case .showQR: return pick(lang, "QR კოდი", "QR code", "QR-код")
        case .scan: return pick(lang, "სკანერი", "Scanner", "Сканер")
        case .approve: return pick(lang, "დადასტურება", "Approve", "Подтвердить")
        case .name: return pick(lang, "სახელი", "Name", "Имя")
        case .surname: return pick(lang, "გვარი", "Surname", "Фамилия")
        case .settings: return pick(lang, "პარამეტრები", "Settings", "Настройки")
        case .language: return pick(lang, "ენა", "Language", "Язык")
        case .privacy: return pick(lang, "კონფიდენციალურობა", "Privacy", "Конфиденциальность")
        case .retry: return pick(lang, "თავიდან", "Try again", "Ещё раз")
        case .empty: return pick(lang, "ჯერ არაფერია", "Nothing here yet", "Пока пусто")
        case .network: return pick(lang, "ქსელი მიუწვდომელია", "No connection", "Нет сети")
        case .sessionExpired: return pick(lang, "სესია ამოიწურა. თავიდან შედით.", "Session ended. Sign in again.", "Сессия закончилась. Войдите снова.")
        case .conflict: return pick(lang, "მოთხოვნა უკვე სრულდება. სცადეთ თავიდან.", "That request is already running. Try again.", "Запрос уже выполняется. Повторите.")
        case .resetRequired: return pick(lang, "ამ პაროლით შესვლა შეჩერებულია. შედით SMS კოდით და პროფილში დააყენეთ ახალი პაროლი.", "This password no longer signs in. Sign in with an SMS code and set a new password in your profile.", "Вход по этому паролю приостановлен. Войдите по SMS-коду и задайте новый пароль в профиле.")
        case .smsHint: return pick(lang, "შეიყვანეთ კოდი, როცა SMS მოგივათ.", "Enter the code when the SMS arrives.", "Введите код, когда придёт SMS.")
        case .testSms: return pick(lang, "სატესტო რეჟიმი. შეიყვანეთ მიღებული კოდი.", "Test mode. Enter the code you received.", "Тестовый режим. Введите полученный код.")
        case .passwordChanged: return pick(lang, "პაროლი შეიცვალა. შედით.", "Password changed. Sign in.", "Пароль изменён. Войдите.")
        case .deleteConfirm: return pick(lang,
            "ანგარიში 90 დღე შენახული იქნება ქულებით, პაკეტებითა და ვაუჩერებით. ამ დროში იმავე ნომრით შესვლისას აღდგება. 90 დღის შემდეგ ყველაფერი საბოლოოდ წაიშლება და ნომერი გათავისუფლდება.",
            "The account is kept for 90 days with its points, packages and vouchers. Sign in with the same number in that time to restore it. After 90 days everything is erased for good and the number is released.",
            "Аккаунт хранится 90 дней с баллами, пакетами и ваучерами. Войдите с тем же номером в течение этого срока, чтобы восстановить его. Через 90 дней всё будет удалено навсегда, номер освободится.")
        case .noCars: return pick(lang, "ჯერ დაამატეთ მანქანა.", "Add a car first.", "Сначала добавьте машину.")
        case .remaining: return pick(lang, "დარჩა", "Left", "Осталось")
        case .renewal: return pick(lang, "ავტოგანახლება", "Auto-renew", "Автопродление")
        case .openMaps: return pick(lang, "რუკა", "Directions", "Маршрут")
        case .call: return pick(lang, "დარეკვა", "Call", "Позвонить")
        case .agenda: return pick(lang, "ჯავშნები", "Bookings", "Записи")
        case .pending: return pick(lang, "მოლოდინი", "Pending", "Ожидание")
        case .confirmed: return pick(lang, "დადასტურებული", "Confirmed", "Подтверждено")
        case .cancelled: return pick(lang, "გაუქმებული", "Cancelled", "Отменено")
        case .done: return pick(lang, "დასრულებული", "Completed", "Завершено")
        case .expired: return pick(lang, "ვადაგასული", "Expired", "Истекло")
        case .moved: return pick(lang, "გადატანილი", "Rescheduled", "Перенесено")
        case .month: return pick(lang, "თვე", "mo", "мес")
        case .search: return pick(lang, "ძებნა", "Search", "Поиск")
        case .service: return pick(lang, "სერვისი", "Service", "Услуга")
        case .date: return pick(lang, "დღე", "Date", "Дата")
        case .time: return pick(lang, "დრო", "Time", "Время")
        case .car: return pick(lang, "მანქანა", "Car", "Машина")
        case .booked: return pick(lang, "ჯავშანი ჩაიწერა", "Booked", "Запись создана")
        case .remove: return pick(lang, "წაშლა", "Remove", "Удалить")
        case .cameraNeeded: return pick(lang, "კამერა საჭიროა QR-ის წასაკითხად.", "Camera is needed to read the QR.", "Камера нужна, чтобы прочитать QR.")
        case .cameraDenied: return pick(lang, "კამერაზე წვდომა უარყოფილია.", "Camera access is off.", "Доступ к камере закрыт.")
        case .myVouchers: return pick(lang, "ჩემი ვაუჩერები", "My vouchers", "Мои ваучеры")
        case .voucher: return pick(lang, "ვაუჩერი", "Voucher", "Ваучер")
        case .male: return pick(lang, "კაცი", "Male", "Мужчина")
        case .female: return pick(lang, "ქალი", "Female", "Женщина")
        case .sex: return pick(lang, "სქესი", "Sex", "Пол")
        case .signOutTitle: return pick(lang, "გამოვიდეთ?", "Sign out?", "Выйти?")
        case .offline: return pick(lang, "სესია ვერ შემოწმდა", "Could not check the session", "Не удалось проверить сессию")
        case .errorGeneric: return pick(lang, "შეცდომა", "Something went wrong", "Ошибка")
        case .washes: return pick(lang, "რეცხვა", "washes", "моек")
        case .price: return pick(lang, "ფასი", "Price", "Цена")
        case .invalidPhone: return pick(lang, "შეიყვანეთ 9-ნიშნა ნომერი, 5-ით.", "Enter a 9-digit number starting with 5.", "Введите 9 цифр, номер с 5.")
        case .invalidPlate: return pick(lang, "ნომერი უნდა იყოს XX-777-XX: 2 ასო, 3 ციფრი, 2 ასო.", "Plate must be XX-777-XX: 2 letters, 3 digits, 2 letters.", "Номер в формате XX-777-XX: 2 буквы, 3 цифры, 2 буквы.")
        case .shortPassword: return pick(lang, "პაროლი მინიმუმ 8 სიმბოლოა.", "Password must be at least 8 characters.", "Пароль не короче 8 символов.")
        case .badLogin: return pick(lang, "არასწორი ტელეფონი ან პაროლი", "Wrong phone or password", "Неверный телефон или пароль")
        case .choose: return pick(lang, "აირჩიეთ", "Choose", "Выберите")
        case .bookAction: return pick(lang, "ჩაწერა", "Book", "Записать")
        case .rescan: return pick(lang, "თავიდან სკანირება", "Scan again", "Сканировать снова")
        case .loading: return pick(lang, "იტვირთება", "Loading", "Загрузка")
        case .code: return pick(lang, "კოდი", "Code", "Код")
        case .welcome: return pick(lang, "მოგესალმებით", "Welcome", "Добро пожаловать")
        case .welcomeSub: return pick(lang, "შეიყვანეთ ტელეფონი და პაროლი შესვლისთვის", "Enter your phone and password to sign in", "Введите телефон и пароль для входа")
        case .noAccount: return pick(lang, "არ გაქვთ ანგარიში?", "No account?", "Нет аккаунта?")
        case .pickPackage: return pick(lang, "შეარჩიე პაკეტი", "Choose a package", "Выберите пакет")
        case .list: return pick(lang, "სია", "List", "Список")
        case .days: return pick(lang, "დღე", "days", "дн.")
        case .washesLeft: return pick(lang, "დარჩენილი რეცხვა", "Washes left", "Осталось моек")
        case .packageEnds: return pick(lang, "პაკეტის ვადა", "Package ends", "Срок пакета")
        case .activePackage: return pick(lang, "აქტიური პაკეტი", "Active package", "Активный пакет")
        case .add: return pick(lang, "დამატება", "Add", "Добавить")
        case .chooseMap: return pick(lang, "აირჩიეთ რუკა", "Choose a map", "Выберите карту")
        case .myPoints: return pick(lang, "ჩემი ქულები", "My points", "Мои баллы")
        case .history: return pick(lang, "ისტორია", "History", "История")
        case .referrals: return pick(lang, "რეფერალები", "Referrals", "Рефералы")
        case .share: return pick(lang, "გაზიარება", "Share", "Поделиться")
        case .buyPoints: return pick(lang, "ქულების ყიდვა", "Buy points", "Купить баллы")
        case .amount: return pick(lang, "რაოდენობა", "Amount", "Количество")
        case .toPay: return pick(lang, "გადასახდელი", "To pay", "К оплате")
        case .noHistory: return pick(lang, "ტრანზაქცია არ არის", "No transactions", "Транзакций нет")
        case .yourLink: return pick(lang, "შენი ბმული", "Your link", "Ваша ссылка")
        case .copyLink: return pick(lang, "კოპირება", "Copy", "Копировать")
        case .copied: return pick(lang, "დაკოპირდა", "Copied", "Скопировано")
        case .how: return pick(lang, "როგორ მუშაობს", "How it works", "Как это работает")
        case .refEarn: return pick(lang, "მიიღე ქულა მათი პაკეტიდან", "Earn points from their package", "Баллы с их пакета")
        case .discounts: return pick(lang, "ფასდაკლებები", "Discounts", "Скидки")
        case .qty: return pick(lang, "რაოდენობა", "Quantity", "Количество")
        case .total: return pick(lang, "სულ", "Total", "Итого")
        case .notEnough: return pick(lang, "ქულა არ გყოფნით", "Not enough points", "Не хватает баллов")
        case .limitReached: return pick(lang, "ამ შეთავაზებაზე ლიმიტი ამოწურულია", "Limit reached for this offer", "Лимит по этому предложению исчерпан")
        case .all: return pick(lang, "ყველა", "All", "Все")
        case .balance: return pick(lang, "ბალანსი", "Balance", "Баланс")
        case .coins: return pick(lang, "ქულები", "points", "баллы")
        case .buyMore: return pick(lang, "კიდევ ყიდვა", "Buy more", "Купить ещё")
        case .noVouchers: return pick(lang, "ვაუჩერები ჯერ არ არის.", "No vouchers yet.", "Ваучеров пока нет.")
        case .yourCode: return pick(lang, "თქვენი ფასდაკლების კოდი:", "Your discount code:", "Ваш код скидки:")
        case .termsTitle: return pick(lang, "მოხმარების პირობები:", "Terms of use:", "Условия использования:")
        case .take: return pick(lang, "აიღე", "Take", "Забрать")
        case .currentBalance: return pick(lang, "მიმდინარე ბალანსი", "Current balance", "Текущий баланс")
        case .newBalance: return pick(lang, "ახალი ბალანსი", "New balance", "Новый баланс")
        case .bought: return pick(lang, "ყიდვა წარმატებით", "Purchased", "Покупка прошла")
        case .qrExpired: return pick(lang, "კოდი აღარ მოქმედებს", "This code has expired", "Код больше не действует")
        case .removePassConfirm: return pick(lang, "პაკეტი წაიშლება. დარჩენილი რეცხვები დაიკარგება.", "The package will be removed. Remaining washes will be lost.", "Пакет будет удалён. Оставшиеся мойки пропадут.")
        case .removeCarConfirm: return pick(lang, "მანქანა წაიშლება.", "The car will be removed.", "Машина будет удалена.")
        case .saved: return pick(lang, "შენახულია", "Saved", "Сохранено")
        case .approved: return pick(lang, "რეცხვა დადასტურდა", "Wash approved", "Мойка подтверждена")
        case .paymentClosed: return pick(lang, "გადახდის გვერდი დაიხურა. სტატუსი განახლდა.", "Payment page closed. Status refreshed.", "Страница оплаты закрыта. Статус обновлён.")
        case .paymentFailed: return pick(lang, "გადახდა არ შესრულდა. თანხა არ ჩამოგეჭრა — სცადე ხელახლა.", "Payment didn't go through. You weren't charged — please try again.", "Оплата не прошла. Деньги не списаны — попробуйте снова.")
        case .pointPurpose: return pick(lang, "ქულები ბალანსია Autopass-ის რეცხვისა და პარტნიორების რეალური სერვისებისთვის.", "Points are a balance for Autopass washes and partners' real-world services.", "Баллы — это баланс для моек Autopass и реальных услуг партнёров.")
        case .otherMaps: return pick(lang, "სხვა რუკა", "Other maps", "Другие карты")
        }
    }

    static func greeting(_ lang: String, _ hour: Int) -> String {
        switch lang {
        case "en":
            if hour < 12 { return "Good morning" }
            if hour < 18 { return "Good afternoon" }
            return "Good evening"
        case "ru":
            if hour < 12 { return "Доброе утро" }
            if hour < 18 { return "Добрый день" }
            return "Добрый вечер"
        default:
            if hour < 12 { return "დილა მშვიდობისა" }
            if hour < 18 { return "გამარჯობა" }
            return "საღამო მშვიდობისა"
        }
    }

    static func pick(_ lang: String, _ ka: String, _ en: String, _ ru: String) -> String {
        switch lang {
        case "en": return en
        case "ru": return ru
        default: return ka
        }
    }
}

/// Copy with numbers in it, or used by one screen only. Single shared words stay in `CopyKey`.
/// Views read the language from `\.appLanguage` and build one of these: `Words(lang: lang)`.
struct Words {
    let lang: String

    func pick(_ ka: String, _ en: String, _ ru: String) -> String {
        Copy.pick(lang, ka, en, ru)
    }

    func key(_ key: CopyKey) -> String {
        Copy.text(lang, key)
    }

    /// Russian plural form: 1 мойка, 2 мойки, 5 моек.
    static func ru(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let tens = n % 100
        let ones = n % 10
        if ones == 1, tens != 11 { return one }
        if (2...4).contains(ones), !(12...14).contains(tens) { return few }
        return many
    }

    func washesLeft(_ n: Int) -> String {
        pick("დარჩენილია \(n) რეცხვა", n == 1 ? "1 wash left" : "\(n) washes left", "Осталось \(n) \(Self.ru(n, "мойка", "мойки", "моек"))")
    }

    func washes(_ n: Int) -> String {
        pick("\(n) რეცხვა", n == 1 ? "1 wash" : "\(n) washes", "\(n) \(Self.ru(n, "мойка", "мойки", "моек"))")
    }

    func activePackages(_ n: Int) -> String { pick("\(n) აქტიური", "\(n) active", "Активных: \(n)") }
    func ofTotal(_ n: Int) -> String { pick("\(n)-დან", "of \(n)", "из \(n)") }
    func washesLeftOf(_ left: Int, _ total: Int) -> String { "\(washesLeft(left)) \(ofTotal(total))" }

    /// The unit after a big day number: "18 | დღე".
    func dayUnit(_ n: Int) -> String { pick("დღე", n == 1 ? "day" : "days", Self.ru(n, "день", "дня", "дней")) }
    /// The unit after a big day number when it reads as time left: "18 | დღე დარჩა".
    func dayLeftUnit(_ n: Int) -> String { pick("დღე დარჩა", n == 1 ? "day left" : "days left", "\(Self.ru(n, "день", "дня", "дней")) осталось") }
    func daysLeft(_ n: Int) -> String { "\(n) \(dayLeftUnit(n))" }

    var unlimited: String { pick("ულიმიტო", "Unlimited", "Безлимит") }
    var usedUpTag: String { pick("რეცხვა ამოიწურა", "No washes left", "Мойки закончились") }
    var details: String { pick("დეტალები ›", "Details ›", "Подробнее ›") }
    var showQR: String { pick("QR კოდის ჩვენება", "Show QR code", "Показать QR-код") }
    var back: String { pick("უკან", "Back", "Назад") }
    var retry: String { pick("თავიდან ცდა", "Try again", "Повторить") }
    var on: String { pick("ჩართულია", "On", "Включено") }
    var off: String { pick("გამორთულია", "Off", "Выключено") }
    func discountAll(_ percent: Int) -> String { pick("−\(percent)% ყველა რეცხვაზე", "−\(percent)% on every wash", "−\(percent)% на каждую мойку") }
    func unlimitedSpoken(_ percent: Int, _ days: Int) -> String {
        pick("ულიმიტო, ფასდაკლება \(percent) პროცენტი, \(days) დღე დარჩა", "Unlimited, \(percent) percent off, \(daysLeft(days))", "Безлимит, скидка \(percent) процентов, \(daysLeft(days))")
    }
    func expiredOn(_ date: String, _ percent: Int) -> String {
        pick("ვადა გაუვიდა \(date) · −\(percent)% აღარ მოქმედებს", "Ended \(date) · −\(percent)% no longer applies", "Истёк \(date) · скидка −\(percent)% больше не действует")
    }
    func validUntil(_ date: String) -> String { pick("მოქმედებს \(Self.kaUntil(date))", "Valid until \(date)", "Действует до \(date)") }

    /// "18 იანვარი" -> "18 იანვრამდე": the month takes -მდე in its own form, not after a hyphen.
    static func kaUntil(_ date: String) -> String {
        for (month, until) in kaMonthsUntil where date.hasSuffix(month) {
            return String(date.dropLast(month.count)) + until
        }
        return date + "-მდე"
    }

    private static let kaMonthsUntil: [(String, String)] = [
        ("იანვარი", "იანვრამდე"), ("თებერვალი", "თებერვლამდე"), ("მარტი", "მარტამდე"), ("აპრილი", "აპრილამდე"),
        ("მაისი", "მაისამდე"), ("ივნისი", "ივნისამდე"), ("ივლისი", "ივლისამდე"), ("აგვისტო", "აგვისტომდე"),
        ("სექტემბერი", "სექტემბრამდე"), ("ოქტომბერი", "ოქტომბრამდე"), ("ნოემბერი", "ნოემბრამდე"), ("დეკემბერი", "დეკემბრამდე"),
    ]
    func pointsSpoken(_ n: Int) -> String { pick("ქულები \(n)", "\(n) points", "Баллы: \(n)") }

    func carCount(_ n: Int) -> String {
        pick("\(n) მანქანა", n == 1 ? "1 car" : "\(n) cars", "\(n) \(Self.ru(n, "машина", "машины", "машин"))")
    }
    func months(_ n: Int) -> String {
        pick("\(n) თვე", n == 1 ? "1 month" : "\(n) months", "\(n) \(Self.ru(n, "месяц", "месяца", "месяцев"))")
    }
    var noPackage: String { pick("აქტიური პაკეტი არ გაქვთ", "No active package", "Нет активного пакета") }
    var personalData: String { pick("სახელი, გვარი, სქესი", "Name, surname, sex", "Имя, фамилия, пол") }
    var numberReleased: String { pick("90 დღე შეგიძლია აღადგინო", "You can restore it for 90 days", "Можно восстановить 90 дней") }
    var accountRestoredTitle: String { pick("ანგარიში აღდგა", "Account restored", "Аккаунт восстановлен") }
    var enterFullCode: String { pick("შეიყვანეთ SMS-ით მიღებული 6-ნიშნა კოდი.", "Enter the 6-digit code from the SMS.", "Введите 6-значный код из SMS.") }
    var accountRestoredBody: String { pick("ქულები, პაკეტები და ვაუჩერები ადგილზეა.", "Your points, packages and vouchers are all here.", "Баллы, пакеты и ваучеры на месте.") }
    var gotIt: String { pick("კარგი", "OK", "Хорошо") }
    var repeatPassword: String { pick("გაიმეორე პაროლი", "Repeat password", "Повторите пароль") }
    var passwordsDiffer: String { pick("პაროლები არ ემთხვევა", "Passwords don't match", "Пароли не совпадают") }
    var resend: String { pick("კოდის ხელახლა გაგზავნა", "Send the code again", "Отправить код снова") }
    func resendIn(_ seconds: Int) -> String {
        pick("ხელახლა გაგზავნა \(seconds) წმ-ში", "Send again in \(seconds) s", "Отправить снова через \(seconds) с")
    }
    var changeNumber: String { pick("ნომრის შეცვლა", "Change number", "Изменить номер") }
    /// Markdown with a link to the privacy policy.
    func consent(_ url: String) -> String {
        pick("ვეთანხმები [კონფიდენციალურობის პოლიტიკას](\(url))", "I agree to the [privacy policy](\(url))", "Я согласен с [политикой конфиденциальности](\(url))")
    }
    var consentSpoken: String { pick("ვეთანხმები კონფიდენციალურობის პოლიტიკას", "I agree to the privacy policy", "Я согласен с политикой конфиденциальности") }
    var consentNeeded: String { pick("გასაგრძელებლად დაეთანხმე კონფიდენციალურობის პოლიტიკას", "To continue, agree to the privacy policy", "Чтобы продолжить, примите политику конфиденциальности") }
    var today: String { pick("დღეს", "Today", "Сегодня") }
    var tomorrow: String { pick("ხვალ", "Tomorrow", "Завтра") }
    var qrOpenedElsewhere: String {
        pick("ეს QR კოდი სხვა ტელეფონზე გაიხსნა და აქ აღარ მუშაობს.", "This QR code was opened on another phone and no longer works here.", "Этот QR-код открыли на другом телефоне, здесь он больше не работает.")
    }
    var nameRequired: String {
        pick("სახელი და გვარი ცარიელი ვერ დარჩება. ჩაწერე ან დატოვე როგორც იყო.", "Name and surname can't be left empty. Type them in or keep them as they were.", "Имя и фамилия не могут быть пустыми. Введите их или оставьте как было.")
    }
    var qrFailed: String { pick("QR კოდი არ მუშაობს", "This QR code didn't work", "QR-код не сработал") }
    func afterApproval(_ n: Int) -> String { pick("დადასტურების შემდეგ — \(n)", "after approval: \(n)", "после подтверждения: \(n)") }
    var branchesTitle: String { pick("ფილიალები", "Branches", "Филиалы") }
    var openNow: String { pick("ღიაა", "Open", "Открыто") }
    var closedNow: String { pick("დაკეტილია", "Closed", "Закрыто") }
    var openingHours: String { pick("სამუშაო საათები", "Opening hours", "Часы работы") }
    var services: String { pick("სერვისები", "Services", "Услуги") }
    var pointsEmptyHint: String {
        pick("ქულებს მიიღებ მოწვეული მეგობრების პაკეტებიდან ან ბარათით შეიძენ.", "You earn points from the packages of friends you invite, or buy them by card.", "Баллы приходят за пакеты приглашённых друзей или покупаются картой.")
    }
    var noCarPackage: String { pick("პაკეტი არ აქვს", "No package", "Нет пакета") }
    var generation: String { pick("თაობა", "Generation", "Поколение") }
    var modification: String { pick("მოდიფიკაცია", "Modification", "Модификация") }
    var fuel: String { pick("საწვავის ტიპი", "Fuel type", "Тип топлива") }
    var bodyType: String { pick("ძარის ტიპი", "Body type", "Тип кузова") }
    var petrol: String { pick("ბენზინი", "Petrol", "Бензин") }
    // An example plate: "XX-777-XX ... 7 ციფრი" read as "7 digits".
    var plateHint: String { pick("ნომრის ფორმატი: AB-123-CD (ლათინური ასოები)", "Plate format: AB-123-CD (Latin letters)", "Формат номера: AB-123-CD (латинские буквы)") }
    var myPackages: String { pick("ჩემი პაკეტები", "My packages", "Мои пакеты") }
    var countAndPeriod: String { pick("რეცხვების რაოდენობა და ვადა", "Number of washes and period", "Количество моек и срок") }
    var period: String { pick("ვადა", "Period", "Срок") }
    var washTitle: String { pick("რეცხვა", "Washes", "Мойки") }
    var voucherActive: String { pick("აქტიური", "Active", "Активен") }
    var voucherUsed: String { pick("გამოყენებული", "Used", "Использован") }
    var voucherUnavailable: String { pick("აღარ მოქმედებს", "No longer valid", "Больше не действует") }
    var voucherExpired: String { pick("ვადაგასული", "Expired", "Срок истёк") }
    /// The owner's rule shown before buying a voucher.
    func voucherLimit(_ n: Int) -> String {
        pick(
            "ერთ მომხმარებელზე გაიცემა მხოლოდ \(n) ვაუჩერი",
            n == 1 ? "Only 1 voucher per person" : "Only \(n) vouchers per person",
            "Не более \(n) \(Self.ru(n, "ваучера", "ваучеров", "ваучеров")) на человека"
        )
    }
    var offerOver: String { pick("ამ შეთავაზებას ვადა გაუვიდა", "This offer has ended", "Срок предложения истёк") }
    var activeVouchers: String { pick("აქტიური", "Active", "Активные") }
    var noActiveVouchers: String { pick("აქტიური ვაუჩერი არ გაქვს.", "You have no active vouchers.", "Активных ваучеров нет.") }
    var noVoucherHistory: String { pick("გამოყენებული ვაუჩერები ჯერ არ არის.", "No used vouchers yet.", "Использованных ваучеров пока нет.") }
    var showCodeToPartner: String { pick("კოდი აჩვენე პარტნიორს", "Show this code to the partner", "Покажите код партнёру") }
    func boughtOn(_ date: String) -> String { pick("ნაყიდია: \(date)", "Bought: \(date)", "Куплен: \(date)") }
    func usedOn(_ date: String) -> String { pick("გამოყენებულია: \(date)", "Used: \(date)", "Использован: \(date)") }
    func pay(_ price: String) -> String { pick("გადახდა · \(price)", "Pay · \(price)", "Оплатить · \(price)") }

    static func languageName(_ code: String) -> String {
        switch code {
        case "en": return "English"
        case "ru": return "Русский"
        default: return "ქართული"
        }
    }
}

/// "+995 599 12 34 56" for a Georgian mobile number, the raw text otherwise.
func spokenPhone(_ raw: String) -> String {
    var digits = raw.filter(\.isNumber)
    if digits.count == 12, digits.hasPrefix("995") { digits.removeFirst(3) }
    guard digits.count == 9 else { return raw }
    var parts: [String] = []
    var index = digits.startIndex
    for size in [3, 2, 2, 2] {
        let end = digits.index(index, offsetBy: size)
        parts.append(String(digits[index..<end]))
        index = end
    }
    return "+995 " + parts.joined(separator: " ")
}
