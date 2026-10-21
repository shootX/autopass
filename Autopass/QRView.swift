import SwiftUI
import UIKit

struct QRView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""
    @State private var passID: Int?
    @State private var qr = ""
    @State private var expires = Date.distantFuture
    @State private var captured = UIScreen.main.isCaptured
    @State private var ticket = UUID()

    private var pass: WashPass? { app.passes.first { $0.id == passID } }

    var body: some View {
        NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(app.text(.showQR))
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                if !error.isEmpty { Note(text: error, bad: true) }
                if app.passes.isEmpty {
                    Note(text: app.text(.empty))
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
                } else {
                    chips
                    qrStage
                    if let pass { info(pass) }
                    if let pass { washBar(pass) }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, Theme.Space.s8)
        }
        .background(Theme.foam)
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
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(app.passes) { item in
                    let on = item.id == passID
                    Button {
                        passID = item.id
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "car.fill")
                            Text(item.plate.isEmpty ? app.text(.packages) : item.plate)
                        }
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(on ? Theme.sageTint : Theme.field)
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var qrStage: some View {
        ZStack {
            Circle().fill(Color(red: 247 / 255, green: 251 / 255, blue: 234 / 255)).frame(width: 280, height: 280)
            Circle().fill(Color(red: 234 / 255, green: 244 / 255, blue: 214 / 255)).frame(width: 230, height: 230)
            ShieldBox {
                Group {
                    if captured {
                        Image(systemName: "eye.slash")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if qr.contains("<svg") {
                        SVGCode(svg: qr)
                    } else {
                        ProgressView()
                    }
                }
            }
            .frame(width: 176, height: 176)
            .padding(22)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 30))
            .shadow(color: Theme.ink.opacity(0.16), radius: 24, y: 12)
            if qr.contains("<svg"), !captured {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let left = max(0, Int(expires.timeIntervalSince(tick.date)))
                    Text(String(format: "%d:%02d", left / 60, left % 60))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .offset(y: 132)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 300)
    }

    private func info(_ pass: WashPass) -> some View {
        HStack(spacing: 10) {
            infoCell(app.text(.plate), pass.plate.isEmpty ? "—" : pass.plate)
            infoCell(app.text(.remaining), "\(pass.left)/\(pass.total)")
        }
    }

    private func infoCell(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
            Text(value)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(Theme.ink)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.field)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func washBar(_ pass: WashPass) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(app.text(.washesLeft))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.panelMuted)
                HStack(spacing: 4) {
                    ForEach(washMarks(total: pass.total, left: pass.left).indices, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 2.5)
                            .fill(washMarks(total: pass.total, left: pass.left)[index] ? Color.white : Color(red: 52 / 255, green: 65 / 255, blue: 58 / 255))
                            .frame(width: 18, height: 7)
                    }
                }
            }
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(pass.left)")
                    .font(.system(size: 26, weight: .heavy))
                Text(" / \(pass.total)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(red: 125 / 255, green: 135 / 255, blue: 127 / 255))
            }
            .foregroundStyle(.white)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Theme.ink)
        .clipShape(RoundedRectangle(cornerRadius: 20))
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
