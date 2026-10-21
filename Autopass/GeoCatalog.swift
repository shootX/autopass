import Foundation

struct CatalogRow: Identifiable, Equatable, Hashable {
    let id: String
    let slug: String
    let name: String
    let label: String
    let bodyType: String?

    init?(_ json: JSON) {
        guard let id = json.string("id"), !id.isEmpty else { return nil }
        let name = json.string("name") ?? ""
        let label = json.string("label") ?? json.string("display_label") ?? name
        let title = label.isEmpty ? name : label
        guard !title.isEmpty else { return nil }
        self.id = id
        slug = json.string("slug") ?? ""
        self.name = name.isEmpty ? title : name
        self.label = title
        bodyType = json.string("body_type")
    }
}

struct VehicleSpec: Equatable {
    let bodyType: String
    let photoMatches: Bool

    init(_ json: JSON) {
        bodyType = json.string("body_type") ?? ""
        photoMatches = json.bool("photo_matches_generation") == true
    }
}

enum BodyLabel {
    static func title(_ code: String, _ lang: String) -> String {
        let key = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let names: [String: (String, String, String)] = [
            "sedan": ("სედანი", "Sedan", "Седан"),
            "hatchback": ("ჰეჩბეკი", "Hatchback", "Хэтчбек"),
            "liftback": ("ლიფტბეკი", "Liftback", "Лифтбек"),
            "wagon": ("უნივერსალი", "Wagon", "Универсал"),
            "coupe": ("კუპე", "Coupe", "Купе"),
            "minivan": ("მინივენი", "Minivan", "Минивэн"),
            "van": ("ფურგონი", "Van", "Фургон"),
            "pickup": ("პიკაპი", "Pickup", "Пикап"),
            "suv": ("ჯიპი", "SUV", "Внедорожник"),
            "crossover": ("კროსოვერი", "Crossover", "Кроссовер"),
            "convertible": ("კაბრიოლეტი", "Convertible", "Кабриолет"),
            "cabrio": ("კაბრიოლეტი", "Convertible", "Кабриолет"),
        ]
        guard let item = names[key] else { return code }
        switch lang {
        case "en": return item.1
        case "ru": return item.2
        default: return item.0
        }
    }
}

enum GeoError: Error {
    case failed
}

