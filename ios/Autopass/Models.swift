import CoreLocation
import Foundation

enum PhoneInput {
    static func api(_ raw: String) -> String? {
        var digits = raw.filter(\.isNumber)
        if digits.hasPrefix("995"), digits.count > 9 { digits.removeFirst(3) }
        guard digits.count == 9, digits.first == "5" else { return nil }
        return "995" + digits
    }
}

enum PlateInput {
    /// Georgian plate AA000AA: letters in slots 0–1 and 5–6, digits in 2–4. A character that does not fit
    /// the next slot is dropped, so the field can only ever hold a valid prefix.
    static func normalize(_ raw: String) -> String {
        var plate = ""
        for char in raw.uppercased() where plate.count < 7 {
            let digitSlot = (2...4).contains(plate.count)
            if digitSlot ? ("0"..."9").contains(char) : ("A"..."Z").contains(char) {
                plate.append(char)
            }
        }
        return plate
    }

    /// "AB123CD" → "AB-123-CD", also for a partly typed plate ("AB1" → "AB-1").
    static func formatted(_ plate: String) -> String {
        var out = ""
        for (index, char) in plate.enumerated() {
            if index == 2 || index == 5 { out.append("-") }
            out.append(char)
        }
        return out
    }

    /// The backend (`CarsController::addMyCar`) accepts only AA000AA.
    static func valid(_ raw: String) -> Bool {
        raw.range(of: "^[A-Z]{2}[0-9]{3}[A-Z]{2}$", options: .regularExpression) != nil
    }
}

func dayLabel(_ raw: String) -> String {
    let day = String(raw.prefix(10))
    let parts = day.split(separator: "-")
    guard parts.count == 3 else { return day }
    return "\(parts[2]).\(parts[1]).\(parts[0])"
}

func clockLabel(_ raw: String) -> String {
    let parts = raw.split(separator: ":")
    guard parts.count >= 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return "" }
    return String(format: "%02d:%02d", hour, minute)
}

struct Account: Equatable {
    let id: Int
    var name: String
    var surname: String
    var phone: String
    var email: String
    var sex: String
    var role: Int
    var points: Int
    var testPoints: Int
    var hasTestPoints: Bool
    var referralsCount: Int
    var emailVerified: Bool
    /// The three push switches the server keeps (`enable_push_*`); a missing field reads as on.
    var pushBooking: Bool
    var pushRenewal: Bool
    var pushPromo: Bool
    /// The account has a password of its own (2026-12-26); drivers who only used the SMS code have none yet.
    var hasPassword: Bool

    var isManager: Bool { role == 1 }
    var spendable: Int { hasTestPoints ? max(0, points - testPoints) : points }
    var displayName: String {
        let full = [name, surname].filter { !$0.isEmpty }.joined(separator: " ")
        return full.isEmpty ? phone : full
    }

    init?(_ json: JSON?) {
        guard let json, let id = json.int("id") else { return nil }
        self.id = id
        name = json.string("name") ?? ""
        surname = json.string("surname") ?? ""
        phone = json.string("phone") ?? ""
        email = json.string("email") ?? ""
        sex = json.string("sex") ?? ""
        role = json.int("role") ?? 0
        points = json.int("points") ?? 0
        hasTestPoints = json["test_points"] != nil
        testPoints = json.int("test_points") ?? 0
        referralsCount = json.int("referrals_count") ?? 0
        emailVerified = json["email_verified_at"] != nil
        pushBooking = Self.flag(json["enable_push_wash_appointment"])
        pushRenewal = Self.flag(json["enable_push_renewal_subscription"])
        pushPromo = Self.flag(json["enable_push_special_promotions"])
        hasPassword = json.bool("has_password") ?? false
    }

    /// The server sends these as booleans or as 0/1.
    private static func flag(_ value: JSON?) -> Bool {
        guard let value else { return true }
        if let bool = value.bool { return bool }
        return (value.int ?? 1) != 0
    }
}

