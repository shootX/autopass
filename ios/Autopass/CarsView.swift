import SwiftUI
import UIKit

struct CarsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var error = ""
    @State private var removing: Int?
    @State private var adding = false
    @State private var editing: Car?

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            Text(app.text(.cars))
                .textLargeTitle()
                .foregroundStyle(Theme.ink)
            if !error.isEmpty { Note(text: error, bad: true) }
            if app.cars.isEmpty {
                EmptyState(icon: "car", title: app.text(.noCars), actionTitle: app.text(.addCar)) { adding = true }
                    .padding(.top, Theme.Space.s28)
            } else {
                ForEach(app.cars) { car in
                    carCard(car)
                }
                GhostButton(title: app.text(.addCar)) { adding = true }
                    .padding(.top, Theme.Space.s8)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { adding = true } label: {
                    Text("+ \(app.text(.add))")
                        .textBodyStrong()
                        .foregroundStyle(Theme.navy)
                }
            }
        }
        .task { error = await app.loadCars() ?? "" }
        .navigationDestination(isPresented: $adding) { CarAddView() }
        .sheet(item: $editing) { car in CarEditSheet(car: car) }
        .confirmationDialog(
            app.text(.removeCarConfirm),
            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            titleVisibility: .visible
        ) {
            Button(app.text(.remove), role: .destructive) {
                if let id = removing { Task { await remove(id) } }
                removing = nil
            }
            Button(app.text(.cancel), role: .cancel) { removing = nil }
        }
    }

    private func carCard(_ car: Car) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s12) {
            if car.id == app.selectedCar?.id {
                AsyncImage(url: car.image ?? Theme.sedan) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit()
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 130)
                .accessibilityHidden(true)
            }
            HStack(alignment: .center, spacing: Theme.Space.s8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(carName(car))
                        .textHero()
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Text(carLine(car))
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: Theme.Space.s8)
                PlateView(plate: displayPlate(car.plate))
                Menu {
                    Button(w.editCar) { editing = car }
                    // The company removes its own cars; the backend refuses it from the driver.
                    if car.companyCar == nil {
                        Button(app.text(.remove), role: .destructive) { removing = car.id }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .appFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.muted)
                        .frame(width: 32, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(w.carActions)
            }
            if car.bodyStatus != .confirmed {
                CarBodyCard(car: car)
                    .padding(.trailing, Theme.Space.s10)
            }
        }
        .padding(.vertical, Theme.Space.s18)
        .padding(.leading, Theme.Space.s18)
        .padding(.trailing, Theme.Space.s8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func carName(_ car: Car) -> String {
        let name = [car.brand, car.model].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? displayPlate(car.plate) : name
    }

    private func carLine(_ car: Car) -> String {
        let active = app.bestPass(plate: car.plate).map { !$0.isOver && $0.hasWashes } ?? false
        let state = car.companyCar.map { w.companyCar($0.company) } ?? (active ? app.text(.activePackage) : w.noCarPackage)
        let body = car.carType.isEmpty ? "" : BodyLabel.title(car.carType, lang)
        let about = [car.year.map(String.init) ?? "", body, car.generation].filter { !$0.isEmpty }
        return (about + [state]).joined(separator: " · ")
    }

    private func remove(_ id: Int) async {
        do { try await app.removeCar(id) } catch { self.error = app.describe(error) }
    }
}

