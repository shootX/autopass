package ge.autopass.app.i18n

// Ported from the iOS Words struct and its extensions. Keep the three languages in step with iOS.
class Words(val lang: String) {
    fun pick(ka: String, en: String, ru: String): String = Copy.pick(lang, ka, en, ru)
    fun key(key: CopyKey): String = Copy.text(lang, key)

    // ---- Copy.swift

    // Russian plural form: 1 мойка, 2 мойки, 5 моек.
    fun ru(n: Int, one: String, few: String, many: String): String = Words.ru(n, one, few, many)

    fun washesLeft(n: Int): String = run {
        pick("დარჩენილია ${n} რეცხვა", if (n == 1) "1 wash left" else "${n} washes left", "Осталось ${n} ${ru(n, "мойка", "мойки", "моек")}")
    }

    fun washes(n: Int): String = run {
        pick("${n} რეცხვა", if (n == 1) "1 wash" else "${n} washes", "${n} ${ru(n, "мойка", "мойки", "моек")}")
    }

    fun activePackages(n: Int): String = run { pick("${n} აქტიური", "${n} active", "Активных: ${n}") }
    fun ofTotal(n: Int): String = run { pick("${n}-დან", "of ${n}", "из ${n}") }
    fun washesLeftOf(left: Int, total: Int): String = run { "${washesLeft(left)} ${ofTotal(total)}" }

    // The unit after a big day number: "18 | დღე".
    fun dayUnit(n: Int): String = run { pick("დღე", if (n == 1) "day" else "days", ru(n, "день", "дня", "дней")) }
    // The unit after a big day number when it reads as time left: "18 | დღე დარჩა".
    fun dayLeftUnit(n: Int): String = run { pick("დღე დარჩა", if (n == 1) "day left" else "days left", "${ru(n, "день", "дня", "дней")} осталось") }
    fun daysLeft(n: Int): String = run { "${n} ${dayLeftUnit(n)}" }

    val unlimited: String get() = run { pick("ულიმიტო", "Unlimited", "Безлимит") }
    val usedUpTag: String get() = run { pick("რეცხვა ამოიწურა", "No washes left", "Мойки закончились") }
    val details: String get() = run { pick("დეტალები ›", "Details ›", "Подробнее ›") }
    val showQR: String get() = run { pick("QR კოდის ჩვენება", "Show QR code", "Показать QR-код") }
    val back: String get() = run { pick("უკან", "Back", "Назад") }
    val retry: String get() = run { pick("თავიდან ცდა", "Try again", "Повторить") }
    val on: String get() = run { pick("ჩართულია", "On", "Включено") }
    val off: String get() = run { pick("გამორთულია", "Off", "Выключено") }
    fun discountAll(percent: Int): String = run { pick("−${percent}% ყველა რეცხვაზე", "−${percent}% on every wash", "−${percent}% на каждую мойку") }
    fun unlimitedSpoken(percent: Int, days: Int): String = run {
        pick("ულიმიტო, ფასდაკლება ${percent} პროცენტი, ${days} დღე დარჩა", "Unlimited, ${percent} percent off, ${daysLeft(days)}", "Безлимит, скидка ${percent} процентов, ${daysLeft(days)}")
    }
    fun expiredOn(date: String, percent: Int): String = run {
        pick("ვადა გაუვიდა ${date} · −${percent}% აღარ მოქმედებს", "Ended ${date} · −${percent}% no longer applies", "Истёк ${date} · скидка −${percent}% больше не действует")
    }
    fun validUntil(date: String): String = run { pick("მოქმედებს ${date}-მდე", "Valid until ${date}", "Действует до ${date}") }
    fun pointsSpoken(n: Int): String = run { pick("ქულები ${n}", "${n} points", "Баллы: ${n}") }

