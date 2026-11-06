import Foundation

extension AppModel {
    func loadBranches() async -> String? {
        await load(into: \.branches, path: "branches", key: "branches", make: Branch.init)
    }

    func loadCars() async -> String? {
        await load(into: \.cars, path: "mycars", key: "cars", make: Car.init)
    }

    func loadVisits() async -> String? {
        await load(into: \.visits, path: "myappointments", key: "appointments", make: Visit.init)
    }

    func loadPasses() async -> String? {
        await load(into: \.passes, path: "packages/my", key: "packages", make: WashPass.init)
    }

    /// The pass to show for a plate: usable first (not expired, washes left), then used up, then expired.
    /// Ties go to the pass that ends last, so a renewed package wins over the old one.
    func bestPass(plate: String) -> WashPass? {
        func rank(_ pass: WashPass) -> Int {
            if pass.isOver { return 2 }
            return pass.hasWashes ? 0 : 1
        }
        return passes.filter { $0.plate == plate }.min { a, b in
            let left = rank(a)
            let right = rank(b)
            return left != right ? left < right : a.end > b.end
        }
    }

    /// A company car shows the company's washes instead of a package, unless only the driver's own
    /// package for that plate can still be used.
    func companyCar(plate: String) -> CompanyCar? {
        guard let company = cars.first(where: { $0.plate == plate })?.companyCar else { return nil }
        if company.blocksQR, let pass = bestPass(plate: plate), !PackagePlan(pass: pass).blocksQR { return nil }
        return company
    }

    var selectedCar: Car? {
        cars.first { $0.id == selectedCarID } ?? cars.first
    }

    func loadHome() async -> String? {
        async let branchError = loadBranches()
        async let carError = loadCars()
        async let visitError = loadVisits()
        async let passError = loadPasses()
        async let invites: Void = loadFleetInvites()
        let errors = await [branchError, carError, visitError, passError]
        await invites
        return errors.compactMap { $0 }.first
    }

    /// Company cars waiting for the driver's yes. Quiet on failure: the next load asks again.
    func loadFleetInvites() async {
        guard user?.isManager != true,
              let json = try? await APIClient.shared.send("fleet-invites") else { return }
        fleetInvites = json["invites"]?.array.compactMap(FleetInvite.init) ?? []
    }

    /// The driver's answer about a company car. A yes makes their car a company car, so cars and passes reload.
    func answerFleetInvite(_ id: Int, accept: Bool) async throws {
        _ = try await APIClient.shared.send("fleet-invites/\(id)/\(accept ? "accept" : "decline")", method: "POST")
        dropFleetInvite(id)
        if accept {
            async let cars = loadCars()
            async let passes = loadPasses()
            _ = await (cars, passes)
        }
    }

    /// Answered, or nothing left to ask (answered elsewhere, or an administrator has to fix the car first).
    func dropFleetInvite(_ id: Int) {
        fleetInvites.removeAll { $0.id == id }
    }

    func loadOffers(carID: Int) async -> String? {
        offersCarID = carID
        do {
            let json = try await APIClient.shared.send("packages?carid=\(carID)&discount=1")
            guard offersCarID == carID else { return nil }
            offers = json["packages"]?.array.compactMap(CatalogOffer.init) ?? []
            return nil
        } catch {
            guard offersCarID == carID else { return nil }
            offers = []
            return describe(error)
        }
    }

