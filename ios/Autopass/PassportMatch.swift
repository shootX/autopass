import Foundation

/// Finds the catalog brand and model for a tech passport scan. A pick is made only when the catalog has a clear
/// answer; otherwise it stays empty for the driver, so nothing is guessed.
enum PassportMatch {
    /// The catalog brand and model for the make and model typed on the review card, or for the QR's "SUBARU CROSSTREK SPORT",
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
