import SwiftUI

extension Words {
    var checkScan: String { pick("გადაამოწმე ამოკითხული", "Check what was read", "Проверьте прочитанное") }
    var checkScanHint: String {
        pick("ყველა ველი შეგიძლია გაასწორო. შენახვამდე ფორმას კიდევ ნახავ.", "You can fix any field. You'll see the form again before saving.",
             "Любое поле можно исправить. Перед сохранением вы ещё увидите форму.")
    }
    var inCatalog: String { pick("კატალოგში", "In the catalog", "В каталоге") }
    var notInCatalog: String { pick("კატალოგში ვერ ვიპოვე, ფორმაში აირჩევ", "Not found in the catalog, pick it in the form", "Не найдено в каталоге, выберите в форме") }
    var vinChecked: String { pick("VIN შემოწმებულია", "VIN checked", "VIN проверен") }
    var vinCompare: String { pick("შეადარე ბარათს", "Compare with the card", "Сверьте с карточкой") }
    var vinLength: String { pick("VIN 17 სიმბოლოა", "A VIN has 17 characters", "VIN — 17 символов") }
    var scanFront: String { pick("წინა მხარის სკანირება (წელი)", "Scan the front (year)", "Сканировать лицевую сторону (год)") }
    var scanAgain: String { pick("თავიდან სკანირება", "Scan again", "Сканировать заново") }
    var continueTitle: String { pick("გაგრძელება", "Continue", "Продолжить") }
    var make: String { pick("მარკა", "Make", "Марка") }
}