    func loadShop() async -> String? {
        do {
            let json = try await APIClient.shared.send("shop/home")
            vouchers = products(json["vouchers"], kind: "voucher")
            tickets = products(json["tickets"], kind: "ticket")
            ticketArchive = products(json["my_tickets"], kind: "ticket")
            ownedVouchers = json["my_vouchers"]?.array.enumerated().compactMap { index, item -> OwnedVoucher? in
                let name = item.string("name") ?? ""
                let code = item.string("code") ?? ""
                let id = item.int("id") ?? index
                let voucherID = item.int("voucher_id") ?? id
                guard !name.isEmpty || !code.isEmpty else { return nil }
                return OwnedVoucher(id: id, voucherID: voucherID, name: name, code: code, photo: shopPhoto(item.string("photo")))
            } ?? []
            ownedTickets = json["my_tickets"]?.array.compactMap { item -> OwnedTicket? in
                guard let id = item.int("id") ?? item.int("ticket_id") else { return nil }
                return OwnedTicket(id: id, name: item.string("name") ?? "", qty: item.int("qty") ?? 1, photo: shopPhoto(item.string("photo")))
            } ?? []
            vouchers = vouchers.map { item in
                fillOwned(item, ownedVouchers.filter { $0.voucherID == item.id }.count)
            }
            tickets = tickets.map { item in
                fillOwned(item, ownedTickets.first { $0.id == item.id }?.qty ?? 0)
            }
            return nil
        } catch {
            return describe(error)
        }
    }

    func loadAgenda() async -> String? {
        await load(into: \.agenda, path: "allrecords", key: "appointments", make: Visit.init)
    }

    func book(branch: Int, service: Int, car: Int, date: String, time: String) async throws {
        _ = try await APIClient.shared.send("appointments/add", method: "POST", body: [
            "car_wash_id": branch,
            "service_id": service,
            "car_id": car,
            "date": date,
            "time": time,
        ])
        _ = await loadVisits()
    }

    func cancelVisit(_ id: Int) async throws {
        _ = try await APIClient.shared.send("appointments/\(id)/remove", method: "DELETE")
        // The booking stays in the history as cancelled.
        _ = await loadVisits()
    }

    func removePass(_ id: Int) async throws {
        _ = try await APIClient.shared.send("packages/\(id)/remove", method: "DELETE")
        passes.removeAll { $0.id == id }
    }

    /// Buys the package by its id; a discount package has one price, so the server ignores `month` for it.
    func buyPackage(carID: Int, packageID: Int, month: Int, renewal: Bool) async throws -> URL {
        let json = try await APIClient.shared.send("packages/buy", method: "POST", body: [
            "car_id": carID,
            "package_id": packageID,
            "sub_term": month,
            "renewal": renewal,
        ])
        guard let raw = json.string("url"), let url = URL(string: raw), url.scheme?.lowercased() == "https" else {
            throw APIError.server(text(.errorGeneric))
        }
        return url
    }

    func qrSVG(passID: Int) async throws -> QRCodeImage {
        try await svgCode("packages/\(passID)/qr")
    }

    /// The rotating code of a company car; the server replaces it on every call.
    func companyQRSVG(carID: Int) async throws -> QRCodeImage {
        try await svgCode("mycars/\(carID)/company-qr")
    }

    /// Whether the package code on screen (`codeID`) still works: a wash, or a newer code on another phone, ends it.
    func qrLive(passID: Int, codeID: String?) async -> CodeState? {
        await liveCheck("packages/\(passID)/qr/live", codeID: codeID)
    }

    /// Whether the company car code on screen still works.
    func companyQRLive(carID: Int, codeID: String?) async -> CodeState? {
        await liveCheck("mycars/\(carID)/company-qr/live", codeID: codeID)
    }

    /// A dropped connection counts as still live, so the next check asks again; nil when the server can't tell
    /// (an older server), and the code then only renews when it expires.
    private func liveCheck(_ path: String, codeID: String?) async -> CodeState? {
        let query = codeID.map { "?code=\($0)" } ?? ""
        do {
            let json = try await APIClient.shared.send(path + query)
            guard let live = json.bool("live") else { return nil }
            if live { return .live }
            return json.bool("replaced") == true ? .replaced : .spent
        } catch APIError.network {
            return .live
        } catch {
            return nil
        }
    }

