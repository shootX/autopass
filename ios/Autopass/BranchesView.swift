import CoreLocation
import MapLibre
import SwiftUI
import UIKit

/// Branches tab: the map on the whole screen with search and filters over it, the list in a sheet below.
struct BranchesView: View {
    /// The lowered sheet: its header and one card.
    private static let peek: CGFloat = 300
    /// A raised sheet stops under the search and the filters.
    private static let raisedTop: CGFloat = 136

    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var query = ""
    @State private var error = ""
    @State private var services: Set<String> = []
    @State private var openOnly = false
    @State private var selected: Int?
    @State private var detail: Int?
    @State private var expanded = false
    @State private var mapChoices = false
    @State private var mapOptions: [MapLink] = []
    @State private var camera = MapCamera()

    private var w: Words { Words(lang: lang) }

    private var needle: String { query.trimmingCharacters(in: .whitespacesAndNewlines).localizedLowercase }

    /// Open branches first, then those with unknown hours, then closed ones.
    private var shown: [Branch] {
        let found = app.branches.filter { branch in
            let names = Set(branch.services.map(\.name))
            guard services.isSubset(of: names) else { return false }
            if openOnly, branch.isOpen() != true { return false }
            guard !needle.isEmpty else { return true }
            return branch.name.localizedLowercase.contains(needle) || branch.address.localizedLowercase.contains(needle)
        }
        func rank(_ branch: Branch) -> Int {
            switch branch.isOpen() {
            case true?: 0
            case nil: 1
            case false?: 2
            }
        }
        return found.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }

    /// Every service some branch offers, so the driver can look for one that does all they need.
    private var serviceNames: [String] {
        Array(Set(app.branches.flatMap { $0.services.map(\.name) }.filter { !$0.isEmpty })).sorted()
    }

    private var filtered: Bool { !needle.isEmpty || !services.isEmpty || openOnly }

    private var subtitle: String {
        filtered ? w.results(shown.count) : w.branchCount(app.branches.count, app.branches.filter { $0.isOpen() == true }.count)
    }

    var body: some View {
        NavigationStack {
            mapLayout
            .toolbar(.hidden, for: .navigationBar)
            .task { error = await app.loadBranches() ?? "" }
            .onChange(of: app.branches.count) { _, _ in focus() }
            .navigationDestination(item: $detail) { id in
                if let branch = app.branches.first(where: { $0.id == id }) {
                    BranchDetail(branch: branch)
                }
            }
            .confirmationDialog(app.text(.chooseMap), isPresented: $mapChoices, titleVisibility: .visible) {
                ForEach(mapOptions) { option in
                    Button(option.title) { UIApplication.shared.open(option.url) }
                }
                Button(app.text(.cancel), role: .cancel) {}
            }
        }
    }

