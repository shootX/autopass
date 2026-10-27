import SwiftUI
import UIKit

struct CarsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var error = ""
    @State private var removing: Int?
    @State private var adding = false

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
                // The company removes its own cars; the backend refuses it from the driver.
                if car.companyCar == nil {
                    Menu {
                        Button(app.text(.remove), role: .destructive) { removing = car.id }
                    } label: {
                        Image(systemName: "ellipsis")
                            .appFont(size: 17, weight: .semibold)
                            .foregroundStyle(Theme.muted)
                            .frame(width: 32, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(app.text(.remove))
                }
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
        let active = app.bestPass(plate: car.plate).map { !PackagePlan.ended($0.end) && $0.left > 0 } ?? false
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
    /// What geoapi.ge says about the body in the picked year: one type is set on its own; several may be picked
    /// from now or later (the car waits for it); none leaves it to be confirmed later. Nil until loaded.
    @State private var bodyOptions: BodyOptions?
    @State private var bodyLoading = false
    @State private var bodyLoadID = 0
    @State private var bodyType: String?
    /// After a year pick the next step opens once both the year sheet is gone and the body types are in.
    @State private var yearSheetClosing = false
    @State private var fuel: FuelType?
    @State private var step: PickStep?
    /// The step to open once the current sheet has gone, so each pick leads straight to the next one.
    @State private var pending: PickStep?
    @State private var rows: [CatalogRow] = []
    @State private var rowsError = ""
    @State private var rowsLoading = false
    @State private var loadID = 0
    @State private var error = ""
    @State private var busy = false

    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: Theme.Space.s4) {
                Text(app.text(.addCar))
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                Text(Words(lang: app.lang).plateHint)
                    .textSecondary()
                    .foregroundStyle(Theme.ink2)
            }
            PlateField(text: $plate, label: app.text(.plate))
                .padding(.vertical, Theme.Space.s8)
            pick(.brand, value: brand?.name)
            pick(.model, value: model?.name)
            pick(.year, value: year?.name)
            // Brand, model and year decide the body type; it is picked only when that year has several.
            if shows(.body) {
                pick(.body, value: bodyType.map { BodyLabel.title($0, app.lang) })
                Text(bodyOptions?.incomplete == true ? Words(lang: app.lang).bodyIncomplete : Words(lang: app.lang).bodyLater)
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            } else if bodyLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if bodyOptions?.status == .confirmed, let only = bodyOptions?.types.first {
                bodyRow(only)
            } else if bodyOptions?.status == .unknown {
                Note(text: Words(lang: app.lang).bodyUnknownOnAdd)
            }
            pick(.fuel, value: fuel?.title(Words(lang: app.lang)))
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: app.text(.save), loading: busy, action: save)
                .padding(.top, Theme.Space.s8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: plate) { _, value in
            let next = PlateInput.formatted(PlateInput.normalize(value))
            if next != value { plate = next }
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

    private func title(_ step: PickStep) -> String {
        let w = Words(lang: app.lang)
        switch step {
        case .brand: return app.text(.brand)
        case .model: return app.text(.model)
        case .year: return app.text(.year)
        case .body: return w.bodyType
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

    /// The only body type the model had in that year: shown, not picked.
    private func bodyRow(_ code: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(Words(lang: app.lang).bodyType).textBadge().foregroundStyle(Theme.muted)
            Text(BodyLabel.title(code, app.lang))
                .foregroundStyle(Theme.ink)
                .fieldStyle()
        }
        .accessibilityElement(children: .combine)
    }

    private func canOpen(_ step: PickStep) -> Bool {
        switch step {
        case .brand: return true
        case .model: return brand != nil
        case .year: return model != nil
        case .body: return shows(.body)
        case .fuel: return true
        }
    }

    /// Every shown step but the body type must be picked. The body type shows only when the year has several,
    /// and a car saved without it waits for the driver's pick (no package or QR until then).
    private func shows(_ step: PickStep) -> Bool {
        switch step {
        case .brand, .model, .year, .fuel: return true
        case .body: return bodyOptions?.status == .choose && bodyOptions?.types.isEmpty == false
        }
    }

    private func following(_ step: PickStep) -> PickStep? {
        let order = PickStep.allCases
        guard let index = order.firstIndex(of: step) else { return nil }
        return order.dropFirst(index + 1).first(where: shows)
    }

    private func openPending() {
        if yearSheetClosing {
            yearSheetClosing = false
            if !bodyLoading { openAfterYear() }
            return
        }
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
            } catch {
                guard token == loadID else { return }
                rowsError = app.describe(error)
            }
            if token == loadID { rowsLoading = false }
        }
    }

    /// The body types of the picked year; then the next step, which is the body type when there are several.
    private func loadBodyTypes() {
        guard let brand, let model, let year else { return }
        bodyLoading = true
        bodyLoadID += 1
        let token = bodyLoadID
        Task {
            do {
                let options = try await CarCatalog.bodyTypes(brand: brand, model: model, year: year.id)
                guard token == bodyLoadID else { return }
                bodyOptions = options
            } catch {
                guard token == bodyLoadID else { return }
                // Without the list the server still sets the type when there is only one; otherwise the car waits.
                bodyOptions = BodyOptions(status: .unknown, types: [])
            }
            bodyLoading = false
            if !yearSheetClosing { openAfterYear() }
        }
    }

    /// The body type when the year has several, else the next step still to pick.
    private func openAfterYear() {
        guard step == nil, let next = following(.year), value(next) == nil else { return }
        open(next)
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
        case .body:
            return (bodyOptions?.types ?? []).enumerated().map { index, key in
                CatalogRow(id: index, name: BodyLabel.title(key, app.lang), source: key)
            }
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
            clearBody()
        case .model:
            model = row
            year = nil
            clearBody()
        case .year:
            year = row
            clearBody()
            error = ""
            // The next step waits for the body types: they decide whether a body type step comes first.
            pending = nil
            yearSheetClosing = true
            self.step = nil
            loadBodyTypes()
            return
        case .body:
            bodyType = row.source
        case .fuel:
            fuel = FuelType(rawValue: row.source)
        }
        error = ""
        pending = following(step)
        self.step = nil
    }

    private func clearBody() {
        // A late answer for the old year is dropped.
        bodyLoadID += 1
        bodyOptions = nil
        bodyType = nil
        bodyLoading = false
    }

    private func value(_ step: PickStep) -> CatalogRow? {
        switch step {
        case .brand: return brand
        case .model: return model
        case .year: return year
        case .body: return bodyType.map { CatalogRow(id: 0, name: $0, source: $0) }
        case .fuel: return fuel.map { CatalogRow(id: 0, name: $0.rawValue, source: $0.rawValue) }
        }
    }

    private func save() {
        let normalized = PlateInput.normalize(plate)
        guard PlateInput.valid(normalized) else { error = app.text(.invalidPlate); return }
        if let missing = PickStep.allCases.first(where: { $0 != .body && shows($0) && value($0) == nil }) {
            error = "\(app.text(.choose)): \(title(missing))"
            open(missing)
            return
        }
        guard let brand, let model, !bodyLoading else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.addCar(plate: normalized, brand: brand, model: model, year: year?.id,
                                     carType: shows(.body) ? bodyType : nil, fuel: fuel)
                dismiss()
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

private enum PickStep: String, Identifiable, CaseIterable {
    case brand, model, year, body, fuel

    var id: String { rawValue }
}

/// The big Georgian plate the user types the number into.
private struct PlateField: View {
    @Binding var text: String
    let label: String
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
            PlateTextField(text: $text, focused: $focused, label: label)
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

private struct CatalogSheet: View {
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
                if !loading && error.isEmpty && filtered.isEmpty { Note(text: empty) }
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