    fun carCount(n: Int): String = run {
        pick("${n} მანქანა", if (n == 1) "1 car" else "${n} cars", "${n} ${ru(n, "машина", "машины", "машин")}")
    }
    fun months(n: Int): String = run {
        pick("${n} თვე", if (n == 1) "1 month" else "${n} months", "${n} ${ru(n, "месяц", "месяца", "месяцев")}")
    }
    val noPackage: String get() = run { pick("აქტიური პაკეტი არ გაქვთ", "No active package", "Нет активного пакета") }
    val personalData: String get() = run { pick("სახელი, გვარი, სქესი", "Name, surname, sex", "Имя, фамилия, пол") }
    val numberReleased: String get() = run { pick("90 დღე შეგიძლია აღადგინო", "You can restore it for 90 days", "Можно восстановить 90 дней") }
    val accountRestoredTitle: String get() = run { pick("ანგარიში აღდგა", "Account restored", "Аккаунт восстановлен") }
    val enterFullCode: String get() = run { pick("შეიყვანეთ SMS-ით მიღებული 6-ნიშნა კოდი.", "Enter the 6-digit code from the SMS.", "Введите 6-значный код из SMS.") }
    val accountRestoredBody: String get() = run { pick("ქულები, პაკეტები და ვაუჩერები ადგილზეა.", "Your points, packages and vouchers are all here.", "Баллы, пакеты и ваучеры на месте.") }
    val gotIt: String get() = run { pick("კარგი", "OK", "Хорошо") }
    val repeatPassword: String get() = run { pick("გაიმეორე პაროლი", "Repeat password", "Повторите пароль") }
    val passwordsDiffer: String get() = run { pick("პაროლები არ ემთხვევა", "Passwords don't match", "Пароли не совпадают") }
    val resend: String get() = run { pick("კოდის ხელახლა გაგზავნა", "Send the code again", "Отправить код снова") }
    fun resendIn(seconds: Int): String = run {
        pick("ხელახლა გაგზავნა ${seconds} წმ-ში", "Send again in ${seconds} s", "Отправить снова через ${seconds} с")
    }
    val changeNumber: String get() = run { pick("ნომრის შეცვლა", "Change number", "Изменить номер") }
    // Markdown with a link to the privacy policy.
    fun consent(url: String): String = run {
        pick("ვეთანხმები [კონფიდენციალურობის პოლიტიკას](${url})", "I agree to the [privacy policy](${url})", "Я согласен с [политикой конфиденциальности](${url})")
    }
    val consentSpoken: String get() = run { pick("ვეთანხმები კონფიდენციალურობის პოლიტიკას", "I agree to the privacy policy", "Я согласен с политикой конфиденциальности") }
    val consentNeeded: String get() = run { pick("გასაგრძელებლად დაეთანხმე კონფიდენციალურობის პოლიტიკას", "To continue, agree to the privacy policy", "Чтобы продолжить, примите политику конфиденциальности") }
    val today: String get() = run { pick("დღეს", "Today", "Сегодня") }
    val tomorrow: String get() = run { pick("ხვალ", "Tomorrow", "Завтра") }
    val qrOpenedElsewhere: String get() = run {
        pick("ეს QR კოდი სხვა ტელეფონზე გაიხსნა და აქ აღარ მუშაობს.", "This QR code was opened on another phone and no longer works here.", "Этот QR-код открыли на другом телефоне, здесь он больше не работает.")
    }
    val nameRequired: String get() = run {
        pick("სახელი და გვარი ცარიელი ვერ დარჩება. ჩაწერე ან დატოვე როგორც იყო.", "Name and surname can't be left empty. Type them in or keep them as they were.", "Имя и фамилия не могут быть пустыми. Введите их или оставьте как было.")
    }
    val qrFailed: String get() = run { pick("QR კოდი არ მუშაობს", "This QR code didn't work", "QR-код не сработал") }
    fun afterApproval(n: Int): String = run { pick("დადასტურების შემდეგ — ${n}", "after approval: ${n}", "после подтверждения: ${n}") }
    val branchesTitle: String get() = run { pick("ფილიალები", "Branches", "Филиалы") }
    val openNow: String get() = run { pick("ღიაა", "Open", "Открыто") }
    val closedNow: String get() = run { pick("დაკეტილია", "Closed", "Закрыто") }
    val openingHours: String get() = run { pick("სამუშაო საათები", "Opening hours", "Часы работы") }
    val services: String get() = run { pick("სერვისები", "Services", "Услуги") }
    val pointsEmptyHint: String get() = run {
        pick("ქულებს მიიღებ მოწვეული მეგობრების პაკეტებიდან ან ბარათით შეიძენ.", "You earn points from the packages of friends you invite, or buy them by card.", "Баллы приходят за пакеты приглашённых друзей или покупаются картой.")
    }
    val noCarPackage: String get() = run { pick("პაკეტი არ აქვს", "No package", "Нет пакета") }
    val generation: String get() = run { pick("თაობა", "Generation", "Поколение") }
    val modification: String get() = run { pick("მოდიფიკაცია", "Modification", "Модификация") }
    val fuel: String get() = run { pick("საწვავის ტიპი", "Fuel type", "Тип топлива") }
    val bodyType: String get() = run { pick("ძარის ტიპი", "Body type", "Тип кузова") }
    val petrol: String get() = run { pick("ბენზინი", "Petrol", "Бензин") }
    val plateHint: String get() = run { pick("ნომერი: XX-777-XX, X ლათინური ასოა, 7 ციფრი", "Plate: XX-777-XX, X is a Latin letter, 7 a digit", "Номер: XX-777-XX, X — латинская буква, 7 — цифра") }
    val myPackages: String get() = run { pick("ჩემი პაკეტები", "My packages", "Мои пакеты") }
    val countAndPeriod: String get() = run { pick("რეცხვების რაოდენობა და ვადა", "Number of washes and period", "Количество моек и срок") }
    val period: String get() = run { pick("ვადა", "Period", "Срок") }
    val washTitle: String get() = run { pick("რეცხვა", "Washes", "Мойки") }
    val voucherActive: String get() = run { pick("აქტიური", "Active", "Активен") }
    val voucherUsed: String get() = run { pick("გამოყენებული", "Used", "Использован") }
    val voucherUnavailable: String get() = run { pick("აღარ მოქმედებს", "No longer valid", "Больше не действует") }
    val voucherExpired: String get() = run { pick("ვადაგასული", "Expired", "Срок истёк") }
    // The owner's rule shown before buying a voucher.
    fun voucherLimit(n: Int): String = run {
        pick(
            "ერთ მომხმარებელზე გაიცემა მხოლოდ ${n} ვაუჩერი",
            if (n == 1) "Only 1 voucher per person" else "Only ${n} vouchers per person",
            "Не более ${n} ${ru(n, "ваучера", "ваучеров", "ваучеров")} на человека"
        )
    }
    val offerOver: String get() = run { pick("ამ შეთავაზებას ვადა გაუვიდა", "This offer has ended", "Срок предложения истёк") }
    val activeVouchers: String get() = run { pick("აქტიური", "Active", "Активные") }
    val noActiveVouchers: String get() = run { pick("აქტიური ვაუჩერი არ გაქვს.", "You have no active vouchers.", "Активных ваучеров нет.") }
    val noVoucherHistory: String get() = run { pick("გამოყენებული ვაუჩერები ჯერ არ არის.", "No used vouchers yet.", "Использованных ваучеров пока нет.") }
    val showCodeToPartner: String get() = run { pick("კოდი აჩვენე პარტნიორს", "Show this code to the partner", "Покажите код партнёру") }
    fun boughtOn(date: String): String = run { pick("ნაყიდია: ${date}", "Bought: ${date}", "Куплен: ${date}") }
    fun usedOn(date: String): String = run { pick("გამოყენებულია: ${date}", "Used: ${date}", "Использован: ${date}") }
    fun pay(price: String): String = run { pick("გადახდა · ${price}", "Pay · ${price}", "Оплатить · ${price}") }

