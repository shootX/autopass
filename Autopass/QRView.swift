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
    @ViewBuilder var code: () -> Code

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.s16) {
                HStack {
                    Button(action: onClose) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("უკან")
                    Spacer()
                }
                if let plan {
                    VStack(spacing: Theme.Space.s8) {
                        Text("თქვენი მანქანა")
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
                    if !message.isEmpty { Note(text: message, bad: true) }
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
                        title: "პაკეტი ჯერ არ არის",
                        message: "შეარჩიე პაკეტი, რომ QR კოდი გამოჩნდეს."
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
        HStack(spacing: Theme.Space.s4) {
            Text("განახლდება")
                .textSecondary()
                .foregroundStyle(Theme.muted)
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .textBodyStrong()
                .foregroundStyle(Theme.navy)
                .monospacedDigit()
            Text("-ში")
                .textSecondary()
                .foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .combine)
    }
}

struct QRView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""
    @State private var passID: Int?
    @State private var qr = ""
    @State private var expires = Date.distantFuture
    @State private var captured = UIScreen.main.isCaptured
    @State private var ticket = UUID()

    private var pass: WashPass? { app.passes.first { $0.id == passID } }
    private var plan: PackagePlan? { pass.map(PackagePlan.init) }
    private var carName: String {
        guard let plate = pass?.plate else { return "" }
        guard let car = app.cars.first(where: { $0.plate == plate }) else { return "" }
        let title = [car.brand, car.model].filter { !$0.isEmpty }.joined(separator: " ")
        return title
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            QRScreen(
                carName: carName,
                plate: pass?.plate ?? "",
                plan: plan,
                plates: app.passes.map(\.plate).filter { !$0.isEmpty },
                selectedPlate: pass?.plate ?? "",
                secondsLeft: remaining(at: tick.date),
                message: error,
                onClose: { app.tab = 0 },
                onSelect: { plate in
                    passID = app.passes.first { $0.plate == plate }?.id
                }
            ) {
                ShieldBox {
                    Group {
                        if captured {
                            Image(systemName: "eye.slash")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else if qr.contains("<svg") {
                            SVGCode(svg: qr)
                        } else {
                            ProgressView().tint(Theme.navy)
                        }
                    }
                }
            }
        }
        .task { await prepare() }
        .onChange(of: passID) { _, id in
            guard let id else { return }
            Task { await load(id) }
        }
        .task(id: expires) { await waitForExpiry() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            guard let passID else { return }
            qr = ""
            Task { await load(passID) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in
            captured = UIScreen.main.isCaptured
        }
    }

    private func remaining(at date: Date) -> Int? {
        guard qr.contains("<svg"), !captured else { return nil }
        return max(0, Int(expires.timeIntervalSince(date)))
    }

    private func prepare() async {
        error = await app.loadPasses() ?? ""
        if app.cars.isEmpty { _ = await app.loadCars() }
        let id = app.passes.first?.id
        if passID == id, let id { await load(id) }
        passID = id
    }

    private func waitForExpiry() async {
        let wait = expires.timeIntervalSinceNow
        guard wait > 0, wait < 400, let passID else { return }
        try? await Task.sleep(for: .seconds(wait))
        guard !Task.isCancelled else { return }
        await load(passID)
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
