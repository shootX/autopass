import SwiftUI
import UIKit

struct PackagesView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""
    @State private var carID: Int?
    @State private var offerID: Int?
    @State private var priceID: Int?
    @State private var busy = false
    @State private var qr = ""
    @State private var qrPassID: Int?
    @State private var qrExpires = Date.distantFuture
    @State private var qrCodeID: String?
    @State private var qrError = ""
    @State private var qrTicket = UUID()
    @State private var qrCaptured = UIScreen.main.isCaptured
    @State private var showQR = false
    @State private var checkout: CheckoutPage?
    @State private var removing: Int?
    @State private var notice = ""

    private var offer: CatalogOffer? { app.offers.first { $0.id == offerID } }
    /// No package is sold for a car whose body type waits: its card asks for the type instead.
    private var waitingCar: Car? { app.cars.first { $0.id == carID && $0.bodyStatus != .confirmed } }
    private var price: PriceOption? { offer?.prices.first { $0.id == priceID } }
    private var washOffers: [CatalogOffer] { app.offers.filter { $0.discount == nil } }
    private var discountOffers: [CatalogOffer] { app.offers.filter { $0.discount != nil } }
    private var w: Words { Words(lang: app.lang) }
    /// A company car gets its package from the company: only private cars are offered packages here.
    private var buyableCars: [Car] { app.cars.filter { $0.companyCar == nil } }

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
            } else if buyableCars.isEmpty {
                Note(text: w.companyOnlyCars, tone: .info)
            } else {
                section(app.text(.car))
                WrapLayout {
                    ForEach(buyableCars) { car in
                        Chip(title: displayPlate(car.plate), selected: car.id == carID) { carID = car.id }
                    }
                }
                if let waitingCar {
                    CarBodyCard(car: waitingCar)
                }
                if !washOffers.isEmpty {
                    section(w.washTitle)
                    ForEach(washOffers) { item in
                        optionCard(item)
                    }
                }
                if !discountOffers.isEmpty {
                    section(w.discountPackages)
                    ForEach(discountOffers) { item in
                        if let discount = item.discount {
                            DiscountOfferCard(offer: item, discount: discount, selected: item.id == offerID, lang: app.lang) { offerID = item.id }
                        }
                    }
                }
                // A discount package has one price, for its 30 days: no period to pick.
                if let offer, offer.discount == nil, !offer.prices.isEmpty {
                    section(w.period)
                    WrapLayout {
                        ForEach(offer.prices) { item in
                            Chip(title: "\(w.months(item.month)) · \(lariLabel(item.price))", selected: item.id == priceID) { priceID = item.id }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // No offers for this car (the server found no package for its body type): nothing to pay for.
            if !buyableCars.isEmpty, carID != nil, !app.offers.isEmpty {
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
            // The last car's offers must not stay payable for this car while its own load runs.
            app.offers = []
            offerID = nil
            Task {
                let failure = await app.loadOffers(carID: id) ?? ""
                // A newer car pick wins; drop this answer if the user moved on.
                guard carID == id else { return }
                // A car whose body type waits has no offers; its card says why.
                error = waitingCar == nil ? failure : ""
                offerID = app.offers.first?.id
            }
        }
        .onChange(of: waitingCar == nil) { _, confirmed in
            // The driver just confirmed the type on the card: now the car has offers.
            guard confirmed, let id = carID else { return }
            Task {
                error = await app.loadOffers(carID: id) ?? ""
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
            InAppCheckout(url: page.url) { paid in
                checkout = nil
                Task {
                    error = await app.loadPasses() ?? ""
                    if error.isEmpty {
                        if paid == false { error = app.text(.paymentFailed) }
                        else { notice = app.text(.paymentClosed) }
                    }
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
                    } else if !qrError.isEmpty {
                        Image(systemName: "qrcode")
                            .appFont(size: 64, weight: .regular)
                            .foregroundStyle(Theme.hairline)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .accessibilityHidden(true)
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
            if !qrError.isEmpty {
                Note(text: qrError, bad: true)
                if let qrPassID {
                    TextButton(title: w.retry) { Task { await refreshQR(qrPassID) } }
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
            await refreshQR(qrPassID)
        }
        .task(id: qr) { await watchForWash() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            guard showQR, let qrPassID else { return }
            qr = ""
            Task { await refreshQR(qrPassID) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in
            qrCaptured = UIScreen.main.isCaptured
        }
    }

    private func prepare() async {
        // Offers from the last visit may belong to another car.
        app.offers = []
        offerID = nil
        error = await app.loadPasses() ?? ""
        if app.cars.isEmpty { _ = await app.loadCars() }
        // The car picked on Home; one whose body type waits shows its card to confirm the type first.
        carID = buyableCars.first { $0.id == app.selectedCar?.id }?.id ?? buyableCars.first?.id
        if let carID {
            let failure = await app.loadOffers(carID: carID)
            if waitingCar == nil { error = failure ?? error }
        }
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
                let url = try await app.buyPackage(carID: carID, packageID: offer.id, month: price.month, renewal: false)
                checkout = CheckoutPage(url: url)
            } catch {
                self.error = app.describe(error)
            }
        }
    }

    /// Opens the code sheet for a package. A failure before the sheet is up shows on the page.
    private func openQR(_ id: Int) async {
        do {
            let code = try await app.qrSVG(passID: id)
            qrPassID = id
            show(code)
            showQR = true
        } catch {
            self.error = app.describe(error)
        }
    }

    /// A new code while the sheet is up (expiry, screenshot, Try again). A failure clears the old code and
    /// shows in the sheet with Try again, so a spent or ended code is never left on screen.
    private func refreshQR(_ id: Int) async {
        let mark = UUID()
        qrTicket = mark
        do {
            let code = try await app.qrSVG(passID: id)
            guard qrTicket == mark, showQR else { return }
            show(code)
        } catch {
            guard qrTicket == mark else { return }
            qr = ""
            qrCodeID = nil
            qrError = app.describe(error)
            // The server gives no code for a package past its end or used up: the page shows its real state.
            _ = await app.loadPasses()
            // Last: the expiry task may be the one running this, and a new `qrExpires` cancels it.
            qrExpires = .distantFuture
        }
    }

    private func show(_ code: QRCodeImage) {
        qr = code.svg
        qrExpires = code.expires
        qrCodeID = code.id
        qrError = ""
    }

    /// Same check as the QR tab: every few seconds asks whether the code on screen still works, so a wash
    /// takes it off at once instead of leaving a spent code until it expires.
    private func watchForWash() async {
        guard showQR, qr.contains("<svg"), let id = qrPassID else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, showQR, qr.contains("<svg"), qrPassID == id, qrExpires > Date() else { return }
            // nil: a server without this check; the code still renews when it expires.
            guard let state = await app.qrLive(passID: id, codeID: qrCodeID), !Task.isCancelled else { return }
            if state == .live { continue }
            qr = ""
            qrCodeID = nil
            if state == .replaced {
                // Taking the code back here would end the other phone's code: the driver taps Try again.
                qrExpires = .distantFuture
                qrError = w.qrOpenedElsewhere
                return
            }
            // Clearing `qr` above cancels this task (its id), and with it any request still running in it,
            // so the new count and the next code load in a task of their own.
            Task { await renewAfterWash(id) }
            return
        }
    }

    private func renewAfterWash(_ id: Int) async {
        _ = await app.loadPasses()
        if let pass = app.passes.first(where: { $0.id == id }), !pass.isOver, pass.hasWashes {
            await refreshQR(id)
        } else {
            // Used up or ended with this wash: nothing more to show.
            showQR = false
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
        let ended = pass.isOver
        return VStack(alignment: .leading, spacing: Theme.Space.s12) {
            HStack(alignment: .center, spacing: Theme.Space.s12) {
                SegmentedRing(
                    left: ended ? 0 : (pass.unlimited ? 1 : pass.left),
                    total: pass.unlimited ? 1 : max(pass.total, 1),
                    size: 44,
                    lineWidth: 5,
                    gap: 3,
                    remainingColor: Theme.navy,
                    usedColor: Theme.ringTrack,
                    showsLabel: false
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(pass.unlimited ? w.unlimited : w.washesLeftOf(ended ? 0 : pass.left, pass.total))
                        .textBodyStrong()
                        .foregroundStyle(Theme.ink)
                    Text("\(spokenDate(pass.start, lang: app.lang)) – \(spokenDate(pass.end, lang: app.lang))")
                        .textSecondary()
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: Theme.Space.s8)
                if !pass.plate.isEmpty { PlateView(plate: displayPlate(pass.plate)) }
            }
            if let discount = pass.discount {
                Tag(text: w.discountTag(discount), kind: .accent)
            }
            if ended {
                Tag(text: app.text(.expired), kind: .bad)
            } else if !pass.hasWashes {
                Tag(text: w.usedUpTag, kind: .bad)
            }
            HStack {
                if !ended, pass.hasWashes {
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
                        Text(BodyLabel.title(item.carType, app.lang))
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