    companion object {
        // Russian plural form: 1 мойка, 2 мойки, 5 моек.
        fun ru(n: Int, one: String, few: String, many: String): String {
            val tens = n % 100
            val ones = n % 10
            if (ones == 1 && tens != 11) return one
            if (ones in 2..4 && tens !in 12..14) return few
            return many
        }

        fun languageName(code: String): String = when (code) {
            "en" -> "English"
            "ru" -> "Русский"
            else -> "ქართული"
        }
    }


    // ---- CarBodyViews.swift

    val bodyToChoose: String get() = run { pick("ძარის ტიპი დასაზუსტებელია", "Body type to be confirmed", "Тип кузова нужно уточнить") }
    val bodyNotKnown: String get() = run { pick("ძარის ტიპი ჯერ ვერ დადგინდა", "Body type not known yet", "Тип кузова пока не определён") }
    val bodyBlocks: String get() = run {
        pick("სანამ ძარის ტიპი არ დადასტურდება, ამ მანქანისთვის პაკეტი და QR კოდი მიუწვდომელია. სხვა მანქანები ჩვეულებრივ მუშაობს.",
             "Until the body type is confirmed, packages and the QR code are not available for this car. Your other cars work as usual.",
             "Пока тип кузова не подтверждён, пакет и QR-код для этой машины недоступны. Остальные машины работают как обычно.")
    }
    val bodyIncomplete: String get() = run {
        pick("კატალოგი ამ მოდელის ყველა ვარიანტს არ ასახელებს. თუ შენი ძარა სიაში არ არის, მიმართე მხარდაჭერას.",
             "The catalog does not name every variant of this model. If your body type is not listed, contact support.",
             "Каталог называет не все варианты этой модели. Если вашего кузова нет в списке, обратитесь в поддержку.")
    }
    val bodyPick: String get() = run { pick("ძარის ტიპის არჩევა", "Choose the body type", "Выбрать тип кузова") }
    val bodyCheck: String get() = run { pick("ხელახლა შემოწმება", "Check again", "Проверить снова") }
    val bodyCompanyNote: String get() = run {
        pick("ძარის ტიპი დასაზუსტებელია: აირჩიე „მანქანებში“. მანამდე QR კოდი არ მუშაობს.",
             "The body type needs confirming: choose it in Cars. Until then the QR code doesn't work.",
             "Тип кузова нужно уточнить: выберите его в разделе «Машины». До этого QR-код не работает.")
    }


