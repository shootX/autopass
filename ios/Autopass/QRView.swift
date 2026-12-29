import SwiftUI
import UIKit

struct QRScreen<Code: View>: View {
    let carName: String
    let plate: String
    let plan: PackagePlan?
    /// A company car shows the company's washes instead of a package.
    var company: CompanyCar? = nil
    let plates: [String]
    var selectedPlate: String
    var secondsLeft: Int?
    var message: String = ""
    var onSelect: (String) -> Void = { _ in }
    var onRetry: (() -> Void)? = nil
    @ViewBuilder var code: () -> Code
    @Environment(\.appLanguage) private var lang
    private var w: Words { Words(lang: lang) }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.s16) {
                if plan != nil || company != nil {
                    VStack(spacing: Theme.Space.s8) {
                        Text(w.pick("თქვენი მანქანა", "Your car", "Ваша машина"))
                            .textSecondary()
                            .foregroundStyle(Theme.muted)
                        Text(carName.isEmpty ? displayPlate(plate) : carName)
                            .textLargeTitle()
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                        if !plate.isEmpty {
                            PlateView(plate: displayPlate(plate))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    // Pick the car before the code is shown, not after.
                    if plates.count > 1 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Theme.Space.s8) {
                                ForEach(plates, id: \.self) { item in
                                    Chip(title: displayPlate(item), selected: item == selectedPlate) {
                                        onSelect(item)
                                    }
                                }
                            }
                        }
                    }
                    code()
                        .frame(width: 240, height: 240)
                        .frame(maxWidth: .infinity)
                    if !message.isEmpty {
                        Note(text: message, bad: true, actionTitle: onRetry == nil ? nil : w.retry, action: onRetry)
                    }
                    // A company car's reason is on its card below.
                    if company == nil, let plan, plan.blocksQR {
                        Note(text: plan.isExpired
                            ? w.pick("პაკეტს ვადა გაუვიდა. QR კოდი არ მუშაობს.", "The package has ended. The QR code doesn't work.", "Срок пакета истёк. QR-код не работает.")
                            : w.pick("რეცხვები ამოიწურა. QR კოდი არ მუშაობს.", "No washes left. The QR code doesn't work.", "Мойки закончились. QR-код не работает."), bad: true)
                    }
                    if let secondsLeft {
                        countdown(secondsLeft)
                    }
                    if let company {
                        CompanyCard(company: company)
                    } else if let plan {
                        CompactPlanCard(plan: plan)
                    }
                } else {
                    EmptyState(
                        icon: "qrcode",
                        title: w.pick("პაკეტი ჯერ არ არის", "No package yet", "Пакета пока нет"),
                        message: w.pick("შეარჩიე პაკეტი, რომ QR კოდი გამოჩნდეს.", "Pick a package to get a QR code.", "Выберите пакет, чтобы получить QR-код.")
                    )
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s28)
            .padding(.bottom, Theme.Space.s8)
        }
        .background(Theme.background)
    }

    private func countdown(_ seconds: Int) -> some View {
        let clock = String(format: "%d:%02d", seconds / 60, seconds % 60)
        return HStack(spacing: Theme.Space.s4) {
            Text(w.pick("განახლდება", "Refreshes in", "Обновится через"))
                .textSecondary()
                .foregroundStyle(Theme.muted)
            // The Georgian suffix sits on the time with no gap: "5:52-ში".
            HStack(spacing: 0) {
                Text(clock)
                    .textBodyStrong()
                    .foregroundStyle(Theme.navy)
                    .monospacedDigit()
                if lang != "en" && lang != "ru" {
                    Text("-ში")
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct QRView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @State private var error = ""
    @State private var plate: String?
    @State private var qr = ""
    @State private var expires = Date.distantFuture
    @State private var codeID: String?
    @State private var captured = UIScreen.main.isCaptured
    @State private var ticket = UUID()

    /// What the code is fetched for: a package, or a company car by its app car id.
    private enum Source: Equatable {
        case pass(Int)
        case company(Int)
    }

    /// Plates that have a package or are company cars, in the order of the user's cars, each once.
    private var plates: [String] {
        var seen: Set<String> = []
        let order = app.cars.map(\.plate) + app.passes.map(\.plate)
        return order.filter {
            !$0.isEmpty && (app.bestPass(plate: $0) != nil || app.companyCar(plate: $0) != nil) && seen.insert($0).inserted
        }
    }

    private var company: CompanyCar? { plate.flatMap(app.companyCar(plate:)) }
    private var pass: WashPass? { company == nil ? plate.flatMap(app.bestPass(plate:)) : nil }
    private var plan: PackagePlan? { pass.map(PackagePlan.init) }
    private var shownPlate: String { company == nil ? (pass?.plate ?? "") : (plate ?? "") }
    private var shownCar: Car? { app.cars.first { $0.plate == shownPlate } }
    private var carName: String {
        guard !shownPlate.isEmpty, let car = shownCar else { return "" }
        return [car.brand, car.model].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            QRScreen(
                carName: carName,
                plate: shownPlate,
                plan: plan,
                company: company,
                plates: plates,
                selectedPlate: shownPlate,
                secondsLeft: remaining(at: tick.date),
                message: error,
                onSelect: { plate = $0 },
                onRetry: { if let source = usable { Task { await load(source) } } }
            ) {
                ShieldBox {
                    Group {
                        if captured {
                            Image(systemName: "eye.slash")
                                .appFont(size: 28, weight: .semibold)
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else if qr.contains("<svg") {
                            // Equatable, so the 1-second countdown does not redraw the code.
                            SVGCode(svg: qr).equatable()
                        } else if plan?.blocksQR == true || company?.blocksQR == true {
                            Image(systemName: "qrcode")
                                .appFont(size: 64, weight: .regular)
                                .foregroundStyle(Theme.hairline)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .accessibilityHidden(true)
                        } else {
                            ProgressView().tint(Theme.navy)
                        }
                    }
                }
            }
        }
        .task { await prepare() }
        .onAppear(perform: ScreenBrightness.raise)
        .onDisappear(perform: ScreenBrightness.restore)
        // Leaving the app doesn't call onDisappear, and iOS keeps the app's brightness in other apps until the lock.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { ScreenBrightness.raise() } else { ScreenBrightness.restore() }
        }
        .onChange(of: usable) { _, _ in
            qr = ""
            error = ""
            guard let source = usable else { return }
            Task { await load(source) }
        }
        .task(id: expires) { await waitForExpiry() }
        .task(id: qr) { await watchForWash() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            guard let source = usable else { return }
            qr = ""
            Task { await load(source) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in
            captured = UIScreen.main.isCaptured
        }
    }

    /// What to request a code for. Expired or used-up passes, and company cars without washes, get no code.
    private var usable: Source? {
        if let company {
            guard !company.blocksQR, let id = shownCar?.id else { return nil }
            return .company(id)
        }
        guard let pass, plan?.blocksQR == false else { return nil }
        return .pass(pass.id)
    }

    private func remaining(at date: Date) -> Int? {
        guard qr.contains("<svg"), !captured else { return nil }
        return max(0, Int(expires.timeIntervalSince(date)))
    }

    private func prepare() async {
        error = await app.loadPasses() ?? ""
        // Cars every time, not only when empty: a company car's washes change with each wash.
        _ = await app.loadCars()
        let preferred = app.selectedCar?.plate
        let next = plates.contains(preferred ?? "") ? preferred : plates.first
        if plate == next, let source = usable {
            await load(source)
        }
        plate = next
    }

    private func waitForExpiry() async {
        guard expires != .distantFuture, let source = usable else { return }
        let wait = max(1, expires.timeIntervalSinceNow)
        try? await Task.sleep(for: .seconds(wait))
        guard !Task.isCancelled else { return }
        await load(source)
    }

    /// While a code is on screen, asks every few seconds whether it still works. A wash spends it at once, so the
    /// screen takes the new count and a new code instead of showing a spent one until it expires.
    private func watchForWash() async {
        guard qr.contains("<svg"), let source = usable else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, qr.contains("<svg"), usable == source, expires > Date() else { return }
            let state: CodeState?
            switch source {
            case .pass(let id): state = await app.qrLive(passID: id, codeID: codeID)
            case .company(let id): state = await app.companyQRLive(carID: id, codeID: codeID)
            }
            // nil: a server without this check; the code still renews when it expires. A dropped connection
            // comes back as live, so one bad moment on the network doesn't end the watch.
            guard !Task.isCancelled, let state else { return }
            if state == .live { continue }
            qr = ""
            if state == .replaced {
                // Taking a code back here would end the other phone's code in turn: the driver asks for it
                // (Try again), and the expiry doesn't take one either.
                expires = .distantFuture
                error = Words(lang: app.lang).qrOpenedElsewhere
                return
            }
            // Clearing `qr` above cancels this task (its id), and with it any request still running in it,
            // so the new count and the next code load in a task of their own.
            Task { await renewAfterWash(source) }
            return
        }
    }

    private func renewAfterWash(_ source: Source) async {
        switch source {
        case .pass: _ = await app.loadPasses()
        case .company: _ = await app.loadCars()
        }
        // Used up now: the screen shows that instead (onChange of usable); otherwise the next code.
        if usable == source { await load(source) }
    }

    private func load(_ source: Source) async {
        let mark = UUID()
        ticket = mark
        do {
            let code: QRCodeImage
            switch source {
            case .pass(let id): code = try await app.qrSVG(passID: id)
            case .company(let id): code = try await app.companyQRSVG(carID: id)
            }
            guard ticket == mark else { return }
            qr = code.svg
            expires = code.expires
            codeID = code.id
            error = ""
        } catch {
            guard ticket == mark else { return }
            qr = ""
            codeID = nil
            self.error = app.describe(error)
            // The server gives no code for a package past its end time or used up: show its real state.
            if case .pass = source { _ = await app.loadPasses() }
        }
    }
}

struct ShieldBox<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ShieldHost(content: content())
    }
}