struct CarAddView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var plate = ""
    @State private var brand: CatalogRow?
    @State private var model: CatalogRow?
    @State private var year: CatalogRow?
    /// Picked from geoapi.ge's list for the year; it brings the photo, and with the modification the body type.
    @State private var generation: CatalogRow?
    @State private var modification: CatalogRow?
    @State private var fuel: FuelType?
    @State private var step: PickStep?
    /// The step to open once the current sheet has gone, so each pick leads straight to the next one.
    @State private var pending: PickStep?
    /// Generation/modification steps the catalog has nothing for; only those are not required.
    @State private var skipped: Set<PickStep> = []
    @State private var rows: [CatalogRow] = []
    @State private var rowsError = ""
    @State private var rowsLoading = false
    @State private var loadID = 0
    @State private var error = ""
    @State private var busy = false
    /// Read from the tech passport (E, R) or typed; both optional.
    @State private var vin = ""
    @State private var color = ""
    @State private var matching = false
    @State private var scanNote = ""
    /// Scan or type: chosen first, the form follows.
    @State private var mode = AddMode.choose
    @State private var camera = false
    /// What the scanner read, shown on the review card once the scanner has closed.
    @State private var caught: PassportScan?
    @State private var review: ScanReview?
    /// What the review card handed back, applied once the card has gone.
    @State private var reviewed: PassportScan?
    @State private var rescan = false

    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: Theme.Space.s4) {
                Text(app.text(.addCar))
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                Text(mode == .choose ? Words(lang: app.lang).scanPassportHint : Words(lang: app.lang).plateHint)
                    .textSecondary()
                    .foregroundStyle(Theme.ink2)
            }
            if mode == .choose {
                AddModeCards(onScan: openCamera, onManual: { mode = .manual })
            } else {
                form
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: plate) { _, value in
            let next = PlateInput.formatted(PlateInput.normalize(value))
            if next != value { plate = next }
        }
        .fullScreenCover(isPresented: $camera, onDismiss: showReview) {
            PassportScannerScreen { scan in caught = scan }
        }
        // The scan travels in the item itself: a sheet driven by a Bool can show the values from before the scan.
        .sheet(item: $review, onDismiss: reviewClosed) { item in
            PassportReviewView(scan: item.scan, onRescan: { rescan = true }, onDone: { scan in reviewed = scan })
        }
        .sheet(item: $step, onDismiss: openPending) { current in
            CatalogSheet(
                title: title(current),
                rows: rows,
                loading: rowsLoading,
                error: rowsError,
                search: app.text(.search),
                empty: app.text(.empty),
                close: app.text(.cancel)
            ) { row in
                select(row, step: current)
            }
        }
    }

    @ViewBuilder private var form: some View {
            if matching { ProgressView().frame(maxWidth: .infinity) }
            if !scanNote.isEmpty { Note(text: scanNote, tone: .info) }
            TextButton(title: mode == .scan ? Words(lang: app.lang).scanAgain : Words(lang: app.lang).scanPassport) { openCamera() }
                .disabled(matching)
            PlateField(text: $plate, label: app.text(.plate))
                .padding(.vertical, Theme.Space.s8)
            pick(.brand, value: brand?.name)
            pick(.model, value: model?.name)
            pick(.year, value: year?.name)
            // Only the geoapi.ge catalog has generations; a model from our own list stops at the year.
            if shows(.generation) { pick(.generation, value: generation?.name) }
            if shows(.modification) { pick(.modification, value: modification?.name) }
            // The photo comes on its own once the configuration is picked.
            if let photo = generation?.image, value(.modification) != nil || !shows(.modification) {
                AsyncImage(url: photo) { phase in
                    phase.image?.resizable().scaledToFit()
                }
                .frame(maxWidth: .infinity)
                .frame(height: 140)
                .accessibilityHidden(true)
            }
            pick(.fuel, value: fuel?.title(Words(lang: app.lang)))
            CarTextField(title: Words(lang: app.lang).vin, text: $vin, capitals: true)
            ColorField(title: Words(lang: app.lang).carColor, value: $color)
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: app.text(.save), loading: busy, action: save)
                // While the scan is matched to the catalog, a save would send the picks it is about to replace.
                .disabled(matching)
                .padding(.top, Theme.Space.s8)
    }

    private func openCamera() {
        camera = true
    }

    private func showReview() {
        guard let scan = caught else { return }
        caught = nil
        review = ScanReview(scan: scan)
    }

    /// Once the review card has gone: fill the form (and open the year list), or open the scanner again.
    private func reviewClosed() {
        if let scan = reviewed {
            reviewed = nil
            mode = .scan
            Task { await apply(scan) }
        } else if rescan {
            rescan = false
            openCamera()
        }
    }

    private func title(_ step: PickStep) -> String {
        let w = Words(lang: app.lang)
        switch step {
        case .brand: return app.text(.brand)
        case .model: return app.text(.model)
        case .year: return app.text(.year)
        case .generation: return w.generation
        case .modification: return w.modification
        case .fuel: return w.fuel
        }
    }

    private func pick(_ step: PickStep, value: String?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(title(step)).textBadge().foregroundStyle(Theme.muted)
            Button {
                open(step)
            } label: {
                HStack {
                    Text(value ?? app.text(.choose))
                        .foregroundStyle(value == nil ? Theme.muted : Theme.ink)
                        .lineLimit(1)
                    Spacer()
                    ChevronMark()
                }
                .fieldStyle()
            }
            .buttonStyle(.plain)
            .disabled(!canOpen(step))
            .opacity(canOpen(step) ? 1 : 0.45)
        }
    }

    private func canOpen(_ step: PickStep) -> Bool {
        // The scan's match would overwrite a pick made while it runs.
        guard !matching else { return false }
        switch step {
        case .brand: return true
        case .model: return brand != nil
        case .year: return model != nil
        case .generation: return year != nil
        case .modification: return generation != nil
        case .fuel: return true
        }
    }

    /// Every shown step must be picked. Generation and modification exist only in the geoapi.ge catalog, and a
    /// step whose list came back empty for that year is not asked.
    private func shows(_ step: PickStep) -> Bool {
        switch step {
        case .brand, .model, .year, .fuel: return true
        case .generation: return model?.source == "carapi" && !skipped.contains(.generation)
        case .modification: return shows(.generation) && !skipped.contains(.modification)
        }
    }

    private func following(_ step: PickStep) -> PickStep? {
        let order = PickStep.allCases
        guard let index = order.firstIndex(of: step) else { return nil }
        return order.dropFirst(index + 1).first(where: shows)
    }

    private func openPending() {
        guard let next = pending else { return }
        pending = nil
        open(next)
    }

    private func open(_ next: PickStep) {
        guard canOpen(next) else { return }
        // A pick needs no keyboard: close the plate keyboard before the list slides up.
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        step = next
        rows = []
        rowsError = ""
        rowsLoading = true
        loadID += 1
        let token = loadID
        Task {
            do {
                let loaded = try await fetch(next)
                guard token == loadID else { return }
                rows = loaded
                if loaded.isEmpty, next == .generation || next == .modification { skip(next) }
            } catch {
                guard token == loadID else { return }
                // The step stays required: the sheet shows the error and the driver tries again.
                rowsError = app.describe(error)
            }
            if token == loadID { rowsLoading = false }
        }
    }

    /// Nothing in the catalog for this car in that year: the step is not asked.
    private func skip(_ step: PickStep) {
        skipped.insert(step)
        if step == .generation { skipped.insert(.modification) }
        pending = following(step)
        self.step = nil
    }

    private func fetch(_ step: PickStep) async throws -> [CatalogRow] {
        switch step {
        case .brand:
            return try await CarCatalog.brands()
        case .model:
            guard let brand else { return [] }
            return try await CarCatalog.models(brand: brand)
        case .year:
            guard let brand, let model else { return [] }
            return try await CarCatalog.years(brand: brand, model: model)
        case .generation:
            guard let brand, let model, let year else { return [] }
            return try await CarCatalog.generations(brand: brand, model: model, year: year.id)
        case .modification:
            guard let model, let generation, let year else { return [] }
            return try await CarCatalog.modifications(model: model, generation: generation, year: year.id)
        case .fuel:
            let w = Words(lang: app.lang)
            return FuelType.allCases.enumerated().map { index, item in
                CatalogRow(id: index, name: item.title(w), source: item.rawValue, detail: item.isPetrol ? w.petrol : "")
            }
        }
    }

    private func select(_ row: CatalogRow, step: PickStep) {
        switch step {
        case .brand:
            brand = row
            model = nil
            year = nil
            clearTrim()
        case .model:
            model = row
            year = nil
            clearTrim()
        case .year:
            year = row
            clearTrim()
        case .generation:
            generation = row
            modification = nil
            skipped.remove(.modification)
        case .modification:
            modification = row
        case .fuel:
            fuel = FuelType(rawValue: row.source)
        }
        error = ""
        pending = following(step)
        self.step = nil
    }

    private func clearTrim() {
        generation = nil
        modification = nil
        skipped = []
    }

    private func value(_ step: PickStep) -> CatalogRow? {
        switch step {
        case .brand: return brand
        case .model: return model
        case .year: return year
        case .generation: return generation
        case .modification: return modification
        case .fuel: return fuel.map { CatalogRow(id: 0, name: $0.rawValue, source: $0.rawValue) }
        }
    }

    private func save() {
        let normalized = PlateInput.normalize(plate)
        guard PlateInput.valid(normalized) else { error = app.text(.invalidPlate); return }
        if let missing = PickStep.allCases.first(where: { shows($0) && value($0) == nil }) {
            error = "\(app.text(.choose)): \(title(missing))"
            open(missing)
            return
        }
        guard let brand, let model else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.addCar(plate: normalized, brand: brand, model: model, year: year?.id,
                                     generation: generation?.id, modification: modification?.id, fuel: fuel,
                                     vin: vin, color: color)
                dismiss()
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

extension CarAddView {
    /// Fills the form from the tech passport: plate and VIN, and the catalog make and model when the catalog has a
    /// clear match. The year and the rest are picked from the lists; the year list opens by itself.
    fileprivate func apply(_ scan: PassportScan) async {
        let w = Words(lang: app.lang)
        if let value = scan.plate { plate = PlateInput.formatted(value) }
        if let value = scan.vin { vin = value }
        error = ""
        scanNote = ""
        matching = true
        do {
            let (foundBrand, foundModel) = try await PassportMatch.brandModel(for: scan)
            // No make found: whatever the driver already picked stays.
            if let foundBrand {
                brand = foundBrand
                model = foundModel
                year = nil
                clearTrim()
            }
        } catch {
            self.error = app.describe(error)
        }
        matching = false
        var missing = PickStep.allCases.filter { shows($0) && value($0) == nil }.map { title($0) }
        if !PlateInput.valid(PlateInput.normalize(plate)) { missing.insert(app.text(.plate), at: 0) }
        scanNote = missing.isEmpty ? w.passportDone : w.passportCheck + " " + missing.joined(separator: ", ")
        if model != nil, year == nil { open(.year) }
    }
}

/// A plain optional text field of the car form (VIN, colour).
private struct CarTextField: View {
    let title: String
    @Binding var text: String
    let capitals: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(title).textBadge().foregroundStyle(Theme.muted)
            TextField("", text: $text, prompt: Text(Words(lang: app.lang).optional).foregroundStyle(Theme.placeholder))
                .textInputAutocapitalization(capitals ? .characters : .sentences)
                .autocorrectionDisabled()
                .fieldStyle()
                .onChange(of: text) { _, value in
                    guard capitals else { return }
                    // A VIN: 17 Latin letters and digits, upper-case.
                    let next = String(value.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(17))
                    if next != value { text = next }
                }
        }
    }
}