    // ---- CarColors.swift

    val colorPrompt: String get() = run { pick("აკრიფე ან აირჩიე სიიდან", "Type or pick from the list", "Введите или выберите из списка") }
    val otherColor: String get() = run { pick("სხვა", "Other", "Другой") }
    val otherColorHint: String get() = run { pick("ჩაწერე ფერი ხელით", "Type the colour yourself", "Введите цвет вручную") }
    val colorList: String get() = run { pick("ფერების სია", "Colour list", "Список цветов") }


    // ---- CompanyViews.swift

    fun fleetInviteTitle(company: String): String = run {
        val name = if (company.isEmpty()) pick("კომპანია", "A company", "Компания") else company
        pick("${name} ამ მანქანას თავის ავტოპარკში ამატებს", "${name} wants to add this car to its fleet", "${name} добавляет эту машину в свой автопарк")
    }

    val fleetInviteBody: String get() = run {
        pick(
            "ეს მანქანა აპში უკვე გაქვს. თუ დაეთანხმები, ის კომპანიის მანქანა გახდება: მას კომპანია მართავს, სანამ კომპანიისაა, აპიდან ვერ წაშლი, და თუ კომპანია მძღოლს შეცვლის, მანქანა და მასზე ნაყიდი პაკეტები ახალ მძღოლთან გადავა. თუ უარს იტყვი, მანქანა და პაკეტები შენთან რჩება.",
            "You already have this car in the app. If you agree, it becomes a company car: the company manages it, you can't remove it from the app while it's theirs, and if the company changes the driver, the car and the packages bought for it move to the new driver. If you say no, the car and its packages stay yours.",
            "Эта машина уже есть у вас в приложении. Если согласитесь, она станет машиной компании: ею управляет компания, удалить её из приложения, пока она у компании, нельзя, а если компания сменит водителя, машина и купленные для неё пакеты перейдут к новому водителю. Если откажетесь, машина и пакеты останутся у вас."
        )
    }

    val fleetInviteAccept: String get() = run { pick("ვეთანხმები", "I agree", "Согласен") }
    val fleetInviteDecline: String get() = run { pick("არ ვეთანხმები", "No, keep it mine", "Не согласен") }

    fun companyCar(name: String): String = run {
        val label = pick("კომპანიის მანქანა", "Company car", "Машина компании")
        if (name.isEmpty()) label else "${label} · ${name}"
    }

    val companyDiscount: String get() = run { pick("ირეცხება კომპანიის ფასდაკლებით", "Washes at the company discount", "Моется со скидкой компании") }
    val companyModeWashes: String get() = run { pick("რეცხვის პაკეტით", "Wash package", "По пакету моек") }
    val companyModeDiscount: String get() = run { pick("ფასდაკლებით", "Discount", "Со скидкой") }

    /** A company car is never sold a package: the company gives it one (owner's rule, 2026-12-04). */
    val companyAssignsPackage: String get() = run {
        pick(
            "ეს კომპანიის მანქანაა. მასზე პაკეტი არ იყიდება: პაკეტს კომპანია ანიჭებს.",
            "This is a company car. Packages aren't sold for it: the company gives it its package.",
            "Это машина компании. Пакет для неё не покупается: пакет назначает компания.",
        )
    }
    val companyOnlyCars: String get() = run {
        pick(
            "შენი ყველა მანქანა კომპანიისაა. პაკეტს მათ კომპანია ანიჭებს, ყიდვა მხოლოდ პირად მანქანაზეა.",
            "All your cars belong to a company. The company gives them their package; packages are sold for private cars only.",
            "Все ваши машины принадлежат компании. Пакет им назначает компания, купить пакет можно только для личной машины.",
        )
    }