/// The summary card after a scan: every field is a text field, the catalog match shows under the make and model,
/// and the VIN says whether its check digit passed.
struct PassportReviewView: View {
    let scan: PassportScan
    let onFront: () -> Void
    let onRescan: () -> Void
    let onDone: (PassportScan) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var plate = ""
    @State private var make = ""
    @State private var model = ""
    @State private var year = ""
    @State private var vin = ""
    @State private var color = ""
    @State private var match = ""
    @State private var matched = false
    @State private var brandFound = false
    @State private var pickingBrand = false
    @State private var brands: [CatalogRow] = []
    @State private var brandsLoading = false
    @State private var brandsError = ""

    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s14) {
                HStack(spacing: Theme.Space.s8) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.success).font(.system(size: 26))
                    Text(w.checkScan).textHero().foregroundStyle(Theme.ink)
                }
                Text(w.checkScanHint).textSecondary().foregroundStyle(Theme.ink2)
                VStack(alignment: .leading, spacing: Theme.Space.s14) {
                    field(app.text(.plate), text: $plate, caps: true, keyboard: .asciiCapable)
                    field(w.make, text: $make, caps: true)
                    field(app.text(.model), text: $model, caps: true)
                    if !match.isEmpty {
                        Label(match, systemImage: matched ? "checkmark.circle.fill" : "exclamationmark.circle")
                            .appFont(.footnote, weight: .semibold)
                            .foregroundStyle(matched ? Theme.success : Theme.muted)
                    }
                    // Unsure about the make: the driver picks it from the catalog list.
                    if !brandFound {
                        TextButton(title: w.pickBrand) { openBrands() }
                    }
                    field(app.text(.year), text: $year, caps: false, keyboard: .numberPad)
                    field(w.vin, text: $vin, caps: true, keyboard: .asciiCapable)
                    if !vin.isEmpty { vinState }
                    field(w.carColor, text: $color, caps: false)
                }
                .padding(Theme.Space.s14)
                .background(RoundedRectangle(cornerRadius: 18).fill(Theme.surface))
                PrimaryButton(title: w.continueTitle, action: done)
                if year.isEmpty {
                    GhostButton(title: w.scanFront) { dismiss(); onFront() }
                }
                TextButton(title: w.scanAgain) { dismiss(); onRescan() }
                    .frame(maxWidth: .infinity)
            }
            .padding(Theme.Space.s22)
        }
        .background(Theme.background)
        .onAppear(perform: fill)
        .sheet(isPresented: $pickingBrand) {
            CatalogSheet(title: w.make, rows: brands, loading: brandsLoading, error: brandsError,
                         search: app.text(.search), empty: app.text(.empty), close: app.text(.cancel)) { row in
                make = row.name.uppercased()
                pickingBrand = false
            }
        }
        .task(id: make + "|" + model) { await findInCatalog() }
        .onChange(of: plate) { _, value in
            let next = PlateInput.formatted(PlateInput.normalize(value))
            if next != value { plate = next }
        }
        .onChange(of: vin) { _, value in
            let next = String(value.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(17))
            if next != value { vin = next }
        }
        .onChange(of: year) { _, value in
            let next = String(value.filter(\.isNumber).prefix(4))
            if next != value { year = next }
        }
    }

    private var vinState: some View {
        let ok = VinCode.checkDigitOK(vin)
        let text = vin.count != 17 || !VinCode.valid(vin) ? w.vinLength : (ok ? w.vinChecked : w.vinCompare)
        return Label(text, systemImage: ok ? "checkmark.seal.fill" : "exclamationmark.circle")
            .appFont(.footnote, weight: .semibold)
            .foregroundStyle(ok ? Theme.success : (VinCode.valid(vin) ? Theme.muted : Theme.danger))
    }

    private func field(_ title: String, text: Binding<String>, caps: Bool, keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(title).textBadge().foregroundStyle(Theme.muted)
            TextField("", text: text, prompt: Text("—").foregroundStyle(Theme.placeholder))
                .textInputAutocapitalization(caps ? .characters : .sentences)
                .autocorrectionDisabled()
                .keyboardType(keyboard)
                .fieldStyle()
        }
    }

    /// Make and model as printed, else the QR's text split by the catalog brand.
    private func fill() {
        plate = scan.plate.map(PlateInput.formatted) ?? ""
        make = scan.make ?? ""
        model = scan.model ?? ""
        year = scan.year.map(String.init) ?? ""
        vin = scan.vin ?? ""
        color = scan.color ?? ""
        // The QR is exact: its "SUBARU CROSSTREK SPORT" wins over the printed text and is split by the catalog.
        if let both = scan.makeModel {
            make = both
            model = ""
        }
    }

    private func findInCatalog() async {
        // Typing settles first.
        try? await Task.sleep(nanoseconds: 400_000_000)
        guard !Task.isCancelled else { return }
        var probe = PassportScan()
        probe.make = make.isEmpty ? nil : make
        probe.model = model.isEmpty ? nil : model
        if model.isEmpty, !make.isEmpty { probe.makeModel = make }
        // No make read at all: look for a catalog make anywhere in the card's text.
        probe.text = make.isEmpty ? scan.text : []
        guard let pair = try? await PassportMatch.brandModel(for: probe), !Task.isCancelled else { return }
        let (brand, found) = pair
        if let brand, model.isEmpty, let rest = PassportMatch.remainder(of: make.uppercased(), after: brand.name) {
            // The QR's "SUBARU CROSSTREK SPORT" splits into its two fields.
            make = brand.name.uppercased()
            model = rest
        }
        if let brand, make.isEmpty {
            make = brand.name.uppercased()
            if model.isEmpty, let found { model = found.name.uppercased() }
        }
        brandFound = brand != nil
        matched = brand != nil && found != nil
        match = matched ? "\(w.inCatalog): \(brand?.name ?? "") \(found?.name ?? "")" : w.notInCatalog
    }

    private func openBrands() {
        pickingBrand = true
        guard brands.isEmpty else { return }
        brandsLoading = true
        brandsError = ""
        Task {
            do {
                brands = try await CarCatalog.brands()
            } catch {
                brandsError = app.describe(error)
            }
            brandsLoading = false
        }
    }

    private func done() {
        var out = scan
        out.plate = PlateInput.valid(PlateInput.normalize(plate)) ? PlateInput.normalize(plate) : nil
        out.make = make.isEmpty ? nil : make
        out.model = model.isEmpty ? nil : model
        out.makeModel = nil
        out.year = Int(year)
        out.vin = vin.isEmpty ? nil : vin
        out.color = color.trimmingCharacters(in: .whitespaces).isEmpty ? nil : color.trimmingCharacters(in: .whitespaces)
        dismiss()
        onDone(out)
    }
}
