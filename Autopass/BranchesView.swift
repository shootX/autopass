import CoreLocation
import MapboxMaps
import SwiftUI
import UIKit

struct BranchesView: View {
    /// The Mapbox public token comes from Secrets.xcconfig (see Autopass.xcconfig); without it, the list only.
    static let hasMaps = (Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String)?.hasPrefix("pk.") == true

    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var query = ""
    @State private var error = ""
    @State private var showList = !BranchesView.hasMaps
    @State private var picked: Int?
    @State private var services: Set<String> = []
    // Tbilisi until the branches load, as on Android.
    @State private var viewport: Viewport = .camera(center: CLLocationCoordinate2D(latitude: 41.7151, longitude: 44.8271), zoom: 10)

    private var w: Words { Words(lang: lang) }

    private var shown: [Branch] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).localizedLowercase
        return app.branches.filter { branch in
            let names = Set(branch.services.map(\.name))
            guard services.isSubset(of: names) else { return false }
            guard !needle.isEmpty else { return true }
            return branch.name.localizedLowercase.contains(needle) || branch.address.localizedLowercase.contains(needle)
        }
    }

    /// Every service some branch offers, so the driver can look for one that does all they need.
    private var serviceNames: [String] {
        Array(Set(app.branches.flatMap { $0.services.map(\.name) }.filter { !$0.isEmpty })).sorted()
    }

    var body: some View {
        NavigationStack {
            Screen {
                Text(w.branchesTitle)
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                    .padding(.top, Theme.Space.s16)
                searchField
                if !serviceNames.isEmpty { serviceFilter }
                if BranchesView.hasMaps { modeSwitch }
                if !error.isEmpty { Note(text: error, bad: true) }
                if !showList { map }
                if shown.isEmpty, error.isEmpty {
                    Note(text: app.text(.empty))
                }
                ForEach(shown) { branch in
                    Button { picked = branch.id } label: { BranchRow(branch: branch) }
                        .buttonStyle(.plain)
                }
            }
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

    private var searchField: some View {
        HStack(spacing: Theme.Space.s10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.ink2)
                .accessibilityHidden(true)
            TextField(app.text(.search), text: $query)
                .appFont(.body)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, Theme.Space.s16)
        .frame(minHeight: Theme.Space.button)
        .background(Theme.fieldFill, in: RoundedRectangle(cornerRadius: Theme.Radius.field))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.field).strokeBorder(Theme.fieldStroke, lineWidth: 1))
    }

    private var serviceFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Space.s8) {
                ForEach(serviceNames, id: \.self) { name in
                    Chip(title: name, selected: services.contains(name)) {
                        if services.contains(name) { services.remove(name) } else { services.insert(name) }
                    }
                }
            }
            .padding(.vertical, Theme.Space.s4)
        }
        .accessibilityLabel(w.filterServices)
    }

    private var map: some View {
        Map(viewport: $viewport) {
            ForEvery(shown.filter(\.hasPoint)) { branch in
                MapViewAnnotation(coordinate: branch.coordinate) {
                    Button { picked = branch.id } label: { BranchPin() }
                        .buttonStyle(.plain)
                        .accessibilityLabel(branch.name)
                }
                .variableAnchors([ViewAnnotationAnchorConfig(anchor: .bottom)])
                .allowOverlap(true)
            }
        }
        // Like Android: no scale bar or compass; the Mapbox logo and attribution stay (Mapbox terms).
        .ornamentOptions(OrnamentOptions(scaleBar: ScaleBarViewOptions(visibility: .hidden), compass: CompassViewOptions(visibility: .hidden)))
        .frame(height: 300)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Theme.hairline, lineWidth: 1))
        .sh1()
    }

    private var modeSwitch: some View {
        HStack(spacing: 0) {
            modeButton(app.text(.branches), on: !showList) { showList = false }
            modeButton(app.text(.list), on: showList) { showList = true }
        }
        .padding(Theme.Space.s4)
        .frame(height: 48)
        .background(Theme.neutralFill, in: Capsule())
    }

    private func modeButton(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(on ? Theme.ink : Theme.ink2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if on {
                        Capsule().fill(Theme.surface).shadow(color: Theme.ink.opacity(0.08), radius: 4, y: 2)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func focus() {
        guard let branch = app.branches.first(where: \.hasPoint) else { return }
        viewport = .camera(center: branch.coordinate, zoom: 11)
    }
}

private struct BranchRow: View {
    let branch: Branch
    @Environment(\.appLanguage) private var lang

    var body: some View {
        HStack(spacing: Theme.Space.s14) {
            WashBoxMark(size: 36)
                .frame(width: 64, height: 64)
                .background(Theme.sageTint, in: RoundedRectangle(cornerRadius: Theme.Radius.field))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(branch.name)
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                if !branch.address.isEmpty {
                    Text(branch.address)
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
                if let open = branch.isOpen() {
                    let state = open ? Words(lang: lang).openNow : Words(lang: lang).closedNow
                    Text("\(state) · \(branch.hours)")
                        .appFont(.subheadline, weight: .semibold)
                        .foregroundStyle(open ? Theme.success : Theme.danger)
                }
            }
            Spacer(minLength: Theme.Space.s8)
            ChevronMark()
        }
        .padding(Theme.Space.s14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }
}

extension Branch {
    /// Open right now by the branch's hours. Nil when the hours are unknown.
    /// Handles hours that run past midnight, such as 20:00–02:00.
    func isOpen(at date: Date = Date()) -> Bool? {
        if hours == "24/7" { return true }
        func minutes(_ raw: String) -> Int? {
            let parts = clockLabel(raw).split(separator: ":").compactMap { Int($0) }
            return parts.count == 2 ? parts[0] * 60 + parts[1] : nil
        }
        guard let start = minutes(workStart), let end = minutes(workEnd) else { return nil }
        // Branch hours are Tbilisi time, whatever zone the phone is set to.
        let now = ServiceDay.calendar.component(.hour, from: date) * 60 + ServiceDay.calendar.component(.minute, from: date)
        if start <= end { return now >= start && now < end }
        return now >= start || now < end
    }
}

private struct MapLink: Identifiable {
    let id: String
    let title: String
    let url: URL
}

struct BranchDetail: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    let branch: Branch
    @State private var mapChoices = false
    @State private var mapOptions: [MapLink] = []
    @State private var canReview = false
    @State private var reviewing = false
    @State private var reviewNotice = ""

    private var w: Words { Words(lang: lang) }

    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: Theme.Space.s4) {
                Text(branch.name)
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                if !branch.address.isEmpty {
                    Text(branch.address)
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
            }
            if !branch.hours.isEmpty {
                HStack(alignment: .center, spacing: Theme.Space.s12) {
                    VStack(alignment: .leading, spacing: Theme.Space.s4) {
                        Text(w.openingHours)
                            .textSecondary()
                            .foregroundStyle(Theme.ink2)
                        Text(branch.hours)
                            .textDisplay()
                            .foregroundStyle(Theme.ink)
                    }
                    Spacer(minLength: Theme.Space.s8)
                    if let open = branch.isOpen() {
                        Tag(text: open ? w.openNow : w.closedNow, kind: open ? .ok : .bad)
                    }
                }
                .padding(Theme.Space.s18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
            HStack(spacing: Theme.Space.s12) {
                if branch.hasPoint {
                    PrimaryButton(title: app.text(.openMaps), icon: "location.north", action: openMaps)
                }
                if let url = callURL {
                    GhostButton(title: app.text(.call)) { UIApplication.shared.open(url) }
                }
            }
            .padding(.top, Theme.Space.s4)
            if !branch.services.isEmpty {
                SectionHeader(title: w.services)
                    .padding(.top, Theme.Space.s16)
                WrapLayout {
                    ForEach(branch.services) { service in
                        Text(service.name)
                            .appFont(.subheadline, weight: .semibold)
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, Theme.Space.s16)
                            .frame(height: Theme.Space.chip)
                            .background(Theme.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
                            .sh1()
                    }
                }
            }
            if !branch.phone.isEmpty {
                SectionHeader(title: app.text(.phone))
                    .padding(.top, Theme.Space.s16)
                Text(branch.phone)
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                    .textSelection(.enabled)
            }
            if !reviewNotice.isEmpty {
                Note(text: reviewNotice)
                    .padding(.top, Theme.Space.s8)
            }
            if canReview, app.user?.isManager != true {
                GhostButton(title: w.rateBranch) { reviewing = true }
                    .padding(.top, Theme.Space.s16)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { canReview = !(await app.reviewedBranches()).contains(branch.id) }
        .sheet(isPresented: $reviewing) {
            ReviewSheet(branch: branch) {
                canReview = false
                reviewNotice = w.reviewThanks
            }
        }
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

/// The map pin: the wash box with the Autopass ring in its bay, on a white tile with a pointer.
struct BranchPin: View {
    var body: some View {
        VStack(spacing: -1) {
            WashBoxMark(size: 30)
                .padding(5)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.navy, lineWidth: 2))
            PinPointer()
                .fill(Theme.navy)
                .frame(width: 14, height: 8)
        }
        .shadow(color: Theme.ink.opacity(0.25), radius: 4, y: 2)
        .contentShape(Rectangle())
    }
}

/// A car-wash box (gabled bay) with the Autopass symbol where the car drives in.
struct WashBoxMark: View {
    var size: CGFloat = 30

    var body: some View {
        ZStack(alignment: .bottom) {
            WashBoxShape()
                .fill(Theme.navy)
                .overlay(WashBoxShape().stroke(Theme.navy, style: StrokeStyle(lineWidth: size * 0.08, lineJoin: .round)))
            // Mint eave line under the roof.
            Capsule()
                .fill(Theme.mint)
                .frame(width: size * 0.62, height: size * 0.06)
                .padding(.bottom, size * 0.6)
            RoundedRectangle(cornerRadius: size * 0.08)
                .fill(Theme.surface)
                .frame(width: size * 0.66, height: size * 0.5)
                .overlay {
                    Image("AutopassSymbol")
                        .resizable()
                        .scaledToFit()
                        .padding(-size * 0.06)
                }
        }
        .frame(width: size, height: size * 0.92)
        .accessibilityHidden(true)
    }
}

private struct WashBoxShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.36))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.36))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct PinPointer: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