    val companyPaysOnSite: String get() = run { pick("მძღოლი იხდის ადგილზე", "The driver pays on site", "Водитель платит на месте") }



    fun companyLeft(n: Int): String = run {
        pick("კომპანიას დარჩა ${n}", "${n} left for the company", "У компании осталось ${n}")
    }


    fun companyReason(code: String, fallback: String): String = run {
        when (code) {
        "no_washes" -> pick("მანქანას რეცხვა აღარ დარჩა.", "The car has no washes left.", "У машины не осталось моек.")
        "car_blocked" -> pick("კომპანიის ეს მანქანა დაბლოკილია.", "This company car is blocked.", "Эта машина компании заблокирована.")
        "company_blocked" -> pick("კომპანია დაბლოკილია. რეცხვა ვერ დადასტურდება.", "The company is blocked. The wash can't be approved.", "Компания заблокирована. Мойку нельзя подтвердить.")
        "body_unconfirmed" -> pick("მანქანის ძარის ტიპი დადასტურებული არ არის. რეცხვა ვერ დადასტურდება.", "The car's body type is not confirmed. The wash can't be approved.", "Тип кузова машины не подтверждён. Мойку нельзя подтвердить.")
        "discount_not_ready" -> pick("მანქანა ფასდაკლებით ირეცხება, მაგრამ კომპანიას ამ ძარის ტიპზე ფასდაკლება არ აქვს.", "The car washes at a discount, but the company has no discount for this body type.", "Машина моется со скидкой, но у компании нет скидки для этого типа кузова.")
        else -> if (fallback.isEmpty()) pick("რეცხვა ვერ დადასტურდება.", "The wash can't be approved.", "Мойку нельзя подтвердить.") else fallback
        }
    }


    // ---- DiscountPackage.swift

    val discountPackages: String get() = run { pick("ფასდაკლების პაკეტები", "Discount packages", "Пакеты со скидкой") }
    fun discountTitle(percent: Int): String = run { pick("−${percent}% ყველა რეცხვაზე", "−${percent}% on every wash", "−${percent}% на каждую мойку") }
    fun discountDays(days: Int): String = run { pick("${days} დღე", "${days} days", "${days} дней") }
    fun discountLimit(washes: Int, days: Int): String = run {
        pick("${washes} რეცხვა ${days} დღეში", "${this.washes(washes)} in ${days} days", "${this.washes(washes)} за ${days} дней")
    }


    // ---- MoreWords.swift

    // Sign-up invite

    val inviteCode: String get() = run { pick("მოწვევის კოდი (არასავალდებულო)", "Invite code (optional)", "Код приглашения (необязательно)") }
    val inviteCodeHint: String get() = run { pick("5 სიმბოლო, მაგ. AB12C", "5 characters, e.g. AB12C", "5 символов, напр. AB12C") }

    val tooManyAttempts: String get() = run {
        pick("ძალიან ბევრი მცდელობაა. სცადე ერთ წუთში.", "Too many attempts. Try again in a minute.", "Слишком много попыток. Попробуйте через минуту.")
    }

    // Points and promo codes

    val pointPrice: String get() = run { pick("1 ქულის ფასი", "Price of 1 point", "Цена 1 балла") }
    fun pointsRange(min: Int, max: Int): String = run {
        pick("ერთ ჯერზე ${min}–${max} ქულა", "${min}–${max} points at a time", "От ${min} до ${max} баллов за раз")
    }
    val promoCode: String get() = run { pick("პრომო კოდი", "Promo code", "Промокод") }
    val apply: String get() = run { pick("გამოყენება", "Apply", "Применить") }
    val applied: String get() = run { pick("გამოყენებულია", "Applied", "Применён") }
    val subtotal: String get() = run { pick("ფასი", "Price", "Цена") }
    val priceDiscount: String get() = run { pick("ფასდაკლება", "Discount", "Скидка") }
    fun promoDiscount(percent: Int): String = run { pick("პრომო კოდი −${percent}%", "Promo code −${percent}%", "Промокод −${percent}%") }
    val havePromo: String get() = run { pick("გაქვს პრომო კოდი?", "Have a promo code?", "Есть промокод?") }
    val activatePromo: String get() = run { pick("პრომო კოდის აქტივაცია", "Activate a promo code", "Активировать промокод") }
    val activatePromoHint: String get() = run {
        pick("ქულების კოდი ქულებს მაშინვე დაგარიცხავს. ფასდაკლების კოდი ქულების ყიდვისას გამოიყენება.",
             "A points code adds points right away. A discount code is used when you buy points.",
             "Код на баллы начислит их сразу. Код на скидку применяется при покупке баллов.")
    }
    val activate: String get() = run { pick("აქტივაცია", "Activate", "Активировать") }
    fun promoForPurchase(percent: Int): String = run {
        pick("კოდი მიღებულია: −${percent}% ქულების ყიდვაზე", "Code accepted: −${percent}% on buying points", "Код принят: −${percent}% на покупку баллов")
    }
    fun promoPointsAdded(points: Int): String = run {
        pick("დაგერიცხა ${points} ქულა", "${points} points added", "Начислено баллов: ${points}")
    }

