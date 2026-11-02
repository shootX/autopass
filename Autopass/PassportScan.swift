import Foundation

/// What the tech passport scan gave: the QR code on the back (plate, make and model) and the VIN line (field E).
/// Everything is read on the phone by Apple's system scanner; no photo is taken, kept or sent, and the owner's name,
/// address and personal number are never read.
struct PassportScan: Equatable {
    /// A: registration number, AA000AA, from the QR.
    var plate: String?
    /// The QR's third part, make and model together ("SUBARU CROSSTREK SPORT"); the catalog splits it.
    var makeModel: String?
    /// Make and model after the review card split or edited them.
    var make: String?
    var model: String?
    /// E: VIN, 17 letters and digits.
    var vin: String?
    /// The QR text, upper-cased, so the catalog can still find a make in it.
    var text: [String] = []

    var isEmpty: Bool { plate == nil && makeModel == nil && make == nil && model == nil && vin == nil }
}

/// Reads the QR code printed on the back of a Georgian tech passport. Pure, so it can be checked without a camera.
enum PassportParser {
    /// "KX074XK/AJA8980191/SUBARU CROSSTREK SPORT": plate, certificate number (never used or kept), make and model.
    /// Any other QR code gives nil.
    static func qr(_ payload: String) -> PassportScan? {
        let parts = payload.uppercased().split(separator: "/", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts.count >= 3 else { return nil }
        let plate = parts[0].filter { $0.isLetter || $0.isNumber }
        guard PlateInput.valid(plate) else { return nil }
        var scan = PassportScan()
        scan.plate = plate
        scan.makeModel = clean(parts[2...].joined(separator: " "))
        scan.text = [plate, scan.makeModel].compactMap { $0 }
        return scan
    }

    /// Latin letters, digits, spaces and dashes only ("CROSSTREK SPORT").
    private static func clean(_ raw: String) -> String? {
        let kept = raw.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == " " || $0 == "-") }
        let out = kept.split(separator: " ").joined(separator: " ")
        return out.count >= 2 ? out : nil
    }
}
