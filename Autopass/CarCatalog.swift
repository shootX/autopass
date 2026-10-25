import Foundation

/// A brand, model or year from the backend catalog. The backend serves its CarAPI list and falls back
/// to its own table when CarAPI is down; `source` says which id space an id belongs to (`carapi` or `local`).
struct CatalogRow: Identifiable, Equatable, Hashable {
    let id: Int
    let name: String
    let source: String
    /// Second line in the picker: years, engine, body type.
    var detail = ""
    /// Brand logo or generation photo, served by our backend.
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

/// `/api/cars/brands`, `/api/cars/brands/{id}/models` and `/api/cars/years` (backend `CarsController`).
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

    /// Generations of a geoapi.ge model, only those built in `year` when one is picked.
    static func generations(brand: CatalogRow, model: CatalogRow, year: Int?) async throws -> [CatalogRow] {
        var query = "brand_id=\(brand.id)"
        if let year { query += "&year=\(year)" }
        let json = try await APIClient.shared.send("cars/models/\(model.id)/generations?\(query)")
        return (json["generations"]?.array ?? []).compactMap { item in
            guard let id = item.int("id"), let name = item.string("name"), !name.isEmpty else { return nil }
            let end = item.int("year_end").map(String.init) ?? "…"
            let years = item.int("year_start").map { "\($0)–\(end)" } ?? ""
            let detail = [years, item.string("body_type") ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
            return CatalogRow(id: id, name: name, source: model.source, detail: detail, image: httpsURL(item.string("photo")))
        }
    }

    static func modifications(model: CatalogRow, generation: CatalogRow, year: Int?) async throws -> [CatalogRow] {
        let query = year.map { "?year=\($0)" } ?? ""
        let json = try await APIClient.shared.send("cars/models/\(model.id)/generations/\(generation.id)/modifications\(query)")
        return (json["modifications"]?.array ?? []).compactMap { item in
            guard let id = item.int("id"), let name = item.string("name"), !name.isEmpty else { return nil }
            let detail = [
                item.int("engine_volume_cc").map { "\($0) cm³" },
                item.int("power_hp").map { "\($0) hp" },
                item.string("fuel"),
                item.string("transmission"),
            ].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            return CatalogRow(id: id, name: name, source: model.source, detail: detail)
        }
    }
}