    // Account

    val notifications: String get() = run { pick("შეტყობინებები", "Notifications", "Уведомления") }
    val pushBooking: String get() = run { pick("ჯავშნები", "Bookings", "Записи") }
    val pushBookingHint: String get() = run { pick("დადასტურება, გადატანა, გაუქმება", "Confirmed, moved or cancelled", "Подтверждение, перенос, отмена") }
    val pushRenewal: String get() = run { pick("პაკეტის ვადა", "Package end", "Срок пакета") }
    val pushRenewalHint: String get() = run { pick("შეხსენება ვადის გასვლამდე", "A reminder before a package ends", "Напоминание до конца пакета") }
    val pushPromo: String get() = run { pick("აქციები", "Offers", "Акции") }
    val pushPromoHint: String get() = run { pick("ფასდაკლებები და სიახლეები", "Discounts and news", "Скидки и новости") }
    val pushBlocked: String get() = run {
        pick("შეტყობინებები ტელეფონის პარამეტრებში გამორთულია", "Notifications are off in phone settings", "Уведомления выключены в настройках телефона")
    }
    val openSettings: String get() = run { pick("პარამეტრების გახსნა", "Open Settings", "Открыть настройки") }

    val changePhone: String get() = run { pick("ტელეფონის ნომერი", "Phone number", "Номер телефона") }
    fun currentPhone(phone: String): String = run { pick("ახლანდელი ნომერი: ${phone}", "Current number: ${phone}", "Текущий номер: ${phone}") }
    val newPhone: String get() = run { pick("ახალი ნომერი", "New number", "Новый номер") }
    val otherNumber: String get() = run { pick("სხვა ნომერი", "Another number", "Другой номер") }

    val email: String get() = run { pick("ელფოსტა", "Email", "Эл. почта") }
    val noEmail: String get() = run { pick("არ არის მითითებული", "Not set", "Не указана") }
    val verified: String get() = run { pick("დადასტურებულია", "Verified", "Подтверждена") }
    val notVerified: String get() = run { pick("დაუდასტურებელი", "Not verified", "Не подтверждена") }
    val emailCode: String get() = run { pick("კოდი წერილიდან", "Code from the email", "Код из письма") }
    val sendCode: String get() = run { pick("კოდის გაგზავნა", "Send code", "Отправить код") }
    val confirm: String get() = run { pick("დადასტურება", "Confirm", "Подтвердить") }
    val badEmail: String get() = run { pick("შეიყვანე სწორი ელფოსტა", "Enter a valid email", "Введите корректный адрес") }
    fun emailSent(email: String): String = run { pick("კოდი გაიგზავნა: ${email}", "Code sent to ${email}", "Код отправлен на ${email}") }
    val emailVerified: String get() = run { pick("ელფოსტა დადასტურებულია", "Email verified", "Почта подтверждена") }

    val changePassword: String get() = run { pick("პაროლის შეცვლა", "Change password", "Сменить пароль") }
    val newPassword: String get() = run { pick("ახალი პაროლი", "New password", "Новый пароль") }
    fun passwordSmsHint(phone: String): String = run {
        pick("კოდს SMS-ით გამოგიგზავნით ნომერზე ${phone}", "We'll text a code to ${phone}", "Отправим код по SMS на ${phone}")
    }

    // Help

    val help: String get() = run { pick("დახმარება და კონტაქტი", "Help and contacts", "Помощь и контакты") }
    val faq: String get() = run { pick("ხშირი კითხვები", "Questions", "Частые вопросы") }
    val website: String get() = run { pick("ვებგვერდი", "Website", "Сайт") }
    val address: String get() = run { pick("მისამართი", "Address", "Адрес") }
    val hours: String get() = run { pick("სამუშაო საათები", "Working hours", "Часы работы") }

