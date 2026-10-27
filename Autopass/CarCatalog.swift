import Foundation

/// A brand, model or year from the backend catalog. The backend serves its CarAPI list and falls back
/// to its own table when CarAPI is down; `source` says which id space an id belongs to (`carapi` or `local`).
struct CatalogRow: Identifiable, Equatable, Hashable {
    let id: Int
    let name: String
    let source: String
    /// Second line in the picker.
    var detail = ""
    /// Brand logo, served by our backend.
    var image: URL? = nil

    init(id: Int, name: String, source: String, detail: String = "", image: URL? = nil) {
        self.id = id
        self.name = name
        self.source = source
        self.detail = detail
        self.image = image
    }

    init?(_ json: JSON) {
        guard let id = json.int("id"), let name = json.string("name"), !name.isEmpty else { return nil }
        self.init(id: id, name: name, source: json.string("source") ?? "local", image: httpsURL(json.string("logo") ?? json.string("photo")))
    }
}

private func httpsURL(_ raw: String?) -> URL? {
    guard let raw, let url = URL(string: raw), url.scheme?.lowercased() == "https" else { return nil }
    return url
}

/// `/api/cars/brands`, `/api/cars/brands/{id}/models`, `/api/cars/years` and `/api/cars/body-types` (backend `CarsController`).
enum CarCatalog {
    static func brands() async throws -> [CatalogRow] {
        let json = try await APIClient.shared.send("cars/brands")
        return json["brands"]?.array.compactMap(CatalogRow.init) ?? []
    }

    static func models(brand: CatalogRow) async throws -> [CatalogRow] {
        let json = try await APIClient.shared.send("cars/brands/\(brand.id)/models")
        return json["models"]?.array.compactMap(CatalogRow.init) ?? []
    }

    /// Production years for the model, newest first, or every year when the catalog has none.
    static func years(brand: CatalogRow, model: CatalogRow) async throws -> [CatalogRow] {
        let query = "source=\(model.source)&brand_id=\(brand.id)&model_id=\(model.id)"
        let json = try await APIClient.shared.send("cars/years?\(query)")
        return (json["years"]?.array ?? []).compactMap(\.int).map { CatalogRow(id: $0, name: String($0), source: "") }
    }

    /// What geoapi.ge says about the model's body in that year (`/api/cars/body-types`).
    static func bodyTypes(brand: CatalogRow, model: CatalogRow, year: Int) async throws -> BodyOptions {
        let query = "source=\(model.source)&brand_id=\(brand.id)&model_id=\(model.id)&year=\(year)"
        return BodyOptions(try await APIClient.shared.send("cars/body-types?\(query)"))
    }
}

/// confirmed: one type, set on its own. choose: the driver may pick one of `types` now or later (incomplete: geoapi.ge
/// left some variants unnamed). unknown: geoapi.ge can't tell (or did not answer); the car is saved and waits.
struct BodyOptions: Equatable {
    var status: BodyStatus
    var types: [String]
    var incomplete = false

    init(status: BodyStatus, types: [String], incomplete: Bool = false) {
        self.status = status
        self.types = types
        self.incomplete = incomplete
    }

    init(_ json: JSON) {
        types = (json["body_types"]?.array ?? []).compactMap { $0.string("key") }
        incomplete = json.bool("incomplete") ?? false
        // An older server sends no status: one type was set on its own, several were asked.
        status = json.string("status").flatMap(BodyStatus.init) ?? (types.count == 1 ? .confirmed : types.isEmpty ? .unknown : .choose)
    }
}

/// Body type names for the codes geoapi.ge uses; an unknown code is shown as it comes.
enum BodyLabel {
    static func title(_ code: String, _ lang: String) -> String {
        // Backend keys are snake_case ("panel_van"); catalog names may come with spaces or dashes.
        let key = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: " ", with: "_").replacingOccurrences(of: "-", with: "_")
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
            "panel_van": ("დახურული ფურგონი", "Panel van", "Цельнометаллический фургон"),
            "bus": ("ავტობუსი", "Bus", "Автобус"),
            "truck": ("სატვირთო", "Truck", "Грузовик"),
            "chassis_cab": ("შასი კაბინით", "Chassis cab", "Шасси с кабиной"),
            "flatbed_truck": ("ბორტიანი სატვირთო", "Flatbed truck", "Бортовой грузовик"),
            "tractor_unit": ("საწევარი", "Tractor unit", "Седельный тягач"),
        ]
        guard let item = names[key] else { return code }
        return Copy.pick(lang, item.0, item.1, item.2)
    }
}
