import Foundation

/// Copy for the points price, promo codes, account settings, help, reviews and the manager tools.
extension Words {
    // MARK: Sign-up invite

    var inviteCode: String { pick("მოწვევის კოდი (არასავალდებულო)", "Invite code (optional)", "Код приглашения (необязательно)") }
    var inviteCodeHint: String { pick("5 სიმბოლო, მაგ. AB12C", "5 characters, e.g. AB12C", "5 символов, напр. AB12C") }

    var tooManyAttempts: String {
        pick("ძალიან ბევრი მცდელობაა. სცადე ერთ წუთში.", "Too many attempts. Try again in a minute.", "Слишком много попыток. Попробуйте через минуту.")
    }

    // MARK: Points and promo codes

    var pointPrice: String { pick("1 ქულის ფასი", "Price of 1 point", "Цена 1 балла") }
    func pointsRange(_ min: Int, _ max: Int) -> String {
        pick("ერთ ჯერზე \(min)–\(max) ქულა", "\(min)–\(max) points at a time", "От \(min) до \(max) баллов за раз")
    }
    var promoCode: String { pick("პრომო კოდი", "Promo code", "Промокод") }
    var apply: String { pick("გამოყენება", "Apply", "Применить") }
    var applied: String { pick("გამოყენებულია", "Applied", "Применён") }
    var subtotal: String { pick("ფასი", "Price", "Цена") }
    var priceDiscount: String { pick("ფასდაკლება", "Discount", "Скидка") }
    func promoDiscount(_ percent: Int) -> String { pick("პრომო კოდი −\(percent)%", "Promo code −\(percent)%", "Промокод −\(percent)%") }
    var havePromo: String { pick("გაქვს პრომო კოდი?", "Have a promo code?", "Есть промокод?") }
    var activatePromo: String { pick("პრომო კოდის აქტივაცია", "Activate a promo code", "Активировать промокод") }
    var activatePromoHint: String {
        pick("ქულების კოდი ქულებს მაშინვე დაგარიცხავს. ფასდაკლების კოდი ქულების ყიდვისას გამოიყენება.",
             "A points code adds points right away. A discount code is used when you buy points.",
             "Код на баллы начислит их сразу. Код на скидку применяется при покупке баллов.")
    }
    var activate: String { pick("აქტივაცია", "Activate", "Активировать") }
    func promoForPurchase(_ percent: Int) -> String {
        pick("კოდი მიღებულია: −\(percent)% ქულების ყიდვაზე", "Code accepted: −\(percent)% on buying points", "Код принят: −\(percent)% на покупку баллов")
    }
    func promoPointsAdded(_ points: Int) -> String {
        pick("დაგერიცხა \(points) ქულა", "\(points) points added", "Начислено баллов: \(points)")
    }

    // MARK: Account

    var notifications: String { pick("შეტყობინებები", "Notifications", "Уведомления") }
    var pushBooking: String { pick("ჯავშნები", "Bookings", "Записи") }
    var pushBookingHint: String { pick("დადასტურება, გადატანა, გაუქმება", "Confirmed, moved or cancelled", "Подтверждение, перенос, отмена") }
    var pushRenewal: String { pick("პაკეტის ვადა", "Package end", "Срок пакета") }
    var pushRenewalHint: String { pick("შეხსენება ვადის გასვლამდე", "A reminder before a package ends", "Напоминание до конца пакета") }
    var pushPromo: String { pick("აქციები", "Offers", "Акции") }
    var pushPromoHint: String { pick("ფასდაკლებები და სიახლეები", "Discounts and news", "Скидки и новости") }
    var pushBlocked: String {
        pick("შეტყობინებები iPhone-ის პარამეტრებში გამორთულია", "Notifications are off in iPhone Settings", "Уведомления выключены в настройках iPhone")
    }
    var openSettings: String { pick("პარამეტრების გახსნა", "Open Settings", "Открыть настройки") }

    var changePhone: String { pick("ტელეფონის ნომერი", "Phone number", "Номер телефона") }
    func currentPhone(_ phone: String) -> String { pick("ახლანდელი ნომერი: \(phone)", "Current number: \(phone)", "Текущий номер: \(phone)") }
    var newPhone: String { pick("ახალი ნომერი", "New number", "Новый номер") }
    var otherNumber: String { pick("სხვა ნომერი", "Another number", "Другой номер") }

