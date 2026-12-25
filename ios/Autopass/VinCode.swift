import Foundation

/// Reading a VIN off the scanner's text: 17 characters without I, O or Q, and the ISO 3779 check digit (position 9)
/// that North American VINs carry. Many cars in Georgia are US imports, so a passing check digit settles an OCR doubt;
/// a VIN without one (most European cars) is still offered, and the driver confirms it against the card.
enum VinCode {
    private static let weights = [8, 7, 6, 5, 4, 3, 2, 10, 0, 9, 8, 7, 6, 5, 4, 3, 2]
    private static let letters: [Character: Int] = [
        "A": 1, "B": 2, "C": 3, "D": 4, "E": 5, "F": 6, "G": 7, "H": 8,
        "J": 1, "K": 2, "L": 3, "M": 4, "N": 5, "P": 7, "R": 9,
        "S": 2, "T": 3, "U": 4, "V": 5, "W": 6, "X": 7, "Y": 8, "Z": 9,
    ]
    /// Characters OCR mixes up on this card's font.
    private static let lookalikes: [Character: [Character]] = [
        "5": ["S"], "S": ["5"], "8": ["B"], "B": ["8"], "2": ["Z"], "Z": ["2"],
        "6": ["G"], "G": ["6"], "0": ["D"], "D": ["0"], "1": ["L", "T"], "4": ["A"], "A": ["4"],
    ]

    /// 17 allowed characters, letters and digits mixed (a 17-letter word is not a VIN).
    static func valid(_ vin: String) -> Bool {
        vin.count == 17 && vin.range(of: #"^[A-HJ-NPR-Z0-9]{17}$"#, options: .regularExpression) != nil
            && vin.contains(where: \.isNumber) && vin.contains(where: \.isLetter)
    }

    /// Only North American VINs (first character 1–5) must carry the check digit. A European VIN passes it by chance
    /// about 1 time in 11, and then the look-alike repair below would rewrite a correct reading and call it checked.
    static func checkDigitOK(_ vin: String) -> Bool {
        guard valid(vin), let first = vin.first, "12345".contains(first) else { return false }
        var sum = 0
        for (index, char) in vin.enumerated() {
            guard let value = char.wholeNumberValue ?? letters[char] else { return false }
            sum += value * weights[index]
        }
        let check = sum % 11
        return Array(vin)[8] == (check == 10 ? "X" : Character(String(check)))
    }

    /// The most trustworthy VIN in the recognised text: one whose check digit passes first, else the first valid one.
    static func find(in pieces: [String]) -> String? {
        var fallback: String?
        for piece in pieces {
            for raw in candidates(piece) {
                guard let vin = repaired(raw) else { continue }
                if checkDigitOK(vin) { return vin }
                if fallback == nil { fallback = vin }
            }
        }
        return fallback
    }

    /// 17-character runs in a line: a whole word, two or three neighbouring words (Vision may split the VIN), or a word
    /// with the field label "E" stuck in front of it.
    private static func candidates(_ piece: String) -> [String] {
        let words = piece.uppercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        var out: [String] = []
        for index in words.indices {
            var joined = ""
            for word in words[index...].prefix(3) {
                joined += word
                if joined.count == 17 { out.append(joined) }
                if joined.count >= 17 { break }
            }
            if words[index].count == 18, words[index].hasPrefix("E") { out.append(String(words[index].dropFirst())) }
        }
        return out
    }

    /// I, O and Q never appear in a VIN: they are a misread 1 and 0. When the check digit fails, one look-alike swap
    /// that makes it pass is taken, but only if exactly one such swap exists.
    private static func repaired(_ raw: String) -> String? {
        let fixed = raw.replacingOccurrences(of: "O", with: "0").replacingOccurrences(of: "Q", with: "0").replacingOccurrences(of: "I", with: "1")
        guard valid(fixed) else { return nil }
        if checkDigitOK(fixed) { return fixed }
        var chars = Array(fixed)
        var passing: Set<String> = []
        for index in chars.indices {
            let original = chars[index]
            for swap in lookalikes[original] ?? [] {
                chars[index] = swap
                let next = String(chars)
                if checkDigitOK(next) { passing.insert(next) }
            }
            chars[index] = original
        }
        return passing.count == 1 ? passing.first : fixed
    }
}
