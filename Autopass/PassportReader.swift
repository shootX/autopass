import UIKit
import Vision

/// What one photo of a Georgian tech passport (registration certificate) gave. Everything is read on the phone
/// with Apple Vision: the photo is never sent or kept, and the owner's name, address and personal number on the
/// front side are never picked up.
struct PassportScan: Equatable {
    /// A: registration number, AA000AA. The QR code on the back carries it too.
    var plate: String?
    /// B (front side): manufacture year.
    var year: Int?
    /// D.1 and D.3, as printed ("SUBARU", "CROSSTREK SPORT").
    var make: String?
    var model: String?
    /// The QR's third part, make and model together ("SUBARU CROSSTREK SPORT"); the catalog splits it.
    var makeModel: String?
    /// The plate came from the QR, which needs no second look.
    var plateFromQR = false
    /// P.1: engine capacity in cm³, to narrow the modification.
    var engineCC: Int?
    /// P.3, when it names one of our fuel codes. Petrol leaves the grade (regular, premium, super) to the driver.
    var fuel: FuelType?
    var petrol = false
    /// E: VIN, 17 letters and digits.
    var vin: String?
    /// R: colour as printed in English ("Gray").
    var color: String?
    /// Every row and QR piece, upper-cased, for finding the brand and model in the catalog.
    var text: [String] = []

    var isEmpty: Bool {
        plate == nil && year == nil && make == nil && model == nil && makeModel == nil && engineCC == nil && fuel == nil && !petrol && vin == nil && color == nil
    }

    /// A later photo (the other side, or a sharper one) fills what is still missing and keeps what was found.
    func merged(with other: PassportScan) -> PassportScan {
        var out = self
        out.plate = plate ?? other.plate
        out.year = year ?? other.year
        out.make = make ?? other.make
        out.model = model ?? other.model
        out.makeModel = makeModel ?? other.makeModel
        out.plateFromQR = plate != nil ? plateFromQR : other.plateFromQR
        out.engineCC = engineCC ?? other.engineCC
        out.fuel = fuel ?? other.fuel
        out.petrol = petrol || other.petrol
        out.vin = vin ?? other.vin
        out.color = color ?? other.color
        out.text = text + other.text
        return out
    }
}

/// Apple Vision text and QR recognition of one photo, on the device.
enum PassportReader {
    private struct Line {
        let text: String
        let box: CGRect
    }

    /// A photo from the library: the whole picture is read.
    static func read(_ image: UIImage) async throws -> PassportScan {
        guard let cgImage = image.cgImage else { return PassportScan() }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return try await Task.detached(priority: .userInitiated) {
            try PassportReader.recognize(VNImageRequestHandler(cgImage: cgImage, orientation: orientation), region: nil)
        }.value
    }

    /// One camera frame, only inside the card frame drawn on screen (`region`, Vision's normalised coordinates).
    static func read(frame: CVPixelBuffer, orientation: CGImagePropertyOrientation, region: CGRect?) throws -> PassportScan {
        try recognize(VNImageRequestHandler(cvPixelBuffer: frame, orientation: orientation), region: region)
    }

    private static func recognize(_ handler: VNImageRequestHandler, region: CGRect?) throws -> PassportScan {
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        // Vision has no Georgian; every field we need is printed in Latin letters and digits.
        text.recognitionLanguages = ["en-US"]
        text.usesLanguageCorrection = false
        let qr = VNDetectBarcodesRequest()
        qr.symbologies = [.qr]
        if let region {
            text.regionOfInterest = region
            qr.regionOfInterest = region
        }
        try handler.perform([text, qr])
        let observations = text.results ?? []
        let lines = observations.compactMap { item -> Line? in
            guard let best = item.topCandidates(1).first else { return nil }
            return Line(text: best.string, box: item.boundingBox)
        }
        // Vision's second and third guesses too: the VIN is often right in one of them.
        let pieces = observations.flatMap { $0.topCandidates(3).map(\.string) }
        return PassportParser.parse(rows: rows(lines), codes: (qr.results ?? []).compactMap(\.payloadStringValue), pieces: pieces)
    }

    /// Joins the pieces Vision found into printed rows, top to bottom and left to right, so a label ("D.1") and
    /// its value ("SUBARU") end up on one line.
    private static func rows(_ lines: [Line]) -> [String] {
        var groups: [[Line]] = []
        for line in lines.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let first = groups.last?.first,
               abs(first.box.midY - line.box.midY) < max(first.box.height, line.box.height) * 0.6 {
                groups[groups.count - 1].append(line)
            } else {
                groups.append([line])
            }
        }
        return groups.map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ") }
    }
}