    private var mapLayout: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                // The map ends where the lowered sheet starts, so the attribution and the pins stay in sight.
                map
                    .frame(height: max(0, geo.size.height - Self.peek))
                    .frame(maxHeight: .infinity, alignment: .top)
                filters
                    .padding(.horizontal, Theme.Space.s16)
                    .padding(.top, Theme.Space.s8)
                sheet(height: expanded ? max(Self.peek, geo.size.height - Self.raisedTop) : Self.peek)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .background(Theme.background)
    }

    private var map: some View {
        BranchMap(camera: camera, branches: shown.filter(\.hasPoint), selected: selected, lang: lang) { id in
            selected = id
            withAnimation(.snappy) { expanded = false }
        }
    }

    private func sheet(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: Theme.Space.s8) {
                Capsule()
                    .fill(Theme.fieldStroke)
                    .frame(width: 36, height: 4)
                    .padding(.top, Theme.Space.s8)
                    .accessibilityHidden(true)
                header(action: filtered ? w.clearFilters : app.text(expanded ? .branches : .list)) {
                    if filtered { clear() } else { withAnimation(.snappy) { expanded.toggle() } }
                }
            }
            .padding(.horizontal, Theme.Space.s16)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 12).onEnded { value in
                    if value.translation.height < -40 { withAnimation(.snappy) { expanded = true } }
                    if value.translation.height > 40 { withAnimation(.snappy) { expanded = false } }
                }
            )
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.s12) { results }
                    .padding(.horizontal, Theme.Space.s16)
                    .padding(.top, Theme.Space.s4)
                    .padding(.bottom, Theme.Space.s16)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(Theme.surface, in: UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28))
        .shadow(color: Theme.ink.opacity(0.10), radius: 14, y: -6)
    }

    /// Search and the filters: open now, then every service. The field floats over the map on a shadow.
    private var filters: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s6) {
            HStack(spacing: Theme.Space.s10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.ink2)
                    .accessibilityHidden(true)
                TextField(w.searchBranches, text: $query)
                    .appFont(.body)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, Theme.Space.s16)
            .frame(minHeight: Theme.Space.button)
            .background(Theme.fieldFill, in: RoundedRectangle(cornerRadius: Theme.Radius.field))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.field).strokeBorder(Theme.fieldStroke, lineWidth: 1))
            .shadow(color: Theme.ink.opacity(0.12), radius: 14, y: 8)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.Space.s8) {
                    Chip(title: w.openOnly, selected: openOnly, dot: Theme.success) { openOnly.toggle() }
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
    }

    private func header(action: String?, perform: @escaping () -> Void) -> some View {
        HStack(spacing: Theme.Space.s12) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s8) {
                Text(w.branchesTitle)
                    .appFont(size: 22, weight: .bold, relativeTo: .title2)
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .textSecondary()
                    .foregroundStyle(Theme.muted)
            }
            .lineLimit(1)
            Spacer(minLength: Theme.Space.s8)
            if let action { TextButton(title: action, action: perform) }
        }
    }

    /// The picked branch on top, then the rest; a search or filter that finds nothing says so and offers a reset.
    @ViewBuilder
    private var results: some View {
        let picked = shown.first { $0.id == selected }
        if !error.isEmpty { Note(text: error, bad: true) }
        if let picked {
            SelectedBranchCard(branch: picked, directions: { directions(to: picked) }, details: { detail = picked.id })
        }
        ForEach(shown.filter { $0.id != picked?.id }) { branch in
            BranchCard(branch: branch, picked: services, open: { detail = branch.id }, directions: { directions(to: branch) })
        }
        if shown.isEmpty, error.isEmpty {
            if filtered {
                EmptyState(icon: "magnifyingglass", title: w.noMatch, message: w.noMatchHint)
                    .padding(.top, Theme.Space.s16)
                GhostButton(title: w.clearAll, action: clear)
            } else {
                EmptyState(icon: "mappin.and.ellipse", title: app.text(.empty))
                    .padding(.top, Theme.Space.s16)
            }
        }
    }

    private func clear() {
        query = ""
        services = []
        openOnly = false
    }

    private func directions(to branch: Branch) {
        let options = branch.mapLinks()
        if options.count == 1, let only = options.first {
            UIApplication.shared.open(only.url)
            return
        }
        mapOptions = options
        mapChoices = !options.isEmpty
    }

    private func focus() {
        guard let branch = app.branches.first(where: \.hasPoint) else { return }
        camera.center(on: branch.coordinate, zoom: 11)
    }
}

/// The map with a pin per branch. The pins are the map's own annotations, so MapLibre keeps each one on its
/// branch while the map moves. (Until 2026-12-29 they were SwiftUI views placed over the map from the camera;
/// those were placed before the map had its size and stayed bunched in the corner or off their spot.)
private struct BranchMap: View {
    let camera: MapCamera
    var branches: [Branch]
    var selected: Int?
    var lang: String
    var onPick: (Int) -> Void

    @State private var locationOff = false

    private var w: Words { Words(lang: lang) }