struct PointTx: Identifiable, Equatable {
    let id: Int
    let points: Int
    let comment: String
    let created: String

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        let amount = Int((json.double("amount") ?? Double(json.int("amount") ?? 0)).rounded())
        let type = (json.string("type") ?? "income").lowercased()
        let spent = type == "outcome" || type == "expense" || type == "debit"
        points = spent ? -abs(amount) : abs(amount)
        comment = json.string("comment") ?? ""
        created = json.string("created_at") ?? ""
    }
}

struct ReferralPerson: Identifiable, Equatable {
    let id: Int
    let name: String

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        let name = json.string("name") ?? ""
        self.name = name.isEmpty ? "—" : name
    }
}

struct BranchService: Identifiable, Equatable {
    let id: Int
    let name: String
}

struct Branch: Identifiable, Equatable {
    let id: Int
    let name: String
    let address: String
    let phone: String
    let workStart: String
    let workEnd: String
    let location: String
    let services: [BranchService]

    var hours: String {
        let start = clockLabel(workStart)
        let end = clockLabel(workEnd)
        if start == "00:00", end == "00:00" { return "24/7" }
        if start.isEmpty || end.isEmpty { return "" }
        return "\(start)–\(end)"
    }

    var coordinate: CLLocationCoordinate2D {
        let parts = location.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let lat = parts.count > 0 ? Double(parts[0]) ?? 0 : 0
        let lng = parts.count > 1 ? Double(parts[1]) ?? 0 : 0
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    var hasPoint: Bool {
        abs(coordinate.latitude) > 0.01 || abs(coordinate.longitude) > 0.01
    }

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        name = json.string("name") ?? ""
        address = json.string("address") ?? ""
        phone = json.string("phone") ?? ""
        workStart = json.string("work_start") ?? ""
        workEnd = json.string("work_end") ?? ""
        location = json.string("location") ?? ""
        services = json["services"]?.array.compactMap { item -> BranchService? in
            guard let id = item.int("id") else { return nil }
            return BranchService(id: id, name: item.string("name") ?? "")
        } ?? []
    }
}

/// Fuel the owner picked; raw values match `UserCar::FUEL_TYPES` on the backend.
enum FuelType: String, CaseIterable, Identifiable {
    case regular, premium, superFuel = "super", diesel, electric, gasPetrol = "gas_petrol", cng, lpg, hydrogen

    var id: String { rawValue }

    var isPetrol: Bool { self == .regular || self == .premium || self == .superFuel }

    func title(_ w: Words) -> String {
        switch self {
        case .regular: return w.pick("რეგულარი (RON 91 / 92)", "Regular (RON 92–95)", "Регуляр (RON 92–95)")
        case .premium: return w.pick("პრემიუმი (RON 95)", "Premium (RON 95)", "Премиум (RON 95)")
        case .superFuel: return w.pick("სუპერი (RON 98)", "Super (Premium RON 98)", "Супер (RON 98)")
        case .diesel: return w.pick("დიზელი", "Diesel", "Дизель")
        case .electric: return w.pick("ელექტრო", "Electricity", "Электричество")
        case .gasPetrol: return w.pick("გაზი / ბენზინი", "Gas/petrol", "Газ / бензин")
        case .cng: return w.pick("ბუნებრივი გაზი CNG", "Natural gas CNG", "Природный газ CNG")
        case .lpg: return w.pick("თხევადი გაზი LPG", "Liquefied gas LPG", "Сжиженный газ LPG")
        case .hydrogen: return w.pick("წყალბადი", "Hydrogen", "Водород")
        }
    }
}