/// One scan on its way to the review card.
private struct ScanReview: Identifiable {
    let id = UUID()
    let scan: PassportScan
}

private enum AddMode {
    case choose, scan, manual
}

private enum PickStep: String, Identifiable, CaseIterable {
    case brand, model, year, generation, modification, fuel

    var id: String { rawValue }
}

/// Plate, fuel, VIN and colour of a saved car. A fleet car keeps the plate the company gave it.
private struct CarEditSheet: View {
    let car: Car
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var plate = ""
    @State private var fuel: FuelType?
    @State private var vin = ""
    @State private var color = ""
    @State private var busy = false
    @State private var error = ""

    private var w: Words { Words(lang: lang) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s16) {
                Text(w.editCar)
                    .textHero()
                    .foregroundStyle(Theme.ink)
                if car.companyCar == nil {
                    PlateField(text: $plate, label: app.text(.plate))
                } else {
                    PlateView(plate: displayPlate(car.plate))
                        .frame(maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: Theme.Space.s6) {
                    Text(w.fuel)
                        .textBadge()
                        .foregroundStyle(Theme.muted)
                    Picker(w.fuel, selection: $fuel) {
                        Text("—").tag(FuelType?.none)
                        ForEach(FuelType.allCases) { item in
                            Text(item.title(w)).tag(FuelType?.some(item))
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.navy)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fieldStyle()
                }
                CarTextField(title: w.vin, text: $vin, capitals: true)
                ColorField(title: w.carColor, value: $color)
                if !error.isEmpty { Note(text: error, bad: true) }
                PrimaryButton(title: app.text(.save), loading: busy, action: save)
                TextButton(title: app.text(.cancel)) { dismiss() }
                    .frame(maxWidth: .infinity)
            }
            .padding(Theme.Space.s22)
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            plate = car.plate
            fuel = car.fuel
            vin = car.vin
            color = car.color
        }
    }

