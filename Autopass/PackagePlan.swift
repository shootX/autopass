import Foundation

/// View-only plan shape. `WashPass` has no unlimited or discount fields.
/// TODO: keep `.unlimited` on preview data until the backend names those fields. Do not change the API from the design pass.
enum PlanKind: Equatable {
    case count
    case unlimited(discountPercent: Int)
}

struct WashHistoryItem: Identifiable, Equatable {
    let id: Int
    let title: String
    let date: String
    let paid: Int?
    let saved: Int?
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
    var monthSaved: Int?
    var washesThisMonth: Int?
    var fullPrice: Int?
    var paidPrice: Int?
    var history: [WashHistoryItem]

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
        kind = .count
        left = pass.left
        total = pass.total
        daysLeft = daysUntil(pass.end) ?? 0
        end = pass.end
        renewal = pass.renewal
        plate = pass.plate
        isExpired = Self.ended(pass.end)
        history = []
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
        monthSaved: Int? = nil,
        washesThisMonth: Int? = nil,
        fullPrice: Int? = nil,
        paidPrice: Int? = nil,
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
        let day = String(raw.prefix(10))
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: day) else { return false }
        return date < Calendar.current.startOfDay(for: Date())
    }
}

func spokenDate(_ raw: String, lang: String = "ka") -> String {
    let day = String(raw.prefix(10))
    let parser = DateFormatter()
    parser.calendar = Calendar(identifier: .gregorian)
    parser.locale = Locale(identifier: "en_US_POSIX")
    parser.timeZone = .current
    parser.dateFormat = "yyyy-MM-dd"
    guard let date = parser.date(from: day) else { return dayLabel(raw) }
    let output = DateFormatter()
    output.locale = Locale(identifier: lang == "en" ? "en_GB" : lang == "ru" ? "ru_RU" : "ka_GE")
    output.setLocalizedDateFormatFromTemplate("dMMMM")
    return output.string(from: date)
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