struct Car: Identifiable, Equatable {
    let id: Int
    let plate: String
    let year: Int?
    let brand: String
    let model: String
    /// The car's photo from the backend (`mycars` → `image`): catalog photo, else model or body-type picture.
    let image: URL?
    /// Generation picked from the catalog, e.g. "XV70 (2017–2024)".
    let generation: String
    /// Body type key prices go by (`mycars` → `car_type`); empty until the type is confirmed, never the model's guess.
    let carType: String
    /// `body_status`: confirmed, or waiting for the driver's pick (choose) or a new geoapi.ge check (unknown).
    /// No package and no QR for the car until it is confirmed; a server without the field blocks nothing.
    let bodyStatus: BodyStatus
    /// The types geoapi.ge named for the car, to pick from while `bodyStatus` is `.choose`.
    let bodyTypes: [String]
    /// geoapi.ge left some variants of the year unnamed, so the list may miss the car's type.
    let bodyIncomplete: Bool
    let fuel: FuelType?
    /// From the tech passport (E, R); empty when not given.
    let vin: String
    let color: String
    /// Set while the car belongs to a company fleet (`mycars` → `company`, `company_car`).
    let companyCar: CompanyCar?

    var title: String {
        let name = [brand, model].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? plate : "\(plate) · \(name)"
    }

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        plate = json.string("plate") ?? ""
        year = json.int("year")
        brand = json["brand"]?.string("name") ?? json["model"]?["brand"]?.string("name") ?? ""
        model = json["model"]?.string("name") ?? ""
        image = shopPhoto(json.string("image"))
        generation = json["generation"]?.string("name") ?? ""
        bodyStatus = json.string("body_status").flatMap(BodyStatus.init) ?? .confirmed
        bodyTypes = json["body_types"]?.array.compactMap { $0.string("key") } ?? []
        bodyIncomplete = json.bool("body_incomplete") ?? false
        // An older server has no body status: there the model's type is still the fallback.
        carType = json.string("car_type") ?? (json["body_status"] == nil ? json["model"]?.string("type") : nil) ?? ""
        fuel = json.string("fuel_type").flatMap(FuelType.init)
        vin = json.string("vin") ?? ""
        color = json.string("color") ?? ""
        companyCar = CompanyCar(json["company_car"], company: json.string("company"))
    }
}

enum BodyStatus: String {
    case confirmed, choose, unknown
}

/// A car of a company fleet. It washes from the washes the company gave it, or at the company discount.
/// Its QR comes from `mycars/{id}/company-qr`, not from a package.
struct CompanyCar: Equatable {
    let company: String
    let discount: Bool
    let washesLeft: Int
    let blocked: Bool
    /// A discount car's price for its body type; nil when the company's discount package has none.
    let price: CompanyPrice?
    /// false: the car's body type waits for the driver's pick, and the company car gets no code until then.
    let bodyConfirmed: Bool

    /// No code while the company is blocked, the body type is not confirmed, a wash-package car has nothing left
    /// or a discount car has no price for its body type.
    var blocksQR: Bool { blocked || !bodyConfirmed || (discount ? price == nil : washesLeft <= 0) }

    init?(_ json: JSON?, company: String?) {
        guard let json else { return nil }
        self.company = company ?? ""
        discount = json.string("mode") == "discount"
        washesLeft = json.int("washes_left") ?? 0
        blocked = json.bool("blocked") ?? false
        price = CompanyPrice(json["discount"])
        bodyConfirmed = json.bool("body_confirmed") ?? true
    }
}

/// The company discount for one body type: the full price, the percent off and what the driver pays on site.
struct CompanyPrice: Equatable {
    let carType: String
    let fullPrice: Double
    let percent: Int
    let toPay: Double

    init?(_ json: JSON?) {
        guard let json, let full = json.double("full_price"), let pay = json.double("to_pay") else { return nil }
        carType = json.string("car_type") ?? ""
        fullPrice = full
        percent = json.int("percent") ?? 0
        toPay = pay
    }
}

