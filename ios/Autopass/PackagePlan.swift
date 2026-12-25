import Foundation

/// View-only plan shape. An unlimited discount pass is `.unlimited`; a limited one counts washes and carries `discount`.
enum PlanKind: Equatable {
    case count
    case unlimited(discountPercent: Int)
}

/// One wash of a package, from `history` in `packages/my` (newest first).
struct WashHistoryItem: Identifiable, Equatable {
    let id: Int
    let title: String
    let date: String
    /// The moment of the wash; previews have only `date`.
    var at: Date? = nil
    /// Discount packages: paid on site and saved by the discount.
    let paid: Double?
    let saved: Double?

    init(id: Int, title: String, date: String, at: Date? = nil, paid: Double?, saved: Double?) {
        self.id = id
        self.title = title
        self.date = date
        self.at = at
        self.paid = paid
        self.saved = saved
    }

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        title = json.string("branch") ?? ""
        let raw = json.string("at") ?? ""
        at = ServiceDay.moment(raw)
        date = String(raw.prefix(10))
        paid = json.double("paid")
        saved = json.double("saved")
    }
}

struct PackagePlan: Equatable {
    var kind: PlanKind
    var left: Int
    var total: Int
    var daysLeft: Int
    var end: String
    var renewal: Bool
    var plate: String
    var isExpired: Bool
    var monthSaved: Double?
    var washesThisMonth: Int?
    var fullPrice: Double?
    var paidPrice: Double?
    var history: [WashHistoryItem]
    /// A discount pass's terms; nil for a washes package.
    var discount: PackageDiscount?
    /// The bought package behind the plan (nil in previews), and whether its renewal can be switched.
    var passID: Int? = nil
    var renewalAvailable = false

    var usedUp: Bool {
        if case .count = kind { return !isExpired && left <= 0 }
        return false
    }

    var discountPercent: Int? {
        if case .unlimited(let percent) = kind { return percent }
        return nil
    }

    var blocksQR: Bool { isExpired || usedUp }

    init(pass: WashPass) {
        kind = pass.unlimited ? .unlimited(discountPercent: pass.discount?.percent ?? 0) : .count
        discount = pass.discount
        if let discount = pass.discount {
            // Saved, washes and prices over the pass's 30 days.
            monthSaved = discount.saved
            washesThisMonth = pass.used
            fullPrice = discount.fullPrice
            paidPrice = discount.toPay
        }
        left = pass.left
        total = pass.total
        daysLeft = daysUntil(pass.end) ?? 0
        end = pass.end
        renewal = pass.renewal
        passID = pass.id
        renewalAvailable = pass.renewalAvailable
        plate = pass.plate
        isExpired = pass.isOver
        history = pass.history
    }

    static func previewCount() -> PackagePlan {
        PackagePlan(
            kind: .count,
            left: 6,
            total: 8,
            daysLeft: 18,
            end: "2026-11-08",
            renewal: true,
            plate: "TB458AA",
            isExpired: false,
            history: [
                WashHistoryItem(id: 1, title: "ვაკე · სრული რეცხვა", date: "14 ოქტ", paid: nil, saved: nil),
                WashHistoryItem(id: 2, title: "საბურთალო · სრული რეცხვა", date: "2 ოქტ", paid: nil, saved: nil),
            ]
        )
    }

    static func previewUnlimited() -> PackagePlan {
        PackagePlan(
            kind: .unlimited(discountPercent: 20),
            left: 0,
            total: 0,
            daysLeft: 18,
            end: "2026-11-08",
            renewal: true,
            plate: "TB458AA",
            isExpired: false,
            monthSaved: 48,
            washesThisMonth: 4,
            fullPrice: 60,
            paidPrice: 48,
            history: [
                WashHistoryItem(id: 1, title: "ვაკე · სრული რეცხვა", date: "14 ოქტ", paid: 48, saved: 8),
                WashHistoryItem(id: 2, title: "საბურთალო · სრული რეცხვა", date: "9 ოქტ", paid: 48, saved: 12),
            ]
        )
    }

