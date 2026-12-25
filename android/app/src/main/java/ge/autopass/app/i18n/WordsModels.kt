package ge.autopass.app.i18n

import ge.autopass.app.data.CompanyCar
import ge.autopass.app.data.CompanyPrice
import ge.autopass.app.data.PackageDiscount
import ge.autopass.app.data.lariLabel

// Words that read app models (from CompanyViews.swift and DiscountPackage.swift).

/** "Full price 30 ₾ · discount 50%" */
fun Words.companyFullPrice(price: CompanyPrice): String {
    val full = lariLabel(price.fullPrice)
    return pick("სრული ფასი $full · ფასდაკლება ${price.percent}%", "Full price $full · ${price.percent}% off", "Полная цена $full · скидка ${price.percent}%")
}

/** What the driver of a discount car pays at the wash. */
fun Words.companyDriverPrice(price: CompanyPrice): String {
    val pay = lariLabel(price.toPay)
    val full = lariLabel(price.fullPrice)
    return pick("ადგილზე იხდი $pay ($full, −${price.percent}%)", "You pay $pay on site ($full, −${price.percent}%)", "На месте платите $pay ($full, −${price.percent}%)")
}

/** Why the driver gets no code, or null when the code works. */
fun Words.companyNote(company: CompanyCar): String? {
    if (company.blocked) {
        return pick("კომპანიის ანგარიში დაბლოკილია. QR კოდი არ მუშაობს.", "The company account is blocked. The QR code doesn't work.", "Аккаунт компании заблокирован. QR-код не работает.")
    }
    if (!company.bodyConfirmed) return bodyCompanyNote
    if (!company.discount && company.washesLeft <= 0) {
        return pick("კომპანიას ამ მანქანისთვის რეცხვა არ დაუტოვებია.", "The company has no washes left for this car.", "Компания не оставила этой машине моек.")
    }
    if (company.discount && company.price == null) {
        return pick("კომპანიას ამ ძარის ტიპზე ფასდაკლება არ აქვს. QR კოდი არ მუშაობს.", "The company has no discount for this body type. The QR code doesn't work.", "У компании нет скидки для этого типа кузова. QR-код не работает.")
    }
    return null
}

/** "Full 30 ₾ → 24 ₾ on site" */
fun Words.discountPrice(discount: PackageDiscount): String = pick(
    "სრული ${lariLabel(discount.fullPrice)} → ადგილზე ${lariLabel(discount.toPay)}",
    "Full ${lariLabel(discount.fullPrice)} → ${lariLabel(discount.toPay)} on site",
    "Полная ${lariLabel(discount.fullPrice)} → ${lariLabel(discount.toPay)} на месте",
)

fun Words.driverPays(amount: Double): String =
    pick("გადასახდელია ${lariLabel(amount)}", "To pay: ${lariLabel(amount)}", "К оплате: ${lariLabel(amount)}")

fun Words.discountTag(discount: PackageDiscount): String = pick(
    "−${discount.percent}% · ადგილზე ${lariLabel(discount.toPay)}",
    "−${discount.percent}% · ${lariLabel(discount.toPay)} on site",
    "−${discount.percent}% · ${lariLabel(discount.toPay)} на месте",
)