/// Finds the tech passport fields in recognised rows. Pure, so it can be checked without a camera.
enum PassportParser {
    static func parse(rows: [String], codes: [String] = [], pieces: [String] = []) -> PassportScan {
        let upper = rows.map { $0.uppercased() }
        var scan = PassportScan()
        // The QR reads "KX074XK/AJA8980191/SUBARU CROSSTREK SPORT": plate, certificate number (not used), make and model.
        for code in codes {
            let parts = code.uppercased().split(separator: "/", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard parts.count >= 3, let plate = plate(parts[0]) else { continue }
            scan.plate = plate
            scan.plateFromQR = true
            let rest = parts[2...].joined(separator: " ")
            scan.makeModel = clean(rest)
            break
        }
        scan.text = codes.map { $0.uppercased() } + upper
        if scan.plate == nil { scan.plate = upper.lazy.compactMap(plate).first }
        scan.vin = VinCode.find(in: codes + pieces.map { $0.uppercased() } + upper)
        scan.make = upper.lazy.compactMap { value(after: #"D\s?[.,]?\s?[1lI|]"#, in: $0) }.first.flatMap(clean)
        scan.model = upper.lazy.compactMap { value(after: #"D\s?[.,]?\s?3"#, in: $0) }.first.flatMap(clean)
        scan.engineCC = upper.lazy.compactMap { value(after: #"P\s?[.,]?\s?[1lI|]"#, in: $0) }.first
            .flatMap { first(#"^\d{3,5}"#, in: $0) }.flatMap { Int($0) }
        scan.year = year(upper)
        let all = upper.joined(separator: " ")
        (scan.fuel, scan.petrol) = fuel(all)
        scan.color = color(all)
        return scan
    }

    private static func plate(_ row: String) -> String? {
        guard let raw = first(#"(?<![A-Z0-9])[A-Z]{2}[\s-]?[0-9OI]{3}[\s-]?[A-Z]{2}(?![A-Z0-9])"#, in: row) else { return nil }
        let compact = raw.filter { $0.isLetter || $0.isNumber }
        // OCR may read a 0 as O or a 1 as I in the digit slots.
        let chars = Array(compact)
        let digits = String(chars[2...4]).replacingOccurrences(of: "O", with: "0").replacingOccurrences(of: "I", with: "1")
        let plate = String(chars[0...1]) + digits + String(chars[5...6])
        return PlateInput.valid(plate) ? plate : nil
    }

    /// B is on the front side. Without the label, a lone year counts only on the front (it says "manufacture"),
    /// so an engine of 2000 cm³ on the back is never taken for a year.
    private static func year(_ rows: [String]) -> Int? {
        let now = Calendar.current.component(.year, from: Date())
        let valid = { (raw: String) -> Int? in Int(raw).flatMap { (1950...now + 1).contains($0) ? $0 : nil } }
        if let labeled = rows.lazy.compactMap({ value(after: "B", in: $0) }).compactMap({ first(#"^(19|20)\d{2}(?!\d)"#, in: $0) }).compactMap(valid).first {
            return labeled
        }
        guard rows.contains(where: { $0.contains("MANUFACTURE") }) else { return nil }
        return rows.lazy.compactMap { first(#"(?<![\d/.])(19|20)\d{2}(?![\d/.])"#, in: $0) }.compactMap(valid).first
    }

    private static func fuel(_ text: String) -> (FuelType?, Bool) {
        let has = { (words: String) in text.range(of: #"\b(\#(words))\b"#, options: .regularExpression) != nil }
        let petrol = has("GASOLINE|PETROL|BENZINE")
        if has("HYBRID") || (petrol && has("ELECTRIC")) { return (nil, false) }
        if petrol { return (has("GAS|CNG|LPG|METHANE|PROPANE") ? FuelType.gasPetrol : nil, true) }
        if has("DIESEL") { return (.diesel, false) }
        if has("ELECTRIC|ELECTRICITY") { return (.electric, false) }
        if has("CNG|METHANE") { return (.cng, false) }
        if has("LPG|PROPANE") { return (.lpg, false) }
        if has("HYDROGEN") { return (.hydrogen, false) }
        return (nil, false)
    }

    private static let colors = "WHITE|BLACK|GRAY|GREY|SILVER|BLUE|RED|GREEN|YELLOW|BROWN|BEIGE|ORANGE|GOLD|GOLDEN|VIOLET|PURPLE|PINK|BORDEAUX|BURGUNDY|CHERRY|BRONZE|TURQUOISE|CREAM|MULTICOLOR"

    private static func color(_ text: String) -> String? {
        guard let raw = first(#"\b((DARK|LIGHT)\s+)?(\#(colors))\b"#, in: text) else { return nil }
        return raw.split(separator: " ").map { String($0.prefix(1)) + $0.dropFirst().lowercased() }.joined(separator: " ")
    }

    /// The text after a field label at the start of a word ("D.1 SUBARU" → "SUBARU").
    private static func value(after label: String, in row: String) -> String? {
        guard let range = row.range(of: #"(?:^|\s)\#(label)\s+(\S.*)$"#, options: .regularExpression) else { return nil }
        let match = String(row[range])
        guard let labelEnd = match.range(of: #"^\s*\#(label)\s+"#, options: .regularExpression) else { return nil }
        let rest = match[labelEnd.upperBound...].trimmingCharacters(in: .whitespaces)
        return rest.isEmpty ? nil : rest
    }

    /// A make or model as printed, without the Georgian half or OCR noise ("CROSSTREK SPORT").
    private static func clean(_ raw: String) -> String? {
        let latin = raw.split(whereSeparator: { $0 == "\\" || $0 == "/" }).last.map { String($0) } ?? raw
        let kept = latin.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == " " || $0 == "-") }
        let out = kept.split(separator: " ").joined(separator: " ")
        return out.count >= 2 ? out : nil
    }

    private static func first(_ pattern: String, in text: String) -> String? {
        text.range(of: pattern, options: .regularExpression).map { String(text[$0]) }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
