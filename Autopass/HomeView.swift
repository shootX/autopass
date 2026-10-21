import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""
    @State private var carIndex = 0

    private var car: Car? {
        guard app.cars.indices.contains(carIndex) else { return app.cars.first }
        return app.cars[carIndex]
    }

    private var pass: WashPass? {
        guard let plate = car?.plate, !plate.isEmpty else { return nil }
        return app.passes.first { $0.plate == plate }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hello
                    if !error.isEmpty { Note(text: error, bad: true).padding(.top, 12) }
                    if let car {
                        carHeader(car)
                        hero
                    }
                    carTiles
                        .padding(.top, car == nil ? 22 : 8)
                    packageBlock
                        .padding(.top, 12)
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, Theme.Space.s8)
            }
            .background(Theme.foam)
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { error = await app.loadHome() ?? "" }
            .task { error = await app.loadHome() ?? "" }
        }
    }

    private var hello: some View {
        HStack(spacing: 12) {
            Button { app.tab = 4 } label: {
                Text(personInitials(app.user?.name ?? "", app.user?.surname ?? "", app.user?.phone ?? ""))
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.navy)
                    .frame(width: 46, height: 46)
                    .background(Theme.sageTint)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.greeting(app.lang, Calendar.current.component(.hour, from: Date())))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                Text(app.user?.displayName ?? "")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            }
            Spacer()
            NavigationLink { PointsView() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("\(app.user?.spendable ?? 0)")
                        .font(.system(size: 15, weight: .heavy))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(Theme.sageTint)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func carHeader(_ car: Car) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            let title = [car.brand, car.model].filter { !$0.isEmpty }.joined(separator: " ")
            HStack(spacing: 8) {
                Text(title.isEmpty ? car.plate : title)
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                if !title.isEmpty, !car.plate.isEmpty { PlateView(plate: car.plate) }
            }
            .padding(.top, 18)
            if pass != nil {
                Text(app.text(.activePackage))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private var hero: some View {
        AsyncImage(url: Theme.sedan) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 150)
        .padding(.top, 4)
    }

    private var carTiles: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(app.cars.enumerated()), id: \.element.id) { index, item in
                    let on = item.id == car?.id
                    Button { carIndex = index } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "car.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(on ? Color.white : Theme.ink)
                                .frame(width: 38, height: 38)
                                .background(on ? Theme.ink : Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            Text(item.model.isEmpty ? item.plate : item.model)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 70)
                        .background(on ? Theme.sageTint : Theme.field)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                }
                NavigationLink { CarsView() } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                        Text(app.text(.add))
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(width: 84, height: 70)
                    .background(Theme.field)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var packageBlock: some View {
        if let pass {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(app.text(.washesLeft))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.panelMuted)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("\(pass.left)")
                            .font(.system(size: 30, weight: .heavy))
                        Text(" / \(pass.total)")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Color(red: 125 / 255, green: 135 / 255, blue: 127 / 255))
                    }
                    .foregroundStyle(.white)
                    marks(washMarks(total: pass.total, left: pass.left), off: Color(red: 52 / 255, green: 65 / 255, blue: 58 / 255))
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
                .background(Theme.ink)
                .clipShape(RoundedRectangle(cornerRadius: 20))

                VStack(alignment: .leading, spacing: 4) {
                    Text(app.text(.packageEnds))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(daysUntil(pass.end) ?? 0)")
                            .font(.system(size: 30, weight: .heavy))
                        Text(app.text(.days))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
                    .foregroundStyle(Theme.ink)
                    if !pass.end.isEmpty {
                        Text(dayLabel(pass.end))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
                .background(Theme.field)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "clock")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 32, height: 32)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .padding(12)
                }
            }
        } else {
            NavigationLink { PackagesView() } label: {
                Text(app.text(.pickPackage))
                    .font(.system(size: 17, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .foregroundStyle(.white)
                    .background(Theme.navy)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
        }
    }

    private func marks(_ values: [Bool], off: Color) -> some View {
        HStack(spacing: 4) {
            ForEach(values.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(values[index] ? Color.white : off)
                    .frame(height: 8)
            }
        }
        .padding(.top, 8)
    }
}
