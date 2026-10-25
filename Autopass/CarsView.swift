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
                AsyncImage(url: Theme.sedan) { phase in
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
        let state = active ? app.text(.activePackage) : w.noCarPackage
        guard let year = car.year else { return state }
        return "\(year) · \(state)"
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
    @State private var generation: CatalogRow?
    @State private var modification: CatalogRow?
    @State private var modificationOptional = false
    @State private var detailBody = ""
    @State private var photo: UIImage?
    @State private var step: PickStep?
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
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 160)
                    .background(Theme.neutralFill)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.photo))
                    .accessibilityLabel(brand.map { "\($0.name) \(model?.name ?? "")" } ?? app.text(.car))
            }
            pick(.brand, value: brand?.label)
            pick(.model, value: model?.label)
            pick(.year, value: year?.label)
            pick(.generation, value: generation?.label)
            pick(.modification, value: modification?.label)
            if !shownBody.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.s6) {
                    Text(app.text(.body)).textBadge().foregroundStyle(Theme.muted)
                    Text(BodyLabel.title(shownBody, app.lang)).appFont(.body, weight: .semibold)
                }
            }
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: app.text(.save), loading: busy, action: save)
                .padding(.top, Theme.Space.s8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: plate) { _, value in
            let next = PlateInput.normalize(value)
            if next != value { plate = next }
        }
        .sheet(item: $step) { current in
            CatalogSheet(
                title: app.text(current.key),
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

    private var shownBody: String {
        if !detailBody.isEmpty { return detailBody }
        return model?.bodyType ?? ""
    }

    private func pick(_ step: PickStep, value: String?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            Text(app.text(step.key)).textBadge().foregroundStyle(Theme.muted)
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
        switch step {
        case .brand: return true
        case .model: return brand != nil
        case .year: return model != nil
        case .generation: return model != nil && year != nil
        case .modification: return generation != nil && year != nil
        }
    }

    private func open(_ next: PickStep) {
        guard canOpen(next) else { return }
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
                if next == .modification && loaded.isEmpty { modificationOptional = true }
            } catch {
                guard token == loadID else { return }
                rowsError = app.text(.network)
            }
            if token == loadID { rowsLoading = false }
        }
    }

    private func fetch(_ step: PickStep) async throws -> [CatalogRow] {
        switch step {
        case .brand:
            return try await GeoCatalog.shared.brands()
        case .model:
            guard let brand else { return [] }
            return try await GeoCatalog.shared.models(brand: brand)
        case .year:
            guard let model else { return [] }
            return try await GeoCatalog.shared.years(modelID: model.id)
        case .generation:
            guard let model, let year else { return [] }
            return try await GeoCatalog.shared.generations(modelID: model.id, year: year.id)
        case .modification:
            guard let generation, let year else { return [] }
            return try await GeoCatalog.shared.modifications(generationID: generation.id, year: year.id)
        }
    }

    private func select(_ row: CatalogRow, step: PickStep) {
        switch step {
        case .brand:
            brand = row
            clear(from: .model)
        case .model:
            model = row
            clear(from: .year)
        case .year:
            year = row
            clear(from: .generation)
        case .generation:
            generation = row
            clear(from: .modification)
            Task { await noteIfNoModifications(row.id) }
        case .modification:
            modification = row
            Task { await loadSpec(row.id) }
        }
        self.step = nil
    }

    private func clear(from step: PickStep) {
        switch step {
        case .brand, .model:
            model = nil
            fallthrough
        case .year:
            year = nil
            fallthrough
        case .generation:
            generation = nil
            fallthrough
        case .modification:
            modification = nil
            modificationOptional = false
            detailBody = ""
            photo = nil
        }
    }

    private func noteIfNoModifications(_ generationID: String) async {
        guard let year else { return }
        guard let list = try? await GeoCatalog.shared.modifications(generationID: generationID, year: year.id) else { return }
        guard generation?.id == generationID else { return }
        if list.isEmpty { modificationOptional = true }
    }

    private func loadSpec(_ id: String) async {
        do {
            let spec = try await GeoCatalog.shared.spec(modificationID: id)
            guard modification?.id == id else { return }
            detailBody = spec.bodyType
            guard spec.photoMatches, let model, let generation else {
                photo = nil
                return
            }
            let data = try? await GeoCatalog.shared.photo(modelID: model.id, generationID: generation.id)
            guard modification?.id == id else { return }
            photo = data.flatMap(UIImage.init(data:))
        } catch {
            guard modification?.id == id else { return }
            self.error = app.text(.network)
        }
    }

    private func save() {
        let normalized = PlateInput.normalize(plate)
        guard PlateInput.valid(normalized) else { error = app.text(.invalidPlate); return }
        guard let brand, let model, let year, let parsedYear = Int(year.id) else {
            error = app.text(.choose)
            return
        }
        guard generation != nil, modification != nil || modificationOptional else {
            error = app.text(.choose)
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.addCar(
                    plate: normalized,
                    brand: brand.name,
                    model: model.name,
                    year: parsedYear
                )
                dismiss()
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}

/// The big Georgian plate the user types the number into.
private struct PlateField: View {
    @Binding var text: String
    let label: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 0) {
            Text("GE")
                .appFont(.headline, weight: .bold)
                .foregroundStyle(.white)
                .frame(width: 52)
                .frame(maxHeight: .infinity)
                .background(Theme.navy)
                .accessibilityHidden(true)
            TextField("AA000AA", text: $text)
                .appFont(size: 32, weight: .bold, relativeTo: .title)
                .tracking(3)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
                .focused($focused)
                .padding(.horizontal, Theme.Space.s12)
                .accessibilityLabel(label)
        }
        .frame(height: 64)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(focused ? Theme.navy : Theme.ink, lineWidth: 2.5))
        .frame(maxWidth: 280)
        .frame(maxWidth: .infinity)
    }
}

private enum PickStep: String, Identifiable {
    case brand, model, year, generation, modification

    var id: String { rawValue }

    var key: CopyKey {
        switch self {
        case .brand: return .brand
        case .model: return .model
        case .year: return .year
        case .generation: return .generation
        case .modification: return .modification
        }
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
            $0.label.localizedStandardContains(text) || $0.name.localizedStandardContains(text)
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
                        Text(row.label)
                            .appFont(.body, weight: .semibold)
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, Theme.Space.s8)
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