    // Cars, branches, reviews

    val editCar: String get() = run { pick("რედაქტირება", "Edit", "Изменить") }
    val carActions: String get() = run { pick("მანქანის მოქმედებები", "Car actions", "Действия с машиной") }
    val filterServices: String get() = run { pick("სერვისის ფილტრი", "Filter by service", "Фильтр по услугам") }
    val rateBranch: String get() = run { pick("შეაფასე სამრეცხაო", "Rate this car wash", "Оценить мойку") }
    val reviewComment: String get() = run { pick("კომენტარი (არასავალდებულო)", "Comment (optional)", "Комментарий (необязательно)") }
    val sendReview: String get() = run { pick("გაგზავნა", "Send", "Отправить") }
    val pickStars: String get() = run { pick("აირჩიე ვარსკვლავები", "Pick the stars", "Выберите звёзды") }
    val reviewThanks: String get() = run { pick("მადლობა შეფასებისთვის!", "Thanks for the review!", "Спасибо за отзыв!") }
    fun starsSpoken(n: Int): String = run {
        pick("${n} ვარსკვლავი", if (n == 1) "1 star" else "${n} stars", "${n} ${ru(n, "звезда", "звезды", "звёзд")}")
    }

    // Manager

    val stats: String get() = run { pick("სტატისტიკა", "Stats", "Статистика") }
    val from: String get() = run { pick("დან", "From", "С") }
    val to: String get() = run { pick("მდე", "To", "По") }
    val allBookings: String get() = run { pick("სულ ჯავშანი", "All bookings", "Всего записей") }
    val bookings: String get() = run { pick("ჯავშნები", "Bookings", "Записи") }
    val qrWashes: String get() = run { pick("QR რეცხვები", "QR washes", "Мойки по QR") }
    val walkIn: String get() = run { pick("ჯავშნის გარეშე", "Walk-in", "Без записи") }
    val booked: String get() = run { pick("ჯავშნით", "Booked", "По записи") }
    val companyCar: String get() = run { pick("კომპანიის", "Company", "Компания") }
    val visitActionsHint: String get() = run { pick("დადასტურება, გადატანა ან გაუქმება", "Confirm, move or cancel", "Подтвердить, перенести или отменить") }
    val confirmVisit: String get() = run { pick("დადასტურება", "Confirm", "Подтвердить") }
    val completeVisit: String get() = run { pick("შესრულებულია", "Mark as done", "Выполнено") }
    val moveVisit: String get() = run { pick("გადატანა", "Move", "Перенести") }
    val cancelVisit: String get() = run { pick("ჯავშნის გაუქმება", "Cancel booking", "Отменить запись") }
    val newTime: String get() = run { pick("ახალი დრო", "New time", "Новое время") }
    val visitClosed: String get() = run { pick("ეს ჯავშანი დასრულებულია, ცვლილება აღარ შეიძლება", "This booking is closed and can't be changed", "Запись закрыта, изменить нельзя") }


    // ---- PassportReviewView.swift

    val checkScan: String get() = run { pick("გადაამოწმე ამოკითხული", "Check what was read", "Проверьте прочитанное") }
    val checkScanHint: String get() = run {
        pick("ჩაწერე ავტომობილის ნომერი. დანარჩენი ტექპასპორტიდან შევავსე, საჭიროებისას გაასწორე. შემდეგ წელს სიიდან აირჩევ.",
             "Type the car's plate. The rest is filled in from the tech passport; fix it if needed. Next you pick the year from the list.",
             "Введите номер машины. Остальное заполнено из техпаспорта, при необходимости исправьте. Затем выберите год из списка.")
    }
    val inCatalog: String get() = run { pick("კატალოგში", "In the catalog", "В каталоге") }
    val notInCatalog: String get() = run { pick("კატალოგში ვერ ვიპოვე, ფორმაში აირჩევ", "Not found in the catalog, pick it in the form", "Не найдено в каталоге, выберите в форме") }
    val vinChecked: String get() = run { pick("VIN შემოწმებულია", "VIN checked", "VIN проверен") }
    val vinCompare: String get() = run { pick("შეადარე ბარათს", "Compare with the card", "Сверьте с карточкой") }
    val vinLength: String get() = run { pick("VIN 17 სიმბოლოა", "A VIN has 17 characters", "VIN — 17 символов") }
    val scanAgain: String get() = run { pick("თავიდან სკანირება", "Scan again", "Сканировать заново") }
    val continueTitle: String get() = run { pick("გაგრძელება", "Continue", "Продолжить") }
    val make: String get() = run { pick("მარკა", "Make", "Марка") }