#Preview("Branch pin") {
    HStack(spacing: 24) {
        BranchPin()
        WashBoxMark(size: 36)
            .frame(width: 64, height: 64)
            .background(Theme.sageTint, in: RoundedRectangle(cornerRadius: Theme.Radius.field))
    }
    .padding(40)
    .background(Theme.background)
}

/// One review per branch: stars and an optional comment.
private struct ReviewSheet: View {
    let branch: Branch
    var onSent: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var stars = 0
    @State private var text = ""
    @State private var busy = false
    @State private var error = ""

    private var w: Words { Words(lang: lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s16) {
            Text(w.rateBranch)
                .textHero()
                .foregroundStyle(Theme.ink)
            Text(branch.name)
                .textSecondary()
                .foregroundStyle(Theme.ink2)
            HStack(spacing: Theme.Space.s8) {
                ForEach(1...5, id: \.self) { value in
                    Button { stars = value } label: {
                        Image(systemName: value <= stars ? "star.fill" : "star")
                            .appFont(size: 30, weight: .regular)
                            .foregroundStyle(value <= stars ? Theme.navy : Theme.muted)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(w.starsSpoken(value))
                    .accessibilityAddTraits(value == stars ? .isSelected : [])
                }
            }
            VStack(alignment: .leading, spacing: Theme.Space.s6) {
                Text(w.reviewComment)
                    .textBadge()
                    .foregroundStyle(Theme.muted)
                TextField("", text: $text, axis: .vertical)
                    .lineLimit(3...6)
                    .fieldStyle()
            }
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: w.sendReview, loading: busy, action: send)
            TextButton(title: app.text(.cancel)) { dismiss() }
                .frame(maxWidth: .infinity)
        }
        .padding(Theme.Space.s22)
        .presentationDetents([.medium, .large])
    }

    private func send() {
        guard stars > 0 else {
            error = w.pickStars
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.addReview(branchID: branch.id, stars: stars, text: text.trimmed)
                onSent()
                dismiss()
            } catch {
                self.error = app.describe(error)
            }
        }
    }
}