    static func previewExpiredCount() -> PackagePlan {
        var plan = previewCount()
        plan.left = 0
        plan.daysLeft = 0
        plan.end = "2026-10-20"
        plan.isExpired = true
        plan.renewal = false
        return plan
    }

    static func previewUsed() -> PackagePlan {
        var plan = previewCount()
        plan.left = 0
        plan.renewal = false
        return plan
    }

    static func previewExpiredUnlimited() -> PackagePlan {
        var plan = previewUnlimited()
        plan.daysLeft = 0
        plan.end = "2026-10-20"
        plan.isExpired = true
        return plan
    }

    private init(
        kind: PlanKind,
        left: Int,
        total: Int,
        daysLeft: Int,
        end: String,
        renewal: Bool,
        plate: String,
        isExpired: Bool,
        monthSaved: Double? = nil,
        washesThisMonth: Int? = nil,
        fullPrice: Double? = nil,
        paidPrice: Double? = nil,
        history: [WashHistoryItem] = []
    ) {
        self.kind = kind
        self.left = left
        self.total = total
        self.daysLeft = daysLeft
        self.end = end
        self.renewal = renewal
        self.plate = plate
        self.isExpired = isExpired
        self.monthSaved = monthSaved
        self.washesThisMonth = washesThisMonth
        self.fullPrice = fullPrice
        self.paidPrice = paidPrice
        self.history = history
    }

    static func ended(_ raw: String) -> Bool {
        guard let date = ServiceDay.date(raw) else { return false }
        return date < ServiceDay.today
    }
}

/// Package and booking dates are calendar days in Georgia ("2026-10-30"). They are read, compared and
/// printed in Tbilisi time, so a phone set to another time zone shows the same day as the branch.
enum ServiceDay {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tbilisi") ?? .current
        return calendar
    }()

    private static let iso: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let spokenFormats: [String: DateFormatter] = Dictionary(uniqueKeysWithValues: [
        ("ka", "ka_GE"), ("en", "en_GB"), ("ru", "ru_RU"),
    ].map { lang, locale in
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: locale)
        formatter.setLocalizedDateFormatFromTemplate("dMMMM")
        return (lang, formatter)
    })

    static var today: Date { calendar.startOfDay(for: Date()) }

    static func date(_ raw: String) -> Date? { iso.date(from: String(raw.prefix(10))) }
    static func string(_ date: Date) -> String { iso.string(from: date) }

    private static let momentFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let momentPlain = ISO8601DateFormatter()

    /// An exact server time: "2026-11-06T21:30:00.000000Z" (Laravel's default, in UTC) or without the fraction.
    static func moment(_ raw: String) -> Date? {
        momentFractional.date(from: raw) ?? momentPlain.date(from: raw)
    }

    /// "21:30" in Tbilisi time.
    static func clock(_ date: Date) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    static func spoken(_ date: Date, lang: String) -> String {
        (spokenFormats[lang] ?? spokenFormats["ka"]!).string(from: date)
    }
}

func spokenDate(_ raw: String, lang: String = "ka") -> String {
    guard let date = ServiceDay.date(raw) else { return dayLabel(raw) }
    return ServiceDay.spoken(date, lang: lang)
}

func displayPlate(_ raw: String) -> String {
    let plate = PlateInput.normalize(raw)
    guard plate.count == 7 else { return raw.isEmpty ? "" : raw }
    let head = plate.prefix(2)
    let mid = plate.dropFirst(2).prefix(3)
    let tail = plate.suffix(2)
    return "\(head)-\(mid)-\(tail)"
}

/// "49 ₾" for whole amounts, "49.90 ₾" otherwise. Never truncates tetri.
func lariLabel(_ amount: Double) -> String {
    let rounded = (amount * 100).rounded() / 100
    if rounded == rounded.rounded() { return "\(Int(rounded)) ₾" }
    return String(format: "%.2f ₾", rounded)
}