    var body: some View {
        MapLibreMap(camera: camera, lang: lang, branches: branches, selected: selected, onPick: onPick)
            // "Where am I": the first tap asks for location, then the blue dot shows and the map moves to it (2026-12-29).
            .overlay(alignment: .bottomTrailing) {
                Button { if !camera.locate() { locationOff = true } } label: {
                    Image(systemName: "location.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.navy)
                        .frame(width: 48, height: 48)
                        .background(Theme.surface, in: Circle())
                        .shadow(color: Theme.ink.opacity(0.18), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(w.pick("ჩემი მდებარეობა", "My location", "Моё местоположение"))
                .padding(.trailing, Theme.Space.s12)
                .padding(.bottom, 40)
            }
            .clipped()
            .alert(w.pick("ლოკაცია გამორთულია", "Location is off", "Геолокация выключена"), isPresented: $locationOff) {
                Button(w.pick("პარამეტრები", "Settings", "Настройки")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button(w.pick("გაუქმება", "Cancel", "Отмена"), role: .cancel) {}
            } message: {
                Text(w.pick(
                    "რუქაზე თქვენი ადგილის საჩვენებლად ჩართეთ ლოკაცია Autopass-ისთვის პარამეტრებში.",
                    "To show where you are on the map, allow location for Autopass in Settings.",
                    "Чтобы показать вас на карте, разрешите Autopass доступ к геолокации в Настройках."
                ))
            }
    }
}

/// The live map behind the pins: where a branch sits on screen, and a tick on every camera move.
@Observable
private final class MapCamera: NSObject, MLNMapViewDelegate {
    @ObservationIgnored weak var view: MLNMapView?
    @ObservationIgnored var onPick: (Int) -> Void = { _ in }
    @ObservationIgnored private var pins: [Int: BranchAnnotation] = [:]
    @ObservationIgnored private var shown: [Int: (selected: Bool, closed: Bool, label: String)] = [:]
    // Tbilisi until the branches load, as on Android.
    @ObservationIgnored var target = (center: CLLocationCoordinate2D(latitude: 41.7151, longitude: 44.8271), zoom: 10.0)
    @ObservationIgnored var lang = ""

    func center(on coordinate: CLLocationCoordinate2D, zoom: Double) {
        target = (coordinate, zoom)
        view?.setCenter(coordinate, zoomLevel: zoom, animated: false)
    }

    /// Shows the driver's blue dot and moves the map to it; asks for location the first time. False when the
    /// driver turned location off for the app, so the screen can point to Settings.
    func locate() -> Bool {
        guard let map = view else { return true }
        switch map.locationManager.authorizationStatus {
        case .denied, .restricted:
            return false
        default:
            break
        }
        map.showsUserLocation = true
        if let here = map.userLocation?.location, CLLocationCoordinate2DIsValid(here.coordinate), here.horizontalAccuracy >= 0 {
            map.setCenter(here.coordinate, zoomLevel: 14, animated: true)
        } else {
            // No fix yet (or the permission prompt is up): follow the first one; panning by hand stops following.
            map.setUserTrackingMode(.follow, animated: true, completionHandler: nil)
        }
        return true
    }

    /// Adds, removes and redraws the pins so they match the branches shown and the picked one.
    func sync(_ branches: [Branch], selected: Int?) {
        guard let map = view else { return }
        let wanted = Dictionary(branches.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let gone = pins.filter { wanted[$0.key] == nil }
        if !gone.isEmpty {
            map.removeAnnotations(Array(gone.values))
            gone.keys.forEach { pins[$0] = nil; shown[$0] = nil }
        }
        var added: [BranchAnnotation] = []
        for branch in branches {
            let state = (selected: branch.id == selected, closed: branch.isOpen() == false, label: branch.name)
            if let pin = pins[branch.id] {
                pin.coordinate = branch.coordinate
                pin.state = state
                if let old = shown[branch.id], old == state { continue }
                shown[branch.id] = state
                (map.view(for: pin) as? BranchPinView)?.show(pin, lang: lang)
            } else {
                let pin = BranchAnnotation(id: branch.id, state: state)
                pin.coordinate = branch.coordinate
                pin.title = branch.name
                pins[branch.id] = pin
                shown[branch.id] = state
                added.append(pin)
            }
        }
        if !added.isEmpty { map.addAnnotations(added) }
    }

    /// Redraws every pin in the new language.
    func redrawPins() {
        guard let map = view else { return }
        for pin in pins.values { (map.view(for: pin) as? BranchPinView)?.show(pin, lang: lang) }
    }

    func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
        guard let pin = annotation as? BranchAnnotation else { return nil }
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: BranchPinView.reuse) as? BranchPinView
            ?? BranchPinView(reuseIdentifier: BranchPinView.reuse)
        view.show(pin, lang: lang)
        return view
    }

    func mapView(_ mapView: MLNMapView, annotationCanShowCallout annotation: MLNAnnotation) -> Bool { false }

    func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
        guard let pin = annotation as? BranchAnnotation else { return }
        // Deselect at once, so a second tap on the same pin picks it again.
        mapView.deselectAnnotation(annotation, animated: false)
        onPick(pin.id)
    }
    func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) { style.restyle(lang) }
}

private struct MapLibreMap: UIViewRepresentable {
    /// OpenStreetMap data in OpenFreeMap's style: free, no key or account.
    static let style = URL(string: "https://tiles.openfreemap.org/styles/positron")

