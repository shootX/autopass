import SwiftUI
import UIKit

struct QRScreen<Code: View>: View {
    let carName: String
    let plate: String
    let plan: PackagePlan?
    let plates: [String]
    var selectedPlate: String
    var secondsLeft: Int?
    var message: String = ""
    var onClose: () -> Void = {}
    var onSelect: (String) -> Void = { _ in }
    var onRetry: (() -> Void)? = nil
    @ViewBuilder var code: () -> Code
    @Environment(\.appLanguage) private var lang
    private var w: Words { Words(lang: lang) }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.s16) {
                HStack {
                    Button(action: onClose) {
                        Image(systemName: "chevron.left")
                            .appFont(size: 18, weight: .semibold)
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(w.back)
                    Spacer()
                }
                if let plan {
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
                    code()
                        .frame(width: 240, height: 240)
                        .frame(maxWidth: .infinity)
                    if !message.isEmpty {
                        Note(text: message, bad: true)
                        if let onRetry {
                            TextButton(title: w.retry, action: onRetry)
                        }
                    }
                    if plan.blocksQR {
                        Note(text: plan.isExpired
                            ? w.pick("პაკეტს ვადა გაუვიდა. QR კოდი არ მუშაობს.", "The package has ended. The QR code doesn't work.", "Срок пакета истёк. QR-код не работает.")
                            : w.pick("რეცხვები ამოიწურა. QR კოდი არ მუშაობს.", "No washes left. The QR code doesn't work.", "Мойки закончились. QR-код не работает."), bad: true)
                    }
                    if let secondsLeft {
                        countdown(secondsLeft)
                    }
                    CompactPlanCard(plan: plan)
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
                } else {
                    EmptyState(
                        icon: "qrcode",
                        title: w.pick("პაკეტი ჯერ არ არის", "No package yet", "Пакета пока нет"),
                        message: w.pick("შეარჩიე პაკეტი, რომ QR კოდი გამოჩნდეს.", "Pick a package to get a QR code.", "Выберите пакет, чтобы получить QR-код.")
                    )
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s8)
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
        .accessibilityElement(children: .combine)
    }
}

struct QRView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""
    @State private var plate: String?
    @State private var qr = ""
    @State private var expires = Date.distantFuture
    @State private var captured = UIScreen.main.isCaptured
    @State private var ticket = UUID()

    /// Plates that have a package, in the order of the user's cars, each once.
    private var plates: [String] {
        var seen: Set<String> = []
        let order = app.cars.map(\.plate) + app.passes.map(\.plate)
        return order.filter { !$0.isEmpty && app.bestPass(plate: $0) != nil && seen.insert($0).inserted }
    }

    private var pass: WashPass? { plate.flatMap(app.bestPass(plate:)) }
    private var plan: PackagePlan? { pass.map(PackagePlan.init) }
    private var carName: String {
        guard let plate = pass?.plate else { return "" }
        guard let car = app.cars.first(where: { $0.plate == plate }) else { return "" }
        return [car.brand, car.model].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            QRScreen(
                carName: carName,
                plate: pass?.plate ?? "",
                plan: plan,
                plates: plates,
                selectedPlate: pass?.plate ?? "",
                secondsLeft: remaining(at: tick.date),
                message: error,
                onClose: { app.tab = 0 },
                onSelect: { plate = $0 },
                onRetry: { if let id = usableID { Task { await load(id) } } }
            ) {
                ShieldBox {
                    Group {
                        if captured {
                            Image(systemName: "eye.slash")
                                .appFont(size: 28, weight: .semibold)
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else if qr.contains("<svg") {
                            SVGCode(svg: qr)
                        } else if plan?.blocksQR == true {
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
        .onChange(of: pass?.id) { _, _ in
            qr = ""
            error = ""
            guard let id = usableID else { return }
            Task { await load(id) }
        }
        .task(id: expires) { await waitForExpiry() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            guard let id = usableID else { return }
            qr = ""
            Task { await load(id) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in
            captured = UIScreen.main.isCaptured
        }
    }

    /// The pass id to request a code for. Expired or used-up passes get no code, the same as on Home.
    private var usableID: Int? {
        guard let pass, plan?.blocksQR == false else { return nil }
        return pass.id
    }

    private func remaining(at date: Date) -> Int? {
        guard qr.contains("<svg"), !captured else { return nil }
        return max(0, Int(expires.timeIntervalSince(date)))
    }

    private func prepare() async {
        error = await app.loadPasses() ?? ""
        if app.cars.isEmpty { _ = await app.loadCars() }
        let preferred = app.selectedCar?.plate
        let next = plates.contains(preferred ?? "") ? preferred : plates.first
        if plate == next, let id = usableID {
            await load(id)
        }
        plate = next
    }

    private func waitForExpiry() async {
        guard expires != .distantFuture, let id = usableID else { return }
        let wait = max(1, expires.timeIntervalSinceNow)
        try? await Task.sleep(for: .seconds(wait))
        guard !Task.isCancelled else { return }
        await load(id)
    }

    private func load(_ id: Int) async {
        let mark = UUID()
        ticket = mark
        do {
            let code = try await app.qrSVG(passID: id)
            guard ticket == mark else { return }
            qr = code.svg
            expires = code.expires
            error = ""
        } catch {
            guard ticket == mark else { return }
            qr = ""
            self.error = app.describe(error)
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