private struct ShieldHost<Content: View>: UIViewRepresentable {
    let content: Content

    func makeUIView(context: Context) -> ShieldCanvas<Content> {
        ShieldCanvas(content: content)
    }

    func updateUIView(_ view: ShieldCanvas<Content>, context: Context) {
        view.host.rootView = content
    }
}

private final class ShieldCanvas<Content: View>: UIView {
    let field = UITextField()
    let host: UIHostingController<Content>

    init(content: Content) {
        host = UIHostingController(rootView: content)
        super.init(frame: .zero)
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        field.isSecureTextEntry = true
        field.isUserInteractionEnabled = false
        // The hidden text field is only a screenshot shield: VoiceOver should read the QR inside, not an
        // unnamed password field (2026-12-29 test).
        field.isAccessibilityElement = false
        field.backgroundColor = .clear
        field.translatesAutoresizingMaskIntoConstraints = false
        addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor),
            field.trailingAnchor.constraint(equalTo: trailingAnchor),
            field.topAnchor.constraint(equalTo: topAnchor),
            field.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        backgroundColor = .clear
        accessibilityElements = [host.view as Any]
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let canvas = field.subviews.first else { return }
        canvas.isUserInteractionEnabled = false
        canvas.frame = field.bounds
        if host.view.superview !== canvas {
            host.view.removeFromSuperview()
            canvas.addSubview(host.view)
        }
        host.view.frame = canvas.bounds
    }
}

#Preview("QR count") {
    QRScreen(
        carName: "Mercedes CLA",
        plate: "TB458AA",
        plan: .previewCount(),
        plates: ["TB458AA", "GG221GG"],
        selectedPlate: "TB458AA",
        secondsLeft: 24
    ) {
        Image(systemName: "qrcode")
            .resizable()
            .scaledToFit()
            .padding(Theme.Space.s16)
            .foregroundStyle(Theme.ink)
    }
    .preferredColorScheme(.light)
}

#Preview("QR unlimited") {
    QRScreen(
        carName: "Mercedes CLA",
        plate: "TB458AA",
        plan: .previewUnlimited(),
        plates: ["TB458AA", "GG221GG"],
        selectedPlate: "TB458AA",
        secondsLeft: 24
    ) {
        Image(systemName: "qrcode")
            .resizable()
            .scaledToFit()
            .padding(Theme.Space.s16)
            .foregroundStyle(Theme.ink)
    }
    .preferredColorScheme(.light)
}