    let camera: MapCamera
    var lang: String
    var branches: [Branch]
    var selected: Int?
    var onPick: (Int) -> Void

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: Self.style)
        map.delegate = camera
        map.logoView.isHidden = true
        map.compassView.compassVisibility = .hidden
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.attributionButtonPosition = .bottomRight
        map.attributionButtonMargins = CGPoint(x: 8, y: 8)
        map.setCenter(camera.target.center, zoomLevel: camera.target.zoom, animated: false)
        // The blue dot from the start when the driver already allowed location; asking waits for the button.
        let status = map.locationManager.authorizationStatus
        map.showsUserLocation = status == .authorizedWhenInUse || status == .authorizedAlways
        camera.view = map
        camera.lang = lang
        camera.onPick = onPick
        camera.sync(branches, selected: selected)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        camera.onPick = onPick
        if camera.lang != lang {
            camera.lang = lang
            map.style?.restyle(lang)
            camera.redrawPins()
        }
        camera.sync(branches, selected: selected)
    }
}

/// A branch on the map, with what its pin shows.
private final class BranchAnnotation: MLNPointAnnotation {
    let id: Int
    var state: (selected: Bool, closed: Bool, label: String)

    init(id: Int, state: (selected: Bool, closed: Bool, label: String)) {
        self.id = id
        self.state = state
        super.init()
    }

    required init?(coder: NSCoder) { nil }
}

/// The SwiftUI BranchPin inside a map annotation view; its bottom edge sits on the branch.
private final class BranchPinView: MLNAnnotationView {
    static let reuse = "branch"
    private let host = UIHostingController(rootView: AnyView(EmptyView()))

    override init(reuseIdentifier: String?) {
        super.init(reuseIdentifier: reuseIdentifier)
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        addSubview(host.view)
    }

    required init?(coder: NSCoder) { nil }

    func show(_ pin: BranchAnnotation, lang: String) {
        let state = pin.state
        host.rootView = AnyView(
            BranchPin(selected: state.selected, closed: state.closed, label: state.label)
                .environment(\.appLanguage, lang)
                .fixedSize()
        )
        let size = host.sizeThatFits(in: CGSize(width: 200, height: 200))
        bounds = CGRect(origin: .zero, size: size)
        host.view.frame = bounds
        centerOffset = CGVector(dx: 0, dy: -size.height / 2)
        layer.zPosition = state.selected ? 1 : 0
        accessibilityLabel = state.label
        isAccessibilityElement = true
        accessibilityTraits = .button
    }
}

private extension MLNStyle {
    /// Names in the app's language (the style writes Latin and local names side by side), water and parks in the app's tints.
    func restyle(_ lang: String) {
        let name: [Any] = lang == "ka"
            ? ["coalesce", ["get", "name:ka"], ["get", "name"]]
            : ["coalesce", ["get", "name:\(lang)"], ["get", "name:latin"], ["get", "name"]]
        for case let layer as MLNSymbolStyleLayer in layers where "\(layer.text?.mgl_jsonExpressionObject ?? "")".contains("name") {
            layer.text = NSExpression(mglJSONObject: name)
        }
        func tint(_ hex: Int) -> NSExpression {
            NSExpression(forConstantValue: UIColor(red: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1))
        }
        for (id, hex) in [("water", 0xCFE2EC), ("park", 0xDCEBDF), ("landcover_wood", 0xE3EEE5)] {
            (layer(withIdentifier: id) as? MLNFillStyleLayer)?.fillColor = tint(hex)
        }
        (layer(withIdentifier: "waterway") as? MLNLineStyleLayer)?.lineColor = tint(0xBFD8E6)
    }
}