/// A company named a car the driver already has in the app (`fleet_invites` in `me`, `GET fleet-invites`).
/// The car and the packages on it join the company only after the driver's yes.
struct FleetInvite: Identifiable, Equatable {
    let id: Int
    let company: String
    let plate: String
    /// Brand, model and year, as the company typed them.
    let car: String

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        company = json.string("company") ?? ""
        plate = json.string("plate") ?? ""
        car = [json.string("brand"), json.string("model"), json.int("year").map { String($0) }]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

struct Visit: Identifiable, Equatable {
    let id: Int
    let branchID: Int
    let date: String
    let time: String
    let status: Int
    let plate: String
    let service: String
    let person: String

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        branchID = json.int("car_wash_id") ?? 0
        date = String((json.string("date") ?? "").prefix(10))
        time = clockLabel(json.string("time") ?? "")
        status = json.int("approved") ?? 0
        plate = json["car"]?.string("plate") ?? ""
        service = json["services"]?.array.compactMap { $0.string("name") }.joined(separator: ", ") ?? ""
        let first = json["user"]?.string("name") ?? ""
        let last = json["user"]?.string("surname") ?? ""
        person = [first, last].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

struct WashPass: Identifiable, Equatable {
    let id: Int
    let plate: String
    let total: Int
    let used: Int
    let start: String
    let end: String
    /// The exact moment the package stops working (`ends_at`); the server refuses a wash after it, even on that day.
    let endsAt: Date?
    let renewal: Bool
    /// A card is kept for this package, so the driver may switch renewal on or off.
    let renewalAvailable: Bool
    /// A discount package: the driver pays `discount.toPay` on site at every wash.
    let discount: PackageDiscount?
    /// An unlimited discount package runs out of days only; `left` means nothing for it.
    let unlimited: Bool
    /// The latest washes with this package (server's `history`, newest first).
    var history: [WashHistoryItem] = []
    var left: Int { max(0, total - used) }
    var hasWashes: Bool { unlimited || left > 0 }
    /// Past its end: the exact time when the server sent it, else the whole end day (an older server).
    var isOver: Bool { endsAt.map { $0 <= Date() } ?? PackagePlan.ended(end) }

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        plate = json["car"]?.string("plate") ?? ""
        total = json.int("number_of_washes") ?? 0
        used = json.int("used_washes") ?? 0
        start = String((json.string("start_date") ?? "").prefix(10))
        end = String((json.string("end_date") ?? "").prefix(10))
        endsAt = json.string("ends_at").flatMap(ServiceDay.moment)
        renewal = json.bool("renewal") ?? false
        renewalAvailable = json.bool("renewal_available") ?? false
        discount = PackageDiscount(json["discount"])
        unlimited = json.bool("unlimited") ?? false
        history = json["history"]?.array.compactMap(WashHistoryItem.init) ?? []
    }
}

struct PriceOption: Identifiable, Equatable {
    let id: Int
    let month: Int
    let price: Double
}

struct CatalogOffer: Identifiable, Equatable {
    let id: Int
    let washes: Int
    let carType: String
    let prices: [PriceOption]
    /// A discount package: 30 days at a percent off, with one price; `washes` is its limit (0 when unlimited).
    let discount: PackageDiscount?

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        washes = json.int("washes") ?? 0
        carType = json.string("car_type") ?? ""
        discount = json.string("type") == "discount" ? PackageDiscount(json["discount"]) : nil
        prices = json["prices"]?.array.compactMap { item -> PriceOption? in
            guard let id = item.int("id"), let month = item.int("month") else { return nil }
            return PriceOption(id: id, month: month, price: item.double("price") ?? 0)
        } ?? []
    }
}

struct ShopProduct: Identifiable, Equatable {
    let id: Int
    let name: String
    let price: Int
    let limit: Int
    let owned: Int
    let detail: String
    let category: String
    let badge: String
    let photo: URL?
    let ends: String
    let terms: String
    let footer: String
    let map: String
    /// How many more this user may buy, as the server counts it (their limit and the stock); nil when it sends none.
    var available: Int? = nil

    var left: Int {
        if let available { return max(0, available) }
        return limit > 0 ? max(0, limit - owned) : 99
    }

    /// Past its last day. The server stops listing it that day; this also drops it from a list loaded before.
    var isOver: Bool {
        guard let end = ServiceDay.date(ends) else { return false }
        return end < ServiceDay.today
    }
}

