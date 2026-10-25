import SwiftUI
import UIKit

struct PackagesView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""
    @State private var carID: Int?
    @State private var offerID: Int?
    @State private var priceID: Int?
    @State private var renewal = false
    @State private var busy = false
    @State private var qr = ""
    @State private var qrPassID: Int?
    @State private var qrExpires = Date.distantFuture
    @State private var qrCaptured = UIScreen.main.isCaptured
    @State private var showQR = false
    @State private var checkout: CheckoutPage?
    @State private var removing: Int?
    @State private var notice = ""

    private var offer: CatalogOffer? { app.offers.first { $0.id == offerID } }

    var body: some View {
        Screen {
                Text(app.text(.packages))
                    .appFont(size: 30, weight: .heavy)
                    .foregroundStyle(Theme.ink)
                if !error.isEmpty { Note(text: error, bad: true) }
                if !notice.isEmpty { Note(text: notice) }
                if app.passes.isEmpty { Note(text: app.text(.empty)) }
                ForEach(app.passes) { pass in
                    Card {
                        Text(pass.plate.isEmpty ? app.text(.packages) : pass.plate)
                            .appFont(size: 17, weight: .bold)
                        Text(Words(lang: app.lang).washesLeftOf(pass.left, pass.total))
                        Text("\(dayLabel(pass.start)) – \(dayLabel(pass.end))")
                            .foregroundStyle(Theme.muted)
                        HStack {
                            Button(app.text(.showQR)) { Task { await openQR(pass.id) } }
                                .buttonStyle(.plain)
                                .appFont(size: 15, weight: .bold)
                                .foregroundStyle(Theme.navy)
                            Spacer()
                            Button(app.text(.remove)) { removing = pass.id }
                                .buttonStyle(.plain)
                                .appFont(size: 15)
                                .foregroundStyle(Theme.danger)
                                .frame(minHeight: 44)
                        }
                    }
                }
                Text(app.text(.buy)).appFont(size: 18, weight: .heavy)
                if app.cars.isEmpty {
                    Note(text: app.text(.noCars))
                } else {
                    chips(app.cars.map { ($0.id, $0.plate) }, selected: carID) { carID = $0 }
                    chips(app.offers.map { ($0.id, "\($0.washes) \(app.text(.washes))") }, selected: offerID) { offerID = $0 }
                    chips((offer?.prices ?? []).map { ($0.id, "\($0.month) \(app.text(.month)) · \(lariLabel($0.price))") }, selected: priceID) { priceID = $0 }
                    Toggle(app.text(.renewal), isOn: $renewal).tint(Theme.navy)
                    PrimaryButton(title: app.text(.buy), loading: busy, action: buy)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .task { await prepare() }
            .onChange(of: carID) { _, id in
                guard let id else { return }
                Task {
                    let failure = await app.loadOffers(carID: id) ?? ""
                    // A newer car pick wins; drop this answer if the user moved on.
                    guard carID == id else { return }
                    error = failure
                    offerID = app.offers.first?.id
                }
            }
            .onChange(of: offerID) { _, _ in priceID = offer?.prices.first?.id }
            .sheet(isPresented: $showQR) { qrSheet }
            .confirmationDialog(
                app.text(.removePassConfirm),
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                titleVisibility: .visible
            ) {
                Button(app.text(.remove), role: .destructive) {
                    if let id = removing { Task { await remove(id) } }
                    removing = nil
                }
                Button(app.text(.cancel), role: .cancel) { removing = nil }
            }
            .fullScreenCover(item: $checkout) { page in
                InAppCheckout(url: page.url) {
                    checkout = nil
                    Task {
                        error = await app.loadPasses() ?? ""
                        notice = error.isEmpty ? app.text(.paymentClosed) : ""
                    }
                }
                .ignoresSafeArea()
            }
    }

    private var qrSheet: some View {
        VStack(spacing: 16) {
            Text(app.text(.showQR)).appFont(size: 20, weight: .bold)
            ShieldBox {
                Group {
                    if qrCaptured {
                        Image(systemName: "eye.slash")
                            .appFont(size: 28, weight: .bold)
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if qr.contains("<svg") {
                        SVGCode(svg: qr)
                    } else {
                        ProgressView()
                    }
                }
            }
            .frame(width: 220, height: 220)
            if qr.contains("<svg"), !qrCaptured {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let left = max(0, Int(qrExpires.timeIntervalSince(tick.date)))
                    Text(String(format: "%d:%02d", left / 60, left % 60))
                        .appFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.muted)
                }
            }
            Button(app.text(.cancel)) { showQR = false }.foregroundStyle(Theme.navy)
        }
        .padding(24)
        .presentationDetents([.medium])
        .task(id: qrExpires) {
            let wait = qrExpires.timeIntervalSinceNow
            guard showQR, wait > 0, wait < 400, let qrPassID else { return }
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, showQR else { return }
            await openQR(qrPassID)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            guard showQR, let qrPassID else { return }
            qr = ""
            Task { await openQR(qrPassID) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in
            qrCaptured = UIScreen.main.isCaptured
        }
    }

    private func prepare() async {
        error = await app.loadPasses() ?? ""
        if app.cars.isEmpty { _ = await app.loadCars() }
        carID = app.cars.first?.id
        if let carID { error = await app.loadOffers(carID: carID) ?? error }
        offerID = app.offers.first?.id
        priceID = offer?.prices.first?.id
    }

    private func buy() {
        guard let carID, let offer, let price = offer.prices.first(where: { $0.id == priceID }) else {
            error = app.text(.choose)
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                let url = try await app.buyPackage(carID: carID, washes: offer.washes, month: price.month, renewal: renewal)
                checkout = CheckoutPage(url: url)
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    private func openQR(_ id: Int) async {
        do {
            let code = try await app.qrSVG(passID: id)
            qrPassID = id
            qr = code.svg
            qrExpires = code.expires
            showQR = true
        } catch {
            self.error = app.describe(error)
        }
    }

    private func remove(_ id: Int) async {
        do { try await app.removePass(id) } catch { self.error = app.describe(error) }
    }

    private func chips(_ rows: [(Int, String)], selected: Int?, pick: @escaping (Int) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(rows, id: \.0) { row in
                    Button(row.1) { pick(row.0) }
                        .buttonStyle(.plain)
                        .appFont(size: 14, weight: .bold)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .foregroundStyle(Theme.ink)
                        .background(row.0 == selected ? Theme.sageTint : Theme.field)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
}

struct SVGCode: View {
    let svg: String

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            if let path = qrVector(svg, size: size) {
                context.fill(path, with: .color(Theme.ink), style: FillStyle(eoFill: true))
            }
        }
        .background(Color.white)
    }
}

private func qrVector(_ svg: String, size: CGSize) -> Path? {
    guard let data = svgAttribute(svg, "d"), !data.isEmpty else { return nil }
    let board = svgBoard(svg)
    let scale = svgScale(svg)
    let shift = svgShift(svg)
    let fit = min(size.width, size.height) / board
    var path = Path()
    var index = data.startIndex
    func skip() {
        while index < data.endIndex, " \n\t\r,".contains(data[index]) {
            index = data.index(after: index)
        }
    }
    func number() -> CGFloat? {
        skip()
        guard index < data.endIndex else { return nil }
        var raw = ""
        if data[index] == "-" || data[index] == "+" {
            raw.append(data[index])
            index = data.index(after: index)
        }
        var dot = false
        var digit = false
        while index < data.endIndex {
            let char = data[index]
            if char.isNumber {
                raw.append(char)
                digit = true
                index = data.index(after: index)
            } else if char == ".", !dot {
                raw.append(char)
                dot = true
                index = data.index(after: index)
            } else {
                break
            }
        }
        guard digit, let value = Double(raw) else { return nil }
        return CGFloat(value)
    }
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: (x + shift.x) * scale * fit, y: (y + shift.y) * scale * fit)
    }
    while index < data.endIndex {
        skip()
        guard index < data.endIndex else { break }
        let command = data[index]
        if command.isLetter {
            index = data.index(after: index)
        }
        switch command {
        case "M", "m":
            guard let x = number(), let y = number() else { return path.isEmpty ? nil : path }
            path.move(to: point(x, y))
        case "L", "l":
            guard let x = number(), let y = number() else { return path.isEmpty ? nil : path }
            path.addLine(to: point(x, y))
        case "Z", "z":
            path.closeSubpath()
        default:
            return path.isEmpty ? nil : path
        }
    }
    return path.isEmpty ? nil : path
}

private func svgAttribute(_ svg: String, _ name: String) -> String? {
    guard let regex = try? NSRegularExpression(pattern: "\(name)=\"([^\"]+)\"") else { return nil }
    let range = NSRange(svg.startIndex..., in: svg)
    guard let match = regex.firstMatch(in: svg, range: range), let slice = Range(match.range(at: 1), in: svg) else { return nil }
    return String(svg[slice])
}

private func svgBoard(_ svg: String) -> CGFloat {
    guard let box = svgAttribute(svg, "viewBox") else { return 300 }
    let parts = box.split { $0 == " " || $0 == "," }.compactMap { Double($0) }
    guard parts.count == 4, parts[2] > 0 else { return 300 }
    return CGFloat(parts[2])
}

private func svgScale(_ svg: String) -> CGFloat {
    guard let regex = try? NSRegularExpression(pattern: #"scale\(\s*([0-9.]+)\s*\)"#),
          let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
          let slice = Range(match.range(at: 1), in: svg),
          let value = Double(svg[slice]), value > 0 else { return 1 }
    return CGFloat(value)
}

private func svgShift(_ svg: String) -> CGPoint {
    guard let regex = try? NSRegularExpression(pattern: #"translate\(\s*(-?[0-9.]+)\s*,\s*(-?[0-9.]+)\s*\)"#),
          let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
          let xRange = Range(match.range(at: 1), in: svg),
          let yRange = Range(match.range(at: 2), in: svg),
          let x = Double(svg[xRange]),
          let y = Double(svg[yRange]) else { return .zero }
    return CGPoint(x: x, y: y)
}
