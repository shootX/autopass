import SwiftUI

/// An app discount package's terms: the full wash price, the percent off and what the driver pays on site.
/// The bought package keeps the terms it was bought with; `saved` is what its washes saved so far.
struct PackageDiscount: Equatable {
    let fullPrice: Double
    let percent: Int
    let toPay: Double
    let unlimited: Bool
    let days: Int
    let saved: Double

    init?(_ json: JSON?) {
        guard let json, let full = json.double("full_price"), let pay = json.double("to_pay") else { return nil }
        fullPrice = full
        percent = json.int("percent") ?? 0
        toPay = pay
        unlimited = json.bool("unlimited") ?? false
        days = json.int("days") ?? 30
        saved = json.double("saved") ?? 0
    }
}

extension Words {
    var discountPackages: String { pick("ფასდაკლების პაკეტები", "Discount packages", "Пакеты со скидкой") }
    func discountTitle(_ percent: Int) -> String { pick("−\(percent)% ყველა რეცხვაზე", "−\(percent)% on every wash", "−\(percent)% на каждую мойку") }
    func discountDays(_ days: Int) -> String { pick("\(days) დღე", "\(days) days", "\(days) дней") }
    /// "Full 30 ₾ → 24 ₾ on site"
    func discountPrice(_ discount: PackageDiscount) -> String {
        pick("სრული \(lariLabel(discount.fullPrice)) → ადგილზე \(lariLabel(discount.toPay))",
             "Full \(lariLabel(discount.fullPrice)) → \(lariLabel(discount.toPay)) on site",
             "Полная \(lariLabel(discount.fullPrice)) → \(lariLabel(discount.toPay)) на месте")
    }
    func discountLimit(_ washes: Int, _ days: Int) -> String {
        pick("\(washes) რეცხვა \(days) დღეში", "\(self.washes(washes)) in \(days) days", "\(self.washes(washes)) за \(days) дней")
    }
    func driverPays(_ amount: Double) -> String {
        pick("გადასახდელია \(lariLabel(amount))", "To pay: \(lariLabel(amount))", "К оплате: \(lariLabel(amount))")
    }
    func discountTag(_ discount: PackageDiscount) -> String {
        pick("−\(discount.percent)% · ადგილზე \(lariLabel(discount.toPay))", "−\(discount.percent)% · \(lariLabel(discount.toPay)) on site",
             "−\(discount.percent)% · \(lariLabel(discount.toPay)) на месте")
    }
}

/// A discount package on the Packages screen: percent, limit, days and its one price.
struct DiscountOfferCard: View {
    let offer: CatalogOffer
    let discount: PackageDiscount
    let selected: Bool
    let lang: String
    let onTap: () -> Void

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Theme.Space.s14) {
                Text("−\(discount.percent)%")
                    .textBodyStrong()
                    .foregroundStyle(Theme.surface)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.navy))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(w.discountTitle(discount.percent))
                        .textBodyStrong()
                        .foregroundStyle(Theme.ink)
                    Text(discount.unlimited ? "\(w.unlimited) · \(w.discountDays(discount.days))" : w.discountLimit(offer.washes, discount.days))
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                    Text(w.discountPrice(discount))
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: Theme.Space.s8)
                if let price = offer.prices.first?.price {
                    Text(lariLabel(price))
                        .textHero()
                        .foregroundStyle(Theme.ink)
                }
            }
            .padding(Theme.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(Theme.Radius.option)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: Theme.Radius.option)
                        .strokeBorder(Theme.navy, lineWidth: 2)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.option))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