    private func svgCode(_ path: String) async throws -> QRCodeImage {
        let (data, http) = try await APIClient.shared.bytes(path)
        guard let text = String(data: data, encoding: .utf8), text.contains("<svg") else {
            throw APIError.server(text(.errorGeneric))
        }
        let expires: Date
        if let raw = http.value(forHTTPHeaderField: "X-QR-Expires"), let stamp = TimeInterval(raw) {
            // The stamp is on the server's clock. Its lifetime is measured against the server's own `Date`, so a
            // phone clock that runs ahead doesn't see every new code as already expired and ask again each second.
            let serverNow = http.value(forHTTPHeaderField: "Date").flatMap { Self.httpDate.date(from: $0) }
            expires = Date().addingTimeInterval(stamp - (serverNow ?? Date()).timeIntervalSince1970)
        } else {
            expires = Date().addingTimeInterval(6 * 60)
        }
        // Which code this is, for the live check; only a short hex id is taken.
        let id = http.value(forHTTPHeaderField: "X-QR-Id").flatMap { raw in
            !raw.isEmpty && raw.count <= 64 && raw.allSatisfy(\.isHexDigit) ? raw : nil
        }
        return QRCodeImage(svg: text, expires: expires, id: id)
    }

    /// The backend maps the catalog pick (`source` + ids) to its own model row (`CarCatalog::resolveModelId`).
    /// The generation and modification the driver picked; the server reads the body type and photo from them.
    /// VIN and colour come from the tech passport scan or the driver; empty ones are not sent.
    func addCar(plate: String, brand: CatalogRow, model: CatalogRow, year: Int?, generation: Int? = nil, modification: Int? = nil, fuel: FuelType? = nil,
                vin: String = "", color: String = "") async throws {
        var body: [String: Any] = [
            "plate": plate,
            "source": model.source,
            "brand_id": brand.id,
            "model_id": model.id,
        ]
        if let year { body["year"] = year }
        if let generation { body["generation_id"] = generation }
        if let modification { body["modification_id"] = modification }
        if let fuel { body["fuel_type"] = fuel.rawValue }
        let vin = vin.trimmingCharacters(in: .whitespaces)
        let color = color.trimmingCharacters(in: .whitespaces)
        if !vin.isEmpty { body["vin"] = vin }
        if !color.isEmpty { body["color"] = color }
        _ = try await APIClient.shared.send("mycars/add", method: "POST", body: body)
        _ = await loadCars()
    }

    /// The driver's pick for a car whose body type waits (`POST mycars/{id}/body`): the server takes only one of
    /// the types geoapi.ge named for it, and grants nothing on its own.
    func chooseBody(carID: Int, type: String) async throws {
        _ = try await APIClient.shared.send("mycars/\(carID)/body", method: "POST", body: ["car_type": type])
        _ = await loadCars()
    }

    /// Asks geoapi.ge again about a car whose type it could not tell; the server's note when it still can't.
    func recheckBody(carID: Int) async throws -> String {
        let json = try await APIClient.shared.send("mycars/\(carID)/body/check", method: "POST")
        _ = await loadCars()
        return json.string("message") ?? ""
    }

    func removeCar(_ id: Int) async throws {
        _ = try await APIClient.shared.send("mycars/\(id)/remove", method: "DELETE")
        cars.removeAll { $0.id == id }
    }

    func saveProfile(name: String, surname: String, sex: String) async throws {
        var body: [String: Any] = [:]
        if !name.isEmpty { body["name"] = name }
        if !surname.isEmpty { body["surname"] = surname }
        if sex == "male" || sex == "female" { body["sex"] = sex }
        _ = try await APIClient.shared.send("me/edit", method: "POST", body: body)
        await reloadMe()
    }

    func deleteAccount() async throws {
        _ = try await APIClient.shared.send("account/delete", method: "POST")
        await logout()
    }

    func buyVoucher(_ id: Int, qty: Int) async throws {
        _ = try await APIClient.shared.send("vouchers/buy", method: "POST", body: ["voucher_id": id, "qty": qty])
        await reloadMe()
        _ = await loadShop()
    }