private struct SelectedBranchCard: View {
    let branch: Branch
    let directions: () -> Void
    let details: () -> Void
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let w = Words(lang: lang)
        VStack(alignment: .leading, spacing: Theme.Space.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(branch.name)
                    .textBodyStrong()
                    .foregroundStyle(Theme.ink)
                if !branch.address.isEmpty {
                    Text(branch.address)
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
            }
            BranchHoursLine(branch: branch)
            HStack(spacing: Theme.Space.s8) {
                if branch.hasPoint {
                    PrimaryButton(title: w.directions, icon: "location.north", action: directions)
                }
                GhostButton(title: w.details, action: details)
            }
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Theme.navy, lineWidth: 2))
    }
}

private struct BranchCard: View {
    let branch: Branch
    let picked: Set<String>
    let open: () -> Void
    let directions: () -> Void
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let w = Words(lang: lang)
        VStack(alignment: .leading, spacing: Theme.Space.s12) {
            HStack(alignment: .top, spacing: Theme.Space.s12) {
                WashBoxMark(size: 28)
                    .frame(width: 48, height: 48)
                    .background(branch.isOpen() == false ? Theme.neutralFill : Theme.sageTint, in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityHidden(true)
                Button(action: open) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(branch.name)
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                        if !branch.address.isEmpty {
                            Text(branch.address)
                                .textSecondary()
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                if branch.hasPoint {
                    Button(action: directions) {
                        Image(systemName: "location.north")
                            .appFont(size: 17, weight: .semibold)
                            .foregroundStyle(Theme.navy)
                            .frame(width: 44, height: 44)
                            .background(Theme.neutralFill, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(w.directionsTo(branch.name))
                }
            }
            BranchHoursLine(branch: branch)
            ServiceTags(branch: branch, picked: picked)
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
        .onTapGesture(perform: open)
    }
}

/// Open or closed now, with when that changes: "Open · 09:00–22:00 · Closes at 22:00", "Closed · Opens at 10:00".
private struct BranchHoursLine: View {
    let branch: Branch
    @Environment(\.appLanguage) private var lang

    var body: some View {
        let w = Words(lang: lang)
        let open = branch.isOpen()
        let detail: String = {
            if branch.hours == "24/7" { return "24/7" }
            switch open {
            case true?: return "\(branch.hours) · \(w.closesAt(clockLabel(branch.workEnd)))"
            case false?: return w.opensAt(clockLabel(branch.workStart))
            case nil: return branch.hours
            }
        }()
        if open != nil || !detail.isEmpty {
            HStack(spacing: Theme.Space.s8) {
                if let open {
                    Tag(text: open ? w.openNow : w.closedNow, kind: open ? .ok : .bad)
                }
                if !detail.isEmpty {
                    Text(detail)
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(1)
                }
            }
        }
    }
}

/// The branch's services, the ones the driver filtered by first and ticked; three at most, then "+N".
private struct ServiceTags: View {
    let branch: Branch
    let picked: Set<String>

    var body: some View {
        var seen = Set<String>()
        let all = branch.services.map(\.name).filter { !$0.isEmpty && seen.insert($0).inserted }
        let names = all.filter { picked.contains($0) } + all.filter { !picked.contains($0) }
        let limit = max(3, picked.count)
        if !names.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.s12) {
                Rectangle().fill(Theme.hairline).frame(height: 1)
                WrapLayout(spacing: 6) {
                    ForEach(names.prefix(limit), id: \.self) { name in
                        if picked.contains(name) {
                            Tag(text: "✓ \(name)", kind: .accent)
                        } else {
                            Tag(text: name)
                        }
                    }
                    if names.count > limit {
                        Tag(text: "+\(names.count - limit)")
                    }
                }
            }
        }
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
            if canReview, app.user?.isManager != true {
                GhostButton(title: w.rateBranch) { reviewing = true }
                    .padding(.top, Theme.Space.s16)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { canReview = !(await app.reviewedBranches()).contains(branch.id) }
        .toast($reviewNotice)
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
        let options = branch.mapLinks()
        if options.count == 1, let only = options.first {
            UIApplication.shared.open(only.url)
            return
        }
        mapOptions = options
        mapChoices = !options.isEmpty
    }
}

private extension Branch {
    /// Every installed map app for directions; Apple Maps is always there, so checking it first hid Google Maps and Waze.
    func mapLinks() -> [MapLink] {
        let lat = coordinate.latitude
        let lng = coordinate.longitude
        var items: [MapLink] = []
        func add(_ id: String, _ title: String, _ raw: String) {
            guard let url = URL(string: raw), UIApplication.shared.canOpenURL(url) else { return }
            items.append(MapLink(id: id, title: title, url: url))
        }
        add("google", "Google Maps", "comgooglemaps://?daddr=\(lat),\(lng)&directionsmode=driving")
        add("waze", "Waze", "waze://?ll=\(lat),\(lng)&navigate=yes")
        add("yandex", "Yandex Maps", "yandexmaps://maps.yandex.ru/?rtext=~\(lat),\(lng)")
        if let apple = URL(string: "maps://?daddr=\(lat),\(lng)"), UIApplication.shared.canOpenURL(apple) {
            items.insert(MapLink(id: "apple", title: "Apple Maps", url: apple), at: 0)
        } else if items.isEmpty, let web = URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lng)") {
            items.append(MapLink(id: "web", title: "Google Maps", url: web))
        }
        return items
    }
}

/// A map pin: the wash box on a white tile with the branch's name under it; the picked one larger, a closed one grey.
struct BranchPin: View {
    var selected = false
    var closed = false
    var label = ""