struct OwnedVoucher: Identifiable, Equatable {
    let id: Int
    let voucherID: Int
    let name: String
    let code: String
    let photo: URL?
}

/// One voucher the user bought, from `vouchers/history`.
struct VoucherRecord: Identifiable, Equatable {
    enum Status: String { case active, used, expired, unavailable }

    let id: Int
    let voucherID: Int
    let name: String
    let photo: URL?
    let percent: Int
    let category: String
    let partner: String
    let code: String
    let status: Status
    let bought: String
    let used: String

    init?(_ json: JSON) {
        guard let id = json.int("id") else { return nil }
        self.id = id
        voucherID = json.int("voucher_id") ?? 0
        name = json.string("name") ?? ""
        photo = shopPhoto(json.string("photo"))
        percent = json.int("percent") ?? 0
        category = json.string("category") ?? ""
        partner = json.string("partner") ?? ""
        code = json.string("code") ?? ""
        status = Status(rawValue: json.string("status") ?? "") ?? .unavailable
        bought = json.string("purchased_at") ?? ""
        used = json.string("used_at") ?? ""
    }
}

func shopPhoto(_ raw: String?) -> URL? {
    guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
          !text.isEmpty,
          text.lowercased() != "null" else { return nil }
    if text.hasPrefix("//") { text = "https:" + text }
    if text.hasPrefix("/") { text = Server.origin + text }
    if !text.lowercased().hasPrefix("http") { text = Server.origin + "/" + text }
    return URL(string: text)
}

struct ScanHit: Equatable {
    let packageID: Int
    let token: String
    let plate: String
    let person: String
    let used: Int
    let total: Int
    /// A discount package: what the driver pays on site, the only price the manager sees.
    var toPay: Double? = nil
    var unlimited = false
    /// Set for a company car. `packageID` is then the fleet car id, approval goes to `corporate-wash/{id}/approve`,
    /// and `token` is empty when the server says the car can't wash.
    var company: CompanyScan? = nil

    init?(_ json: JSON) {
        if json.string("kind") == "corporate" {
            guard let car = json["corporate"], let id = car.int("id") else { return nil }
            packageID = id
            token = json.string("approve_token") ?? ""
            plate = car.string("plate") ?? ""
            let first = car["user"]?.string("name") ?? ""
            let last = car["user"]?.string("surname") ?? ""
            person = [first, last].filter { !$0.isEmpty }.joined(separator: " ")
            used = 0
            total = car.int("washes_left") ?? 0
            company = CompanyScan(
                name: car.string("company") ?? "",
                discount: car.string("mode") == "discount",
                companyLeft: car.int("company_washes") ?? 0,
                canApprove: car.bool("can_approve") == true && !token.isEmpty,
                reason: car.string("reason") ?? "",
                reasonText: car.string("reason_text") ?? "",
                price: CompanyPrice(car["discount"])
            )
            return
        }
        guard let token = json.string("approve_token"),
              let package = json["package"],
              let id = package.int("id") else { return nil }
        packageID = id
        self.token = token
        plate = package["car"]?.string("plate") ?? ""
        let first = package["user"]?.string("name") ?? ""
        let last = package["user"]?.string("surname") ?? ""
        person = [first, last].filter { !$0.isEmpty }.joined(separator: " ")
        used = package.int("used_washes") ?? 0
        total = package.int("number_of_washes") ?? 0
        if package.string("kind") == "discount" {
            toPay = package.double("to_pay")
            unlimited = package.bool("unlimited") ?? false
        }
    }
}

struct CompanyScan: Equatable {
    let name: String
    let discount: Bool
    let companyLeft: Int
    let canApprove: Bool
    /// Why the wash can't be approved: no_washes, car_blocked, company_blocked or discount_not_ready.
    let reason: String
    /// The server's own wording, for a reason this app doesn't know yet.
    let reasonText: String
    /// Discount mode: what the driver pays on site for this body type.
    let price: CompanyPrice?
}
