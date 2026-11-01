import Foundation

/// Live camera frames vote on each field, so one misread frame never decides. A value is confirmed when two frames
/// read it the same; the QR (exact by nature), a photo from the library, and a VIN whose check digit passes need one.
struct PassportVotes {
    enum Field: String, CaseIterable {
        case plate, makeModel, make, model, vin, year, engine, fuel, color
    }

    private var counts: [Field: [String: Int]] = [:]
    private var petrol = 0
    /// Lines read so far (newest kept), so the catalog can still find the make in the text when no field label was read.
    private var text: [String] = []

    var isEmpty: Bool { counts.values.allSatisfy(\.isEmpty) }

    mutating func add(_ scan: PassportScan, sure: Bool = false) {
        let weight = sure ? 2 : 1
        func vote(_ field: Field, _ value: String?, weight: Int) {
            guard let value, !value.isEmpty else { return }
            counts[field, default: [:]][value, default: 0] += weight
        }
        vote(.plate, scan.plate, weight: scan.plateFromQR ? 2 : weight)
        vote(.makeModel, scan.makeModel, weight: 2)
        vote(.make, scan.make, weight: weight)
        vote(.model, scan.model, weight: weight)
        vote(.vin, scan.vin, weight: scan.vin.map(VinCode.checkDigitOK) == true ? 2 : weight)
        vote(.year, scan.year.map(String.init), weight: weight)
        vote(.engine, scan.engineCC.map(String.init), weight: weight)
        vote(.fuel, scan.fuel?.rawValue, weight: weight)
        vote(.color, scan.color, weight: weight)
        if scan.petrol { petrol += weight }
        for line in scan.text where !text.contains(line) { text.append(line) }
        if text.count > 120 { text.removeFirst(text.count - 120) }
    }

    /// The most read value of a field.
    func top(_ field: Field) -> String? {
        counts[field]?.max { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }?.key
    }

    func confirmed(_ field: Field) -> Bool {
        guard let value = top(field) else { return false }
        return (counts[field]?[value] ?? 0) >= 2
    }

    /// The back side is done once the plate, the make and model and the VIN are confirmed.
    var backDone: Bool {
        confirmed(.plate) && confirmed(.vin) && (confirmed(.makeModel) || confirmed(.make))
    }

    var frontDone: Bool { confirmed(.year) }

    /// The best reading so far, for the review card.
    var result: PassportScan {
        var scan = PassportScan()
        scan.plate = top(.plate)
        scan.plateFromQR = (counts[.plate]?[scan.plate ?? ""] ?? 0) >= 2
        scan.makeModel = top(.makeModel)
        scan.make = top(.make)
        scan.model = top(.model)
        scan.vin = top(.vin)
        scan.year = top(.year).flatMap { Int($0) }
        scan.engineCC = top(.engine).flatMap { Int($0) }
        scan.fuel = top(.fuel).flatMap(FuelType.init)
        scan.petrol = petrol > 0
        scan.color = top(.color)
        scan.text = text
        return scan
    }
}
