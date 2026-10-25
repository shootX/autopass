import MapKit
import SwiftUI
import UIKit

struct BranchesView: View {
    @Environment(AppModel.self) private var app
    @State private var query = ""
    @State private var error = ""
    @State private var showList = false
    @State private var picked: Int?
    @State private var camera: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 41.7151, longitude: 44.8271),
        span: MKCoordinateSpan(latitudeDelta: 0.45, longitudeDelta: 0.45)
    ))

    private var shown: [Branch] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).localizedLowercase
        guard !needle.isEmpty else { return app.branches }
        return app.branches.filter {
            $0.name.localizedLowercase.contains(needle) || $0.address.localizedLowercase.contains(needle)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if showList {
                    list
                } else {
                    map
                }
            }
            .background(Theme.foam)
            .toolbar(.hidden, for: .navigationBar)
            .task { error = await app.loadBranches() ?? "" }
            .onChange(of: app.branches.count) { _, _ in focus() }
            .navigationDestination(item: $picked) { id in
                if let branch = app.branches.first(where: { $0.id == id }) {
                    BranchDetail(branch: branch)
                }
            }
        }
    }

    private var map: some View {
        ZStack(alignment: .top) {
            Map(position: $camera, selection: $picked) {
                ForEach(shown.filter(\.hasPoint)) { branch in
                    Marker(branch.name, coordinate: branch.coordinate)
                        .tint(Theme.navy)
                        .tag(branch.id)
                }
            }
            .ignoresSafeArea(edges: .top)
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Theme.muted)
                        TextField(app.text(.search), text: $query)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 52)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: Theme.ink.opacity(0.12), radius: 12, y: 6)
                    modeSwitch
                }
                if !error.isEmpty { Note(text: error, bad: true) }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
    }

    private var list: some View {
        Screen {
            Text(app.text(.branches))
                .appFont(size: 30, weight: .heavy)
                .foregroundStyle(Theme.ink)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField(app.text(.search), text: $query)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Theme.field)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            modeSwitch
            if !error.isEmpty { Note(text: error, bad: true) }
            if shown.isEmpty, error.isEmpty { Note(text: app.text(.empty)) }
            ForEach(shown) { branch in
                NavigationLink {
                    BranchDetail(branch: branch)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(branch.name)
                                .appFont(size: 16, weight: .heavy)
                                .foregroundStyle(Theme.ink)
                            if !branch.address.isEmpty {
                                Text(branch.address)
                                    .appFont(size: 13, weight: .semibold)
                                    .foregroundStyle(Theme.muted)
                            }
                            if !branch.hours.isEmpty {
                                Text(branch.hours)
                                    .appFont(size: 13, weight: .heavy)
                                    .foregroundStyle(Theme.ink)
                                    .padding(.horizontal, 10)
                                    .frame(height: 26)
                                    .background(branch.hours == "24/7" ? Theme.sageTint : Theme.field)
                                    .clipShape(Capsule())
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var modeSwitch: some View {
        HStack(spacing: 0) {
            modeButton(app.text(.branches), on: !showList) { showList = false }
            modeButton(app.text(.list), on: showList) { showList = true }
        }
        .padding(4)
        .frame(maxWidth: showList ? .infinity : 168)
        .frame(height: 44)
        .background(showList ? Theme.field : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: showList ? .clear : Theme.ink.opacity(0.12), radius: 10, y: 4)
    }

    private func modeButton(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .appFont(size: 14, weight: .bold)
                .foregroundStyle(on ? Color.white : Theme.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(on ? Theme.ink : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 11))
        }
        .buttonStyle(.plain)
    }

    private func focus() {
        guard let branch = app.branches.first(where: \.hasPoint) else { return }
        camera = .region(MKCoordinateRegion(
            center: branch.coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.25, longitudeDelta: 0.25)
        ))
    }
}

private struct MapLink: Identifiable {
    let id: String
    let title: String
    let url: URL
}

struct BranchDetail: View {
    @Environment(AppModel.self) private var app
    let branch: Branch
    @State private var mapChoices = false
    @State private var mapOptions: [MapLink] = []

    var body: some View {
        Screen {
            Text(branch.name).appFont(size: 28, weight: .heavy).foregroundStyle(Theme.ink)
            if !branch.address.isEmpty { Text(branch.address).foregroundStyle(Theme.muted) }
            if !branch.hours.isEmpty {
                Text(branch.hours)
                    .appFont(size: 13, weight: .heavy)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(branch.hours == "24/7" ? Theme.sageTint : Theme.field)
                    .clipShape(Capsule())
            }
            if !branch.services.isEmpty {
                Text(branch.services.map(\.name).joined(separator: ", "))
                    .foregroundStyle(Theme.ink)
            }
            if branch.hasPoint {
                Button(app.text(.openMaps)) { openMaps() }
                    .buttonStyle(.plain)
                    .appFont(size: 16, weight: .bold)
                    .foregroundStyle(Theme.navy)
            }
            if let url = callURL {
                Link(app.text(.call), destination: url)
                    .appFont(size: 16, weight: .bold)
            }
        }
        .navigationTitle(branch.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .confirmationDialog(app.text(.chooseMap), isPresented: $mapChoices, titleVisibility: .visible) {
            ForEach(mapOptions) { option in
                Button(option.title) { UIApplication.shared.open(option.url) }
            }
            Button(app.text(.cancel), role: .cancel) {}
        }
    }

    private var callURL: URL? {
        let digits = branch.phone.filter { $0.isNumber || $0 == "+" }
        guard digits.count >= 9 else { return nil }
        return URL(string: "tel:\(digits)")
    }

    private func openMaps() {
        let lat = branch.coordinate.latitude
        let lng = branch.coordinate.longitude
        // Offer every installed map app; Apple Maps is always there, so checking it first hid Google Maps and Waze.
        var options = otherMaps(lat: lat, lng: lng)
        if let apple = URL(string: "maps://?daddr=\(lat),\(lng)"), UIApplication.shared.canOpenURL(apple) {
            options.removeAll { $0.id == "web" }
            options.insert(MapLink(id: "apple", title: "Apple Maps", url: apple), at: 0)
        }
        if options.count == 1, let only = options.first {
            UIApplication.shared.open(only.url)
            return
        }
        mapOptions = options
        mapChoices = !options.isEmpty
    }

    private func otherMaps(lat: Double, lng: Double) -> [MapLink] {
        var items: [MapLink] = []
        func add(_ id: String, _ title: String, _ raw: String) {
            guard let url = URL(string: raw), UIApplication.shared.canOpenURL(url) else { return }
            items.append(MapLink(id: id, title: title, url: url))
        }
        add("google", "Google Maps", "comgooglemaps://?daddr=\(lat),\(lng)&directionsmode=driving")
        add("waze", "Waze", "waze://?ll=\(lat),\(lng)&navigate=yes")
        add("yandex", "Yandex Maps", "yandexmaps://maps.yandex.ru/?rtext=~\(lat),\(lng)")
        if items.isEmpty, let web = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lng)") {
            items.append(MapLink(id: "web", title: "Google Maps", url: web))
        }
        return items
    }
}
