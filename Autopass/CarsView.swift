import SwiftUI

struct CarsView: View {
    @Environment(AppModel.self) private var app
    @State private var plate = ""
    @State private var brand = ""
    @State private var model = ""
    @State private var year = ""
    @State private var error = ""
    @State private var busy = false

    var body: some View {
        Screen {
            if !error.isEmpty { Note(text: error, bad: true) }
            if app.cars.isEmpty { Note(text: app.text(.empty)) }
            ForEach(app.cars) { car in
                Card {
                    Text(car.plate).font(.system(size: 18, weight: .heavy))
                    Text(car.title).foregroundStyle(Theme.muted)
                    if let year = car.year { Text(String(year)).foregroundStyle(Theme.muted) }
                    Button(app.text(.remove)) { Task { await remove(car.id) } }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.danger)
                }
            }
            Text(app.text(.addCar)).font(.system(size: 18, weight: .heavy)).padding(.top, 8)
            Entry(title: app.text(.plate), text: $plate)
            Entry(title: app.text(.brand), text: $brand)
            Entry(title: app.text(.model), text: $model)
            Entry(title: app.text(.year), text: $year, kind: .number)
            PrimaryButton(title: app.text(.save), loading: busy, action: save)
        }
        .navigationTitle(app.text(.cars))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { error = await app.loadCars() ?? "" }
        .onChange(of: plate) { _, value in
            let next = PlateInput.normalize(value)
            if next != value { plate = next }
        }
    }

    private func save() {
        let normalized = PlateInput.normalize(plate)
        guard PlateInput.valid(normalized) else { error = app.text(.invalidPlate); return }
        guard !brand.trimmingCharacters(in: .whitespaces).isEmpty, !model.trimmingCharacters(in: .whitespaces).isEmpty else {
            error = app.text(.choose)
            return
        }
        let parsedYear = Int(year)
        if !year.isEmpty, parsedYear == nil { error = app.text(.year); return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.addCar(plate: normalized, brand: brand.trimmingCharacters(in: .whitespaces), model: model.trimmingCharacters(in: .whitespaces), year: parsedYear)
                plate = ""
                brand = ""
                model = ""
                year = ""
                error = ""
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    private func remove(_ id: Int) async {
        do { try await app.removeCar(id) } catch { self.error = app.describe(error) }
    }
}
