import Foundation

/// Turns a tech passport scan into the add-car picks. Each step is taken only when the catalog leaves one clear
/// answer; otherwise it stays empty for the driver, so a body type, generation or modification is never guessed.
struct PassportPicks {
    var brand: CatalogRow?
    var model: CatalogRow?
    var year: CatalogRow?
    var generation: CatalogRow?
    var modification: CatalogRow?
    /// The catalog has no generation (or modification) for this car in that year, so the step is not asked.
    var noGeneration = false
    var noModification = false
}

enum PassportMatch {
    static func picks(for scan: PassportScan) async throws -> PassportPicks {
        var out = PassportPicks()
        let (brand, model) = try await brandModel(for: scan)
        out.brand = brand
        out.model = model
        guard let brand, let model else { return out }
        guard let year = scan.year,
              let row = try await CarCatalog.years(brand: brand, model: model).first(where: { $0.id == year }) else { return out }
        out.year = row
        // Generations and modifications exist only in the geoapi.ge catalog.
        guard model.source == "carapi" else { return out }
        let generations = try await CarCatalog.generations(brand: brand, model: model, year: year)
        if generations.isEmpty {
            out.noGeneration = true
            out.noModification = true
            return out
        }
        guard generations.count == 1, let generation = generations.first else { return out }
        out.generation = generation
        let modifications = try await CarCatalog.modifications(model: model, generation: generation, year: year)
        if modifications.isEmpty {
            out.noModification = true
            return out
        }
        out.modification = modification(modifications, scan: scan, model: model)
        return out
    }

    /// The catalog brand and model for the printed make and model (D.1, D.3), or for the QR's "SUBARU CROSSTREK SPORT",
    /// where the brand is the longest catalog name the text starts with and the model is what follows it.
    static func brandModel(for scan: PassportScan) async throws -> (CatalogRow?, CatalogRow?) {
        let printedMake = scan.make ?? scan.makeModel
        let brands = try await cachedBrands()
        guard let brand = best(brands, printed: printedMake, text: scan.text) else { return (nil, nil) }
        let printedModel = scan.model ?? scan.makeModel.flatMap { remainder(of: $0, after: brand.name) }
        let models = try await CarCatalog.models(brand: brand)
        return (brand, best(models, printed: printedModel, text: scan.text))
    }

    /// "SUBARU CROSSTREK SPORT" after "Subaru" → "CROSSTREK SPORT".
    static func remainder(of text: String, after brand: String) -> String? {
        let words = text.split(separator: " ").map(String.init)
        let target = key(brand)
        var joined = ""
        for (index, word) in words.enumerated() {
            joined += key(word)
            if joined == target {
                let rest = words.dropFirst(index + 1).joined(separator: " ")
                return rest.isEmpty ? nil : rest
            }
            if joined.count >= target.count { break }
        }
        return nil
    }

    @MainActor private static var brandList: [CatalogRow] = []

    /// The brand list changes rarely; the review card asks again on every edit.
    @MainActor private static func cachedBrands() async throws -> [CatalogRow] {
        if brandList.isEmpty { brandList = try await CarCatalog.brands() }
        return brandList
    }

    /// One modification left after the engine size (P.1) and the trim words printed after the model name.
    private static func modification(_ rows: [CatalogRow], scan: PassportScan, model: CatalogRow) -> CatalogRow? {
        if rows.count == 1 { return rows.first }
        var left = rows
        if let cc = scan.engineCC {
            left = left.filter { row in engineCC(row).map { abs($0 - cc) <= 50 } ?? false }
        }
        if left.count > 1, let printed = scan.model {
            let trim = printed.uppercased().split(separator: " ").map { String($0) }
                .filter { !key(model.name).contains(key($0)) }
            if !trim.isEmpty {
                let named = left.filter { row in trim.allSatisfy { key(row.name).contains(key($0)) } }
                if !named.isEmpty { left = named }
            }
        }
        return left.count == 1 ? left.first : nil
    }

    private static func engineCC(_ row: CatalogRow) -> Int? {
        guard let range = row.detail.range(of: #"\d{3,5}(?= cm³)"#, options: .regularExpression) else { return nil }
        return Int(row.detail[range])
    }

    /// The printed name first: an exact match, else the longest catalog name it starts with ("CROSSTREK SPORT" →
    /// "Crosstrek"). Without a printed name, the longest catalog name found as a word in the scan (the QR text).
    private static func best(_ rows: [CatalogRow], printed: String?, text: [String]) -> CatalogRow? {
        if let printed {
            let wanted = key(printed)
            if let exact = rows.first(where: { key($0.name) == wanted }) { return exact }
            let starts = rows.filter { let name = key($0.name); return name.count >= 2 && wanted.hasPrefix(name) }
            if let longest = starts.max(by: { key($0.name).count < key($1.name).count }) { return longest }
        }
        let words = Set(text.flatMap { line in
            line.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map { key(String($0)) }
        })
        let joined = " " + text.joined(separator: " ").uppercased() + " "
        let found = rows.filter { row in
            let name = key(row.name)
            guard name.count >= 3 else { return false }
            // A one-word name must be a whole word; a longer one ("Land Rover") must appear as printed.
            return row.name.contains(" ") ? joined.contains(" " + row.name.uppercased() + " ") : words.contains(name)
        }
        return found.max(by: { key($0.name).count < key($1.name).count })
    }

    /// "Mercedes-Benz" and "MERCEDES BENZ" compare equal.
    private static func key(_ raw: String) -> String {
        raw.uppercased().filter { $0.isLetter || $0.isNumber }
    }
}