    // ---- PassportScanView.swift

    val scanPassport: String get() = run { pick("ტექპასპორტის სკანირება", "Scan the tech passport", "Сканировать техпаспорт") }
    val scanPassportHint: String get() = run {
        pick("ორი ნაბიჯი უკანა მხარეზე: QR კოდი, მერე VIN. ფოტო არ იღება და არსად იგზავნება.",
             "Two steps on the back side: the QR code, then the VIN. No photo is taken or sent.",
             "Два шага на оборотной стороне: QR-код, затем VIN. Фото не делается и никуда не отправляется.")
    }
    val recommended: String get() = run { pick("რეკომენდებული", "Recommended", "Рекомендуем") }
    val fillByHand: String get() = run { pick("ხელით შევსება", "Fill in by hand", "Заполнить вручную") }
    val fillByHandHint: String get() = run { pick("აირჩიე მარკა, მოდელი და წელი სიიდან.", "Pick the make, model and year from the list.", "Выберите марку, модель и год из списка.") }
    fun stepOf(step: Int, total: Int): String = run { pick("ნაბიჯი ${step} / ${total}", "Step ${step} of ${total}", "Шаг ${step} из ${total}") }
    val qrTitle: String get() = run { pick("QR კოდი ტექპასპორტის უკანა მხარეზე", "The QR code on the back of the tech passport", "QR-код на обороте техпаспорта") }
    val qrWhy: String get() = run {
        pick("QR კოდი ჩარჩოში მოათავსე. აქედან ვიღებთ მარკას და მოდელს.",
             "Fit the QR code in the frame. It gives the make and model.",
             "Поместите QR-код в рамку. Из него берём марку и модель.")
    }
    val vinTitle: String get() = run { pick("VIN კოდი (ველი E)", "The VIN (field E)", "VIN (поле E)") }
    val vinWhy: String get() = run {
        pick("იმავე მხარეზე 17-სიმბოლოიანი ხაზი მოათავსე ზოლში. მონიშნულ VIN-ს შეეხე ან დააჭირე „გამოყენება“.",
             "On the same side, fit the 17-character line in the strip. Tap the highlighted VIN or press Use.",
             "На той же стороне поместите строку из 17 символов в полосу. Нажмите на выделенный VIN или «Использовать».")
    }
    val lookingForQR: String get() = run { pick("ვეძებ QR კოდს…", "Looking for the QR code…", "Ищу QR-код…") }
    val lookingForVin: String get() = run { pick("ვეძებ VIN-ს…", "Looking for the VIN…", "Ищу VIN…") }
    val notPassportCode: String get() = run {
        pick("ეს QR ტექპასპორტის არ არის. მოათავსე ტექპასპორტის უკანა მხარის QR.",
             "This QR code is not the tech passport's. Use the QR on the back of the tech passport.",
             "Это не QR техпаспорта. Наведите на QR на обороте техпаспорта.")
    }
    val useVin: String get() = run { pick("გამოყენება", "Use", "Использовать") }
    val skipVin: String get() = run { pick("VIN-ის გარეშე", "Without the VIN", "Без VIN") }
    val scanRead: String get() = run { pick("წაკითხულია", "Read", "Прочитано") }
    val scannerUnsupported: String get() = run {
        pick("ამ მოწყობილობაზე სკანერი არ მუშაობს. შეავსე ხელით.", "The scanner doesn't work on this device. Fill it in by hand.",
             "Сканер не работает на этом устройстве. Заполните вручную.")
    }
    val pickBrand: String get() = run { pick("აირჩიე მარკა სიიდან", "Pick the make from the list", "Выбрать марку из списка") }
    val vin: String get() = run { pick("VIN კოდი", "VIN", "VIN") }
    val carColor: String get() = run { pick("ფერი", "Colour", "Цвет") }
    val optional: String get() = run { pick("არასავალდებულო", "Optional", "Необязательно") }
    val passportCheck: String get() = run {
        pick("ტექპასპორტიდან შევავსე. აირჩიე დანარჩენი:", "Filled in from the tech passport. Pick the rest:", "Заполнено из техпаспорта. Выберите остальное:")
    }
    val passportDone: String get() = run {
        pick("ტექპასპორტიდან შევავსე. გადაამოწმე და შეინახე.", "Filled in from the tech passport. Check it and save.", "Заполнено из техпаспорта. Проверьте и сохраните.")
    }

}