    func loadVoucherHistory() async throws -> [VoucherRecord] {
        let json = try await APIClient.shared.send("vouchers/history")
        return json["vouchers"]?.array.compactMap(VoucherRecord.init) ?? []
    }

    func loadTransactions() async throws -> [PointTx] {
        let json = try await APIClient.shared.send("transactions")
        return json["transactions"]?.array.compactMap(PointTx.init) ?? []
    }

    func loadReferrals() async throws -> [ReferralPerson] {
        let json = try await APIClient.shared.send("referrals/list", method: "POST")
        return json["referrals"]?.array.compactMap(ReferralPerson.init) ?? []
    }

    func referralLink() async throws -> String {
        let json = try await APIClient.shared.send("me/get-referral-link")
        guard let link = json.string("referral_link"), !link.isEmpty else {
            throw APIError.server(text(.errorGeneric))
        }
        return link
    }

    func buyTicket(_ id: Int, qty: Int) async throws {
        _ = try await APIClient.shared.send("tickets/buy", method: "POST", body: ["ticket_id": id, "qty": qty])
        await reloadMe()
        _ = await loadShop()
    }

    func readQR(_ code: String) async throws -> ScanHit {
        // One path segment only: "/", "?", "#" and ".." from a crafted QR must not reach other endpoints.
        let segment = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_~")
        guard let encoded = code.addingPercentEncoding(withAllowedCharacters: segment), !encoded.isEmpty else {
            throw APIError.server(text(.errorGeneric))
        }
        let json = try await APIClient.shared.send("checkqr/\(encoded)")
        guard let hit = ScanHit(json) else { throw APIError.server(text(.errorGeneric)) }
        return hit
    }

    func approve(_ hit: ScanHit) async throws {
        _ = try await APIClient.shared.send(
            hit.company == nil ? "package/\(hit.packageID)/approve" : "corporate-wash/\(hit.packageID)/approve",
            method: "POST",
            body: ["approve_token": hit.token]
        )
    }

    /// The HTTP `Date` header: "Fri, 06 Nov 2026 21:30:00 GMT".
    private static let httpDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()

    private func fillOwned(_ item: ShopProduct, _ counted: Int) -> ShopProduct {
        ShopProduct(
            id: item.id,
            name: item.name,
            price: item.price,
            kind: item.kind,
            limit: item.limit,
            owned: max(item.owned, counted),
            detail: item.detail,
            category: item.category,
            badge: item.badge,
            photo: item.photo,
            ends: item.ends,
            terms: item.terms,
            footer: item.footer,
            map: item.map,
            available: item.available
        )
    }

    private func products(_ json: JSON?, kind: String) -> [ShopProduct] {
        json?.array.compactMap { item -> ShopProduct? in
            guard item.bool("deleted") != true, let id = item.int("id") else { return nil }
            let percent = item.int("percent") ?? 0
            let category = item["category"]?.string("name") ?? ""
            return ShopProduct(
                id: id,
                name: item.string("name") ?? "",
                price: item.int("price") ?? 0,
                kind: kind,
                // A voucher's limit per user; `count` is the stock in all, not what one person may buy.
                limit: item.int("user_limit") ?? 0,
                owned: item.int("owned") ?? 0,
                detail: item.string("description") ?? "",
                category: category,
                badge: kind == "voucher" && percent > 0 ? "-\(percent)%" : "",
                photo: shopPhoto(item.string("photo")),
                ends: item.string("date_to") ?? "",
                terms: item.string("conditions") ?? "",
                footer: item.string("footer_text") ?? "",
                map: item.string("footer_geo") ?? "",
                available: item.int("left")
            )
        } ?? []
    }

    private func load<Item>(
        into keyPath: ReferenceWritableKeyPath<AppModel, [Item]>,
        path: String,
        key: String,
        make: @escaping (JSON) -> Item?
    ) async -> String? {
        do {
            let json = try await APIClient.shared.send(path)
            self[keyPath: keyPath] = json[key]?.array.compactMap(make) ?? []
            return nil
        } catch {
            return describe(error)
        }
    }
}
