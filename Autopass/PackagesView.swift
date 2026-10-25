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
    private var price: PriceOption? { offer?.prices.first { $0.id == priceID } }
    private var w: Words { Words(lang: app.lang) }

    var body: some View {
        Screen {
            VStack(alignment: .leading, spacing: Theme.Space.s4) {
                Text(app.text(.pickPackage))
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                Text(w.countAndPeriod)
                    .textSecondary()
                    .foregroundStyle(Theme.ink2)
            }
            if !error.isEmpty { Note(text: error, bad: true) }
            if !notice.isEmpty { Note(text: notice) }
            if !app.passes.isEmpty {
                section(w.myPackages)
                ForEach(app.passes) { pass in
                    passCard(pass)
                }
            }
            if app.cars.isEmpty {
                EmptyState(icon: "car", title: app.text(.noCars))
                    .padding(.top, Theme.Space.s16)
            } else {
                section(app.text(.car))
                WrapLayout {
                    ForEach(app.cars) { car in
                        Chip(title: displayPlate(car.plate), selected: car.id == carID) { carID = car.id }
                    }
                }
                if !app.offers.isEmpty {
                    section(w.washTitle)
                    ForEach(app.offers) { item in
                        optionCard(item)
                    }
                }
                if let offer, !offer.prices.isEmpty {
                    section(w.period)
                    WrapLayout {
                        ForEach(offer.prices) { item in
                            Chip(title: "\(w.months(item.month)) · \(lariLabel(item.price))", selected: item.id == priceID) { priceID = item.id }
                        }
                    }
                }
                Toggle(isOn: $renewal) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.text(.renewal))
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                        Text(w.renewalHint)
                            .textSecondary()
                            .foregroundStyle(Theme.muted)
                    }
                }
                .tint(Theme.navy)
                .padding(Theme.Space.s16)
                .card(Theme.Radius.list)
                .padding(.top, Theme.Space.s8)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !app.cars.isEmpty {
                PrimaryButton(title: price.map { w.pay(lariLabel($0.price)) } ?? app.text(.buy), loading: busy, action: buy)
                    .padding(.horizontal, Theme.Space.screen)
                    .padding(.top, Theme.Space.s22)
                    .padding(.bottom, Theme.Space.s8)
                    .background(
                        LinearGradient(colors: [Theme.background.opacity(0), Theme.background], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35))
                    )
            }
        }
        .navigationTitle(app.text(.packages))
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
            Text(app.text(.showQR))
                .textHero()
                .foregroundStyle(Theme.ink)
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
                        .textBadge()
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }
            }
            TextButton(title: app.text(.cancel)) { showQR = false }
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

    private func section(_ title: String) -> some View {
        SectionHeader(title: title)
            .padding(.top, Theme.Space.s16)
    }

    private func passCard(_ pass: WashPass) -> some View {
        let ended = PackagePlan.ended(pass.end)
        return VStack(alignment: .leading, spacing: Theme.Space.s12) {
            HStack(alignment: .center, spacing: Theme.Space.s12) {
                SegmentedRing(
                    left: ended ? 0 : pass.left,
                    total: max(pass.total, 1),
                    size: 44,
                    lineWidth: 5,
                    gap: 3,
                    remainingColor: Theme.navy,
                    usedColor: Theme.ringTrack,
                    showsLabel: false
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(w.washesLeftOf(ended ? 0 : pass.left, pass.total))
                        .textBodyStrong()
                        .foregroundStyle(Theme.ink)
                    Text("\(spokenDate(pass.start, lang: app.lang)) – \(spokenDate(pass.end, lang: app.lang))")
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: Theme.Space.s8)
                if !pass.plate.isEmpty { PlateView(plate: displayPlate(pass.plate)) }
            }
            if ended {
                Tag(text: app.text(.expired), kind: .bad)
            } else if pass.left == 0 {
                Tag(text: w.usedUpTag, kind: .bad)
            } else if pass.renewal {
                Tag(text: app.text(.renewal), kind: .accent)
            }
            HStack {
                if !ended, pass.left > 0 {
                    TextButton(title: w.showQR) { Task { await openQR(pass.id) } }
                }
                Spacer()
                TextButton(title: app.text(.remove), destructive: true) { removing = pass.id }
            }
        }
        .padding(Theme.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(Theme.Radius.option)
    }

    private func optionCard(_ item: CatalogOffer) -> some View {
        let selected = item.id == offerID
        let from = item.prices.map(\.price).min()
        return Button { offerID = item.id } label: {
            HStack(spacing: Theme.Space.s14) {
                SegmentedRing(
                    left: item.washes,
                    total: max(item.washes, 1),
                    size: 44,
                    lineWidth: 5,
                    gap: 3,
                    remainingColor: Theme.navy,
                    showsLabel: false
                )
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(w.washes(item.washes))
                        .textHero()
                        .foregroundStyle(Theme.ink)
                    if !item.carType.isEmpty {
                        Text(item.carType)
                            .textSecondary()
                            .foregroundStyle(Theme.muted)
                    }
                }
                Spacer(minLength: Theme.Space.s8)
                if let from {
                    Text(lariLabel(from))
                        .textHero()
                        .foregroundStyle(Theme.ink)
                }
            }
            .padding(Theme.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(Theme.Radius.option)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: Theme.Radius.option)
                        .strokeBorder(Theme.navy, lineWidth: 2)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.option))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
