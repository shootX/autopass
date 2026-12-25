import Foundation

/// The price card for points from `GET points/price`.
struct PointsPrice: Equatable {
    let pointPrice: Double
    let discountPercent: Int
    let finalPrice: Double
    let min: Int
    let max: Int

    init(_ json: JSON?) {
        pointPrice = json?.double("point_price") ?? 1
        discountPercent = json?.int("discount_percent") ?? 0
        finalPrice = json?.double("point_price_final") ?? pointPrice
        min = json?.int("min") ?? 1
        max = json?.int("max") ?? 1000
    }
}

/// What a purchase costs (`POST points/quote`).
struct PointsQuote: Equatable {
    let points: Int
    let subtotal: Double
    let discount: Double
    let promoCode: String?
    let promoPercent: Int
    let promoDiscount: Double
    let total: Double

    init(_ json: JSON?) {
        points = json?.int("points") ?? 0
        subtotal = json?.double("subtotal") ?? 0
        discount = json?.double("discount") ?? 0
        promoCode = json?.string("promo_code")
        promoPercent = json?.int("promo_percent") ?? 0
        promoDiscount = json?.double("promo_discount") ?? 0
        total = json?.double("total") ?? 0
    }
}

struct PromoResult: Equatable {
    let isDiscount: Bool
    let code: String
    let value: Int
    let message: String
}

struct FaqItem: Identifiable, Equatable {
    let id: Int
    let question: String
    let answer: String
}

struct ContactInfo: Equatable {
    let phone: String
    let email: String
    let address: String
    let website: String
    let hours: String
}

struct ManagerReportRow: Identifiable, Equatable {
    let id: Int
    let date: String
    let time: String
    /// pending, confirmed, cancelled, completed, expired, rescheduled
    let status: String
    let client: String
    let plate: String
    let car: String
}

/// A wash approved at this branch by QR (a driver's package or a company car), booked or walk-in.
struct ManagerQrWash: Identifiable, Equatable {
    /// "package-12" or "corporate-3": the two kinds are numbered apart, so the kind is part of the id.
    let id: String
    let date: String
    let time: String
    let corporate: Bool
    let client: String
    let plate: String
    let walkIn: Bool
}

struct ManagerReport: Equatable {
    let branch: String
    let total: Int
    let rows: [ManagerReportRow]
    let qrTotal: Int
    let qrWashes: [ManagerQrWash]
}

extension AppModel {
    // MARK: Points and promo codes

    func loadPointsPrice() async throws -> PointsPrice {
        let json = try await APIClient.shared.send("points/price")
        return PointsPrice(json["price"])
    }

    func quotePoints(_ amount: Int, promo: String) async throws -> PointsQuote {
        var body: [String: Any] = ["amount": amount]
        if !promo.isEmpty { body["promo_code"] = promo }
        let json = try await APIClient.shared.send("points/quote", method: "POST", body: body)
        return PointsQuote(json["quote"])
    }

    func buyPoints(_ amount: Int, promo: String) async throws -> URL {
        var body: [String: Any] = ["amount": amount]
        if !promo.isEmpty { body["promo_code"] = promo }
        let json = try await APIClient.shared.send("points/buy", method: "POST", body: body)
        guard let raw = json.string("url"), let url = URL(string: raw), url.scheme?.lowercased() == "https" else {
            throw APIError.server(text(.errorGeneric))
        }
        return url
    }

    func activatePromo(_ code: String) async throws -> PromoResult {
        let json = try await APIClient.shared.send("promo-codes/activate", method: "POST", body: ["code": code])
        let result = PromoResult(
            isDiscount: json.string("kind") == "discount",
            code: json.string("code") ?? code,
            value: json.int("value") ?? 0,
            message: json.string("message") ?? ""
        )
        if !result.isDiscount { await reloadMe() }
        return result
    }

    // MARK: Account

    func savePushSettings(booking: Bool, renewal: Bool, promo: Bool) async throws {
        _ = try await APIClient.shared.send("push_settings", method: "POST", body: [
            "wash_appointment": booking,
            "renewal_subscription": renewal,
            "special_promotions": promo,
        ])
        await reloadMe()
    }

    /// Sends the SMS for a new phone number; answers the challenge id for the verify step.
    func requestPhoneChange(_ phone: String) async throws -> (tempCode: String, simulated: Bool) {
        let json = try await APIClient.shared.send("change_phone", method: "POST", body: ["phone": phone])
        guard let temp = json.string("temp_code"), !temp.isEmpty else {
            throw APIError.server(json.failureText ?? text(.errorGeneric))
        }
        return (temp, json.string("delivery") == "simulated")
    }