    var email: String { pick("ელფოსტა", "Email", "Эл. почта") }
    var noEmail: String { pick("არ არის მითითებული", "Not set", "Не указана") }
    var verified: String { pick("დადასტურებულია", "Verified", "Подтверждена") }
    var notVerified: String { pick("დაუდასტურებელი", "Not verified", "Не подтверждена") }
    var emailCode: String { pick("კოდი წერილიდან", "Code from the email", "Код из письма") }
    var sendCode: String { pick("კოდის გაგზავნა", "Send code", "Отправить код") }
    var confirm: String { pick("დადასტურება", "Confirm", "Подтвердить") }
    var badEmail: String { pick("შეიყვანე სწორი ელფოსტა", "Enter a valid email", "Введите корректный адрес") }
    func emailSent(_ email: String) -> String { pick("კოდი გაიგზავნა: \(email)", "Code sent to \(email)", "Код отправлен на \(email)") }
    var emailVerified: String { pick("ელფოსტა დადასტურებულია", "Email verified", "Почта подтверждена") }

    var changePassword: String { pick("პაროლის შეცვლა", "Change password", "Сменить пароль") }
    var newPassword: String { pick("ახალი პაროლი", "New password", "Новый пароль") }
    func passwordSmsHint(_ phone: String) -> String {
        pick("კოდს SMS-ით გამოგიგზავნით ნომერზე \(phone)", "We'll text a code to \(phone)", "Отправим код по SMS на \(phone)")
    }

    // MARK: Help

    var help: String { pick("დახმარება და კონტაქტი", "Help and contacts", "Помощь и контакты") }
    var faq: String { pick("ხშირი კითხვები", "Questions", "Частые вопросы") }
    var website: String { pick("ვებგვერდი", "Website", "Сайт") }
    var address: String { pick("მისამართი", "Address", "Адрес") }
    var hours: String { pick("სამუშაო საათები", "Working hours", "Часы работы") }

    // MARK: Cars, branches, reviews

    var editCar: String { pick("რედაქტირება", "Edit", "Изменить") }
    var carActions: String { pick("მანქანის მოქმედებები", "Car actions", "Действия с машиной") }
    var filterServices: String { pick("სერვისის ფილტრი", "Filter by service", "Фильтр по услугам") }
    var rateBranch: String { pick("შეაფასე სამრეცხაო", "Rate this car wash", "Оценить мойку") }
    var reviewComment: String { pick("კომენტარი (არასავალდებულო)", "Comment (optional)", "Комментарий (необязательно)") }
    var sendReview: String { pick("გაგზავნა", "Send", "Отправить") }
    var pickStars: String { pick("აირჩიე ვარსკვლავები", "Pick the stars", "Выберите звёзды") }
    var reviewThanks: String { pick("მადლობა შეფასებისთვის!", "Thanks for the review!", "Спасибо за отзыв!") }
    func starsSpoken(_ n: Int) -> String {
        pick("\(n) ვარსკვლავი", n == 1 ? "1 star" : "\(n) stars", "\(n) \(Self.ru(n, "звезда", "звезды", "звёзд"))")
    }

    // MARK: Manager

    var stats: String { pick("სტატისტიკა", "Stats", "Статистика") }
    var from: String { pick("დან", "From", "С") }
    var to: String { pick("მდე", "To", "По") }
    var allBookings: String { pick("სულ ჯავშანი", "All bookings", "Всего записей") }
    var bookings: String { pick("ჯავშნები", "Bookings", "Записи") }
    var qrWashes: String { pick("QR რეცხვები", "QR washes", "Мойки по QR") }
    var walkIn: String { pick("ჯავშნის გარეშე", "Walk-in", "Без записи") }
    var booked: String { pick("ჯავშნით", "Booked", "По записи") }
    var companyCar: String { pick("კომპანიის", "Company", "Компания") }
    var visitActionsHint: String { pick("დადასტურება, გადატანა ან გაუქმება", "Confirm, move or cancel", "Подтвердить, перенести или отменить") }
    var confirmVisit: String { pick("დადასტურება", "Confirm", "Подтвердить") }
    var completeVisit: String { pick("შესრულებულია", "Mark as done", "Выполнено") }
    var moveVisit: String { pick("გადატანა", "Move", "Перенести") }
    var cancelVisit: String { pick("ჯავშნის გაუქმება", "Cancel booking", "Отменить запись") }
    var newTime: String { pick("ახალი დრო", "New time", "Новое время") }
    var visitClosed: String { pick("ეს ჯავშანი დასრულებულია, ცვლილება აღარ შეიძლება", "This booking is closed and can't be changed", "Запись закрыта, изменить нельзя") }
}
