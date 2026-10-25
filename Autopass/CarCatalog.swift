import Foundation

/// A brand, model or year from the backend catalog. The backend serves its CarAPI list and falls back
/// to its own table when CarAPI is down; `source` says which id space an id belongs to (`carapi` or `local`).
struct CatalogRow: Identifiable, Equatable, Hashable {
    let id: Int
    let name: String
    let source: String

    init(id: Int, name: String, source: String) {
        self.id = id
        self.name = name
        self.source = source
    }

    init?(_ json: JSON) {
        guard let id = json.int("id"), let name = json.string("name"), !name.isEmpty else { return nil }
        self.init(id: id, name: name, source: json.string("source") ?? "local")
    }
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
}