    func confirmPhoneChange(phone: String, tempCode: String, code: String) async throws {
        _ = try await APIClient.shared.send("change_phone/verify", method: "POST", body: ["phone": phone, "temp_code": tempCode, "code": code])
        await reloadMe()
    }

    func requestEmail(_ email: String) async throws {
        _ = try await APIClient.shared.send("email/set", method: "POST", body: ["email": email])
    }

    func confirmEmail(_ code: String) async throws {
        _ = try await APIClient.shared.send("email/verify", method: "POST", body: ["code": code])
        await reloadMe()
    }

    // MARK: Cars, reviews, help

    func editCar(_ id: Int, plate: String, fuel: FuelType?, vin: String, color: String) async throws {
        var body: [String: Any] = ["plate": plate]
        body["fuel_type"] = fuel?.rawValue ?? ""
        // Empty clears them on the server.
        body["vin"] = vin.trimmingCharacters(in: .whitespaces)
        body["color"] = color.trimmingCharacters(in: .whitespaces)
        _ = try await APIClient.shared.send("mycars/\(id)/edit", method: "POST", body: body)
        _ = await loadCars()
    }

    func addReview(branchID: Int, stars: Int, text: String) async throws {
        _ = try await APIClient.shared.send("myreviews/add", method: "POST", body: ["car_wash_id": branchID, "stars": stars, "text": text])
    }

    /// Branch ids the driver already reviewed, so the branch card offers the form once.
    func reviewedBranches() async -> Set<Int> {
        guard let json = try? await APIClient.shared.send("myreviews") else { return [] }
        return Set(json["reviews"]?.array.compactMap { $0.int("car_wash_id") } ?? [])
    }

    func loadFaq() async throws -> [FaqItem] {
        let json = try await APIClient.shared.send("faq")
        return json["faq"]?.array.compactMap { item -> FaqItem? in
            guard let id = item.int("id") else { return nil }
            return FaqItem(id: id, question: item.string("question") ?? "", answer: item.string("answer") ?? "")
        } ?? []
    }

    func loadContacts() async throws -> ContactInfo? {
        let json = try await APIClient.shared.send("contacts")
        guard let row = json["contacts"] else { return nil }
        return ContactInfo(
            phone: row.string("phone") ?? "",
            email: row.string("email") ?? "",
            address: row.string("address") ?? "",
            website: row.string("website") ?? "",
            hours: row.string("working_hours") ?? ""
        )
    }

    // MARK: Manager

    /// Confirm, cancel, finish (status) or move (date + time) a booking at the manager's branch.
    func updateVisit(_ id: Int, status: Int? = nil, date: String? = nil, time: String? = nil) async throws {
        var body: [String: Any] = [:]
        if let status { body["status"] = status }
        if let date { body["date"] = date }
        if let time { body["time"] = time }
        _ = try await APIClient.shared.send("appointments/\(id)/edit", method: "POST", body: body)
        _ = await loadAgenda()
    }

    func loadManagerReport(from: String, to: String) async throws -> ManagerReport {
        let json = try await APIClient.shared.send("manager/report?date_from=\(from)&date_to=\(to)")
        let rows = json["rows"]?.array.compactMap { item -> ManagerReportRow? in
            guard let id = item.int("id") else { return nil }
            return ManagerReportRow(
                id: id,
                date: item.string("date") ?? "",
                time: item.string("time") ?? "",
                status: item.string("status") ?? "",
                client: item.string("client") ?? "",
                plate: item.string("plate") ?? "",
                car: item.string("car") ?? ""
            )
        } ?? []
        let qrWashes = json["qr_washes"]?.array.compactMap { item -> ManagerQrWash? in
            guard let id = item.string("id") else { return nil }
            return ManagerQrWash(
                id: id,
                date: item.string("date") ?? "",
                time: item.string("time") ?? "",
                corporate: item.string("kind") == "corporate",
                client: item.string("client") ?? "",
                plate: item.string("plate") ?? "",
                walkIn: item.bool("walk_in") ?? false
            )
        } ?? []
        return ManagerReport(
            branch: json["wash"]?.string("name") ?? "",
            total: json.int("total") ?? rows.count,
            rows: rows,
            qrTotal: json.int("qr_total") ?? qrWashes.count,
            qrWashes: qrWashes
        )
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