    private func save() {
        let value = PlateInput.normalize(plate)
        guard car.companyCar != nil || PlateInput.valid(value) else {
            error = app.text(.invalidPlate)
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.editCar(car.id, plate: car.companyCar == nil ? value : car.plate, fuel: fuel, vin: vin, color: color)
                dismiss()
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

/// The big Georgian plate the user types the number into.
struct PlateField: View {
    @Binding var text: String
    let label: String
    /// Open the keyboard as soon as the field shows (the review card after a scan).
    var autoFocus = false
    @State private var focused = false

    var body: some View {
        HStack(spacing: 0) {
            Text("GE")
                .appFont(.headline, weight: .bold)
                .foregroundStyle(.white)
                .frame(width: 52)
                .frame(maxHeight: .infinity)
                .background(Theme.navy)
                .accessibilityHidden(true)
            PlateTextField(text: $text, focused: $focused, label: label, autoFocus: autoFocus)
                .padding(.horizontal, Theme.Space.s12)
        }
        .frame(height: 64)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(focused ? Theme.navy : Theme.ink, lineWidth: 2.5))
        .frame(maxWidth: 300)
        .frame(maxWidth: .infinity)
    }
}

struct CatalogSheet: View {
    let title: String
    let rows: [CatalogRow]
    let loading: Bool
    let error: String
    let search: String
    let empty: String
    let close: String
    let pick: (CatalogRow) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filtered: [CatalogRow] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return rows }
        return rows.filter {
            $0.name.localizedStandardContains(text)
        }
    }

    var body: some View {
        NavigationStack {
            Screen {
                TextField(search, text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .fieldStyle()
                if loading { ProgressView().frame(maxWidth: .infinity) }
                if !error.isEmpty { Note(text: error, bad: true) }
                if !loading && error.isEmpty && filtered.isEmpty {
                    EmptyState(icon: "magnifyingglass", title: empty)
                        .padding(.top, Theme.Space.s16)
                }
                ForEach(filtered) { row in
                    Button {
                        pick(row)
                    } label: {
                        HStack(spacing: Theme.Space.s12) {
                            if let image = row.image {
                                AsyncImage(url: image) { phase in
                                    phase.image?.resizable().scaledToFit()
                                }
                                .frame(width: 56, height: 40)
                                .accessibilityHidden(true)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.name)
                                    .appFont(.body, weight: .semibold)
                                    .foregroundStyle(Theme.ink)
                                if !row.detail.isEmpty {
                                    Text(row.detail)
                                        .textSecondary()
                                        .foregroundStyle(Theme.muted)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, Theme.Space.s8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(close) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