    var body: some View {
        let side: CGFloat = selected ? 52 : 40
        let radius: CGFloat = selected ? 16 : 12
        VStack(spacing: 4) {
            WashBoxMark(size: selected ? 30 : 24)
                .opacity(closed ? 0.45 : 1)
                .frame(width: side, height: side)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(closed && !selected ? Theme.muted : Theme.navy, lineWidth: selected ? 3 : 2))
                .shadow(color: Theme.ink.opacity(selected ? 0.3 : 0.18), radius: selected ? 7 : 4, y: selected ? 5 : 3)
            if !label.isEmpty {
                Text(label)
                    .appFont(size: 13, weight: .semibold)
                    .lineLimit(1)
                    .foregroundStyle(selected ? Color.white : closed ? Theme.muted : Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .frame(maxWidth: 140)
                    .background(selected ? Theme.navy : Theme.surface, in: Capsule())
                    .shadow(color: Theme.ink.opacity(0.14), radius: 2, y: 1)
            }
        }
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

#Preview("Branch pin") {
    HStack(spacing: 24) {
        BranchPin(selected: true, label: "ვაკე")
        BranchPin(closed: true, label: "დიღომი")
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

private extension Words {
    var openOnly: String { pick("ღიაა ახლა", "Open now", "Открыто сейчас") }
    var searchBranches: String { pick("ფილიალის ძებნა", "Search branches", "Поиск филиала") }
    func results(_ count: Int) -> String { pick("\(count) შედეგი", count == 1 ? "1 result" : "\(count) results", "Найдено: \(count)") }
    func branchCount(_ total: Int, _ open: Int) -> String { pick("\(total) · \(open) ღიაა", "\(total) · \(open) open", "\(total) · открыто \(open)") }
    var clearFilters: String { pick("გასუფთავება", "Clear", "Сбросить") }
    func closesAt(_ time: String) -> String { pick("იკეტება \(time)-ზე", "Closes at \(time)", "Закроется в \(time)") }
    func opensAt(_ time: String) -> String { pick("გაიხსნება \(time)-ზე", "Opens at \(time)", "Откроется в \(time)") }
    var directions: String { pick("მარშრუტი", "Directions", "Маршрут") }
    func directionsTo(_ name: String) -> String { pick("მარშრუტი: \(name)", "Directions to \(name)", "Маршрут: \(name)") }
    var noMatch: String { pick("შესაბამისი ფილიალი ვერ მოიძებნა", "No branch matches", "Подходящий филиал не найден") }
    var noMatchHint: String { pick("შეცვალე ძებნა ან ფილტრი.", "Try another search or filter.", "Измените поиск или фильтр.") }
    var clearAll: String { pick("ფილტრის გასუფთავება", "Clear filters", "Сбросить фильтры") }
}