/// საჯარო გასაღები ვიჯეტისთვისაა. თუ პროექტი ამ origin-ს არ უშვებს, კატალოგი საიტის არჩევანზე რჩება.
actor GeoCatalog {
    static let shared = GeoCatalog()

    private let publicKey = "geoapi_pk_14432cc4c39233e62e2e1721a9cf214c"
    private let appOrigin = "https://wash.socialsave.cc"
    private let session: URLSession
    private var ready = false
    private var widgetOK: Bool?
    private var cache: [String: [CatalogRow]] = [:]

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieAcceptPolicy = .always
        config.httpShouldSetCookies = true
        config.httpCookieStorage = HTTPCookieStorage()
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)
    }

    func brands() async throws -> [CatalogRow] {
        let list = try await catalog("brands", picker: "/api/picker/brands")
        return sortBrands(list)
    }

    func models(brand: CatalogRow) async throws -> [CatalogRow] {
        let slug = brand.slug.isEmpty ? brand.id : brand.slug
        let list = try await catalog(
            "brands/\(encode(slug))/models",
            picker: "/api/picker/brands/\(encode(brand.id))/models"
        )
        return list.sorted(by: sortName)
    }

    func years(modelID: String) async throws -> [CatalogRow] {
        try await catalog("models/\(encode(modelID))/years", picker: "/api/picker/models/\(encode(modelID))/years")
    }

    func generations(modelID: String, year: String) async throws -> [CatalogRow] {
        let list = try await catalog(
            "models/\(encode(modelID))/generations",
            picker: "/api/picker/models/\(encode(modelID))/generations",
            query: ["year": year]
        )
        var seen: Set<String> = []
        return list.filter { seen.insert($0.label).inserted }
    }

    func modifications(generationID: String, year: String) async throws -> [CatalogRow] {
        try await pickerRows("/api/picker/generations/\(encode(generationID))/modifications", query: ["year": year])
    }

    func spec(modificationID: String) async throws -> VehicleSpec {
        let json = try await get("/api/picker/modifications/\(encode(modificationID))")
        return VehicleSpec(json["data"] ?? json)
    }

    func photo(modelID: String, generationID: String) async throws -> Data? {
        try await bytes("/api/models/\(encode(modelID))/photo", query: ["generation": generationID])
    }

    private func catalog(_ widgetPath: String, picker pickerPath: String, query: [String: String] = [:]) async throws -> [CatalogRow] {
        if await allowsWidget() {
            return try await widgetRows(widgetPath, query: query)
        }
        return try await pickerRows(pickerPath, query: query)
    }

    private func allowsWidget() async -> Bool {
        if let widgetOK { return widgetOK }
        do {
            _ = try await postWidget("brands", fields: ["page": "1", "per_page": "1"])
            widgetOK = true
        } catch {
            widgetOK = false
        }
        return widgetOK ?? false
    }

    private func widgetRows(_ path: String, query: [String: String]) async throws -> [CatalogRow] {
        try await pages("w:" + path, query: query) { pageQuery in
            try await self.postWidget(path, fields: pageQuery)
        }
    }

    private func pickerRows(_ path: String, query: [String: String] = [:]) async throws -> [CatalogRow] {
        try await pages(path, query: query) { pageQuery in
            try await self.get(path, query: pageQuery)
        }
    }

    private func pages(_ key: String, query: [String: String], load: ([String: String]) async throws -> JSON) async throws -> [CatalogRow] {
        let cacheKey = key + "?" + query.keys.sorted().map { "\($0)=\(query[$0] ?? "")" }.joined(separator: "&")
        if let cached = cache[cacheKey] { return cached }
        var all: [CatalogRow] = []
        var page = 1
        var total = 0
        repeat {
            var pageQuery = query
            pageQuery["page"] = String(page)
            pageQuery["per_page"] = "100"
            let json = try await load(pageQuery)
            all.append(contentsOf: json["data"]?.array.compactMap(CatalogRow.init) ?? [])
            total = json["meta"]?.int("total") ?? all.count
            page += 1
        } while all.count < total && page <= 40
        cache[cacheKey] = all
        return all
    }

    private func postWidget(_ path: String, fields: [String: String]) async throws -> JSON {
        let encoded = publicKey.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? publicKey
        guard let url = URL(string: "https://geoapi.ge/widget/v1/\(encoded)/\(path)") else { throw GeoError.failed }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(appOrigin, forHTTPHeaderField: "Origin")
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: fields)
        } catch {
            throw GeoError.failed
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw GeoError.failed
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw GeoError.failed }
        return (try? JSON.parse(data)) ?? JSON([:])
    }

    private func get(_ path: String, query: [String: String] = [:], retry: Bool = false) async throws -> JSON {
        let (data, http) = try await load(path, query: query, retry: retry)
        guard (200..<300).contains(http.statusCode) else { throw GeoError.failed }
        return (try? JSON.parse(data)) ?? JSON([:])
    }

    private func bytes(_ path: String, query: [String: String]) async throws -> Data? {
        let (data, http) = try await load(path, query: query, retry: false)
        guard (200..<300).contains(http.statusCode), !data.isEmpty else { return nil }
        if http.value(forHTTPHeaderField: "Content-Type")?.contains("json") == true { return nil }
        return data
    }

    private func load(_ path: String, query: [String: String], retry: Bool) async throws -> (Data, HTTPURLResponse) {
        try await warm()
        var parts = URLComponents(string: "https://geoapi.ge\(path)")
        if !query.isEmpty {
            parts?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = parts?.url else { throw GeoError.failed }
        var request = URLRequest(url: url)
        request.setValue(Self.browser, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("https://geoapi.ge", forHTTPHeaderField: "Origin")
        request.setValue("https://geoapi.ge/", forHTTPHeaderField: "Referer")
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw GeoError.failed
        }
        guard let http = response as? HTTPURLResponse else { throw GeoError.failed }
        if http.statusCode == 403, !retry {
            ready = false
            cache.removeAll()
            return try await load(path, query: query, retry: true)
        }
        return (data, http)
    }

    private func warm() async throws {
        if ready { return }
        guard let url = URL(string: "https://geoapi.ge/") else { throw GeoError.failed }
        var request = URLRequest(url: url)
        request.setValue(Self.browser, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        let response: URLResponse
        do {
            (_, response) = try await session.data(for: request)
        } catch {
            throw GeoError.failed
        }
        guard let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode) else {
            throw GeoError.failed
        }
        let cookies = session.configuration.httpCookieStorage?.cookies ?? []
        guard cookies.contains(where: { $0.name == "geoapi-session" }) else { throw GeoError.failed }
        ready = true
    }

    private func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? value
    }

    private static let browser = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

    private static let popular = [
        "toyota", "bmw", "mercedes-benz", "mercedes", "audi", "volkswagen",
        "honda", "hyundai", "kia", "ford", "nissan", "lexus", "mazda", "porsche",
    ]

    private func sortBrands(_ rows: [CatalogRow]) -> [CatalogRow] {
        rows.sorted { a, b in
            let left = Self.popular.firstIndex(of: a.name.lowercased())
            let right = Self.popular.firstIndex(of: b.name.lowercased())
            switch (left, right) {
            case let (l?, r?): return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            default: return sortName(a, b)
            }
        }
    }

    private func sortName(_ a: CatalogRow, _ b: CatalogRow) -> Bool {
        let leftDigit = a.name.first?.isNumber == true
        let rightDigit = b.name.first?.isNumber == true
        if leftDigit != rightDigit { return !leftDigit }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}
