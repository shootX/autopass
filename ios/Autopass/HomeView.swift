import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @State private var error = ""
    @State private var loaded = false

    private var car: Car? { app.selectedCar }

    private var plan: PackagePlan? {
        guard let plate = car?.plate, !plate.isEmpty else { return nil }
        return app.bestPass(plate: plate).map(PackagePlan.init)
    }

    var body: some View {
        NavigationStack {
            HomeScreen(
                greeting: greetingLine,
                points: app.user?.spendable ?? 0,
                carName: carName,
                plate: car?.plate ?? "",
                carImage: car?.image,
                plan: plan,
                company: car.flatMap { app.companyCar(plate: $0.plate) },
                companyOwned: car?.companyCar,
                // The plate, as on the QR tab: two cars of one model read the same by name ("Camry / Camry").
                cars: app.cars.map { ($0.id, displayPlate($0.plate).isEmpty ? $0.model : displayPlate($0.plate)) },
                selectedCarID: car?.id,
                branchName: branch?.name,
                branchAddress: branch?.address,
                onSelectCar: { id in app.selectedCarID = id },
                onQR: { app.tab = 2 },
                onBranches: { app.tab = 1 },
                isLoaded: loaded,
                loadFailed: !error.isEmpty
            )
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { error = await app.loadHome() ?? "" }
            .task {
                error = await app.loadHome() ?? ""
                loaded = true
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                // Above the content, not over it, with a way to try again.
                if !error.isEmpty {
                    HStack(spacing: Theme.Space.s8) {
                        Text(error)
                            .appFont(.subheadline, weight: .semibold)
                            .foregroundStyle(Theme.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        TextButton(title: Words(lang: app.lang).retry) {
                            Task { error = await app.loadHome() ?? "" }
                        }
                    }
                    .padding(.horizontal, Theme.Space.s16)
                    .background(Theme.dangerTint)
                }
            }
        }
    }

    /// A branch that is open now, else the first one. Not the nearest: the app does not ask for location.
    private var branch: Branch? {
        app.branches.first { $0.isOpen() == true } ?? app.branches.first
    }

    private var greetingLine: String {
        let hello = Copy.greeting(app.lang, Calendar.current.component(.hour, from: Date()))
        let first = app.user?.name ?? ""
        return first.isEmpty ? hello : "\(hello), \(first)"
    }

    private var carName: String {
        guard let car else { return "" }
        let title = [car.brand, car.model].filter { !$0.isEmpty }.joined(separator: " ")
        return title.isEmpty ? displayPlate(car.plate) : title
    }
}

struct HomeScreen: View {
    var greeting: String
    var points: Int
    var carName: String
    var plate: String
    var carImage: URL? = nil
    var plan: PackagePlan?
    /// A company car shows the company's washes in place of a package.
    var company: CompanyCar? = nil
    /// Set for every company car, also while its own older package is the one shown: no package is sold for it.
    var companyOwned: CompanyCar? = nil
    var cars: [(id: Int, title: String)] = []
    var selectedCarID: Int?
    var branchName: String?
    var branchAddress: String?
    var onSelectCar: (Int) -> Void = { _ in }
    var onQR: () -> Void = {}
    var onBranches: () -> Void = {}
    var isLoaded = true
    /// The last load failed (offline or server down) and nothing was cached to show.
    var loadFailed = false
    @State private var showDetail = false
    @State private var addCar = false
    @Environment(\.appLanguage) private var lang
    private var w: Words { Words(lang: lang) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.s16) {
                header
                if !isLoaded, carName.isEmpty, plan == nil, cars.isEmpty {
                    ProgressView()
                        .tint(Theme.navy)
                        .frame(maxWidth: .infinity, minHeight: 220)
                } else if carName.isEmpty, plan == nil, cars.isEmpty {
                    if loadFailed {
                        // Offline with nothing cached: say so, don't claim the driver has no cars.
                        EmptyState(
                            icon: "wifi.slash",
                            title: w.pick("ვერ ჩაიტვირთა", "Couldn't load", "Не удалось загрузить"),
                            message: w.pick("შეამოწმე ინტერნეტი და ჩამოწიე გასაახლებლად.", "Check your connection and pull down to refresh.", "Проверьте соединение и потяните вниз, чтобы обновить.")
                        )
                    } else {
                        EmptyState(
                            icon: "car",
                            title: w.key(.noCars),
                            message: w.pick("დაამატე ნომრით, რომ შეარჩიო პაკეტი და მიიღო QR კოდი.", "Add it by plate to pick a package and get a QR code.", "Добавьте по номеру, чтобы выбрать пакет и получить QR-код."),
                            actionTitle: w.key(.addCar)
                        ) { addCar = true }
                    }
                } else {
                    carBlock
                    if cars.count > 1 { carChips }
                    if let company {
                        CompanyCard(company: company)
                        if !company.blocksQR {
                            QRButton(action: onQR)
                        }
                    } else if let plan {
                        WashesCard(plan: plan, onDetails: opensDetail(plan) ? { showDetail = true } : nil)
                        notice(plan)
                        if plan.blocksQR {
                            packageLink(ctaTitle(plan))
                        } else {
                            QRButton(action: onQR)
                        }
                    } else if !carName.isEmpty, companyOwned == nil {
                        packageLink(w.key(.pickPackage))
                    }
                    tiles
                    branchCard
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.s12)
            .padding(.bottom, Theme.Space.s8)
        }
        .background(Theme.background)
        .navigationDestination(isPresented: $showDetail) {
            if let plan {
                PackageDetailView(plan: plan, onQR: onQR)
            }
        }
        .navigationDestination(isPresented: $addCar) {
            CarAddView()
        }
    }

    private func ctaTitle(_ plan: PackagePlan) -> String {
        if plan.isExpired {
            return plan.discountPercent == nil
                ? w.key(.pickPackage)
                : w.pick("განაახლე ულიმიტო", "Renew unlimited", "Продлить безлимит")
        }
        return w.pick("ახალი პაკეტი", "New package", "Новый пакет")
    }

    private func opensDetail(_ plan: PackagePlan) -> Bool {
        if case .unlimited = plan.kind, !plan.isExpired { return true }
        return false
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Theme.Space.s12) {
            AutopassLogo()
                .frame(width: 128)
            Spacer(minLength: Theme.Space.s8)
            if Features.shop {
                NavigationLink { PointsView() } label: {
                    HStack(spacing: Theme.Space.s6) {
                        Image(systemName: "star.fill")
                            .appFont(size: 14, weight: .bold)
                            .foregroundStyle(Theme.champagne)
                            .accessibilityHidden(true)
                        Text(points.formatted())
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.horizontal, Theme.Space.s14)
                    .frame(minHeight: 44)
                    .background(Theme.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
                    .sh1()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(w.pointsSpoken(points))
            }
        }
    }

    private var carBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s8) {
            Text(greeting)
                .textSecondary()
                .foregroundStyle(Theme.muted)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: Theme.Space.s8) {
                    Text(carName)
                        .textLargeTitle()
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    if !plate.isEmpty { PlateView(plate: displayPlate(plate)) }
                }
                VStack(alignment: .leading, spacing: Theme.Space.s6) {
                    Text(carName)
                        .textLargeTitle()
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    if !plate.isEmpty { PlateView(plate: displayPlate(plate)) }
                }
            }
            carPicture
        }
    }

    /// One photo that fills the whole card edge to edge, on a soft studio backdrop.
    private var carPicture: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card)
            .fill(LinearGradient(colors: [Theme.neutralFill, Theme.surface], startPoint: .top, endPoint: .bottom))
            .aspectRatio(2.08, contentMode: .fit)
            .overlay {
                AsyncImage(url: carImage ?? Theme.sedan) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else if phase.error != nil {
                        // Offline or a broken link: a drawn car instead of an empty gap.
                        Image(systemName: "car.side")
                            .appFont(size: 72, weight: .ultraLight)
                            .foregroundStyle(Theme.ringTrack)
                    } else {
                        ProgressView().tint(Theme.navy)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Theme.hairline, lineWidth: 1))
            .sh1()
            .padding(.top, Theme.Space.s8)
            .accessibilityHidden(true)
    }

    private var carChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Space.s8) {
                ForEach(cars, id: \.id) { item in
                    Chip(title: item.title, selected: item.id == selectedCarID) {
                        onSelectCar(item.id)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func notice(_ plan: PackagePlan) -> some View {
        if plan.isExpired {
            PlanNotice(
                tone: .danger,
                title: w.pick("პაკეტს ვადა გაუვიდა", "Your package has ended", "Срок пакета истёк"),
                message: plan.discountPercent == nil
                    ? w.pick("QR კოდი არ იმუშავებს, სანამ ახალ პაკეტს არ შეარჩევ.", "The QR code won't work until you pick a new package.", "QR-код не сработает, пока вы не выберете новый пакет.")
                    : w.pick("QR კოდი არ იმუშავებს, სანამ პაკეტს არ განაახლებ.", "The QR code won't work until you renew the package.", "QR-код не сработает, пока вы не продлите пакет.")
            )
        } else if plan.usedUp {
            PlanNotice(
                tone: .warning,
                title: w.pick("ყველა რეცხვა გამოიყენე", "You've used every wash", "Все мойки использованы"),
                message: w.pick(
                    "\(plan.total)-დან \(plan.total) რეცხვა გამოყენებულია. პაკეტი \(spokenDate(plan.end, lang: lang))-მდე მოქმედებს, მაგრამ QR კოდი აღარ იმუშავებს. რეცხვისთვის შეარჩიე ახალი პაკეტი.",
                    "All \(plan.total) washes are used. The package runs until \(spokenDate(plan.end, lang: lang)), but the QR code won't work. Pick a new package to wash again.",
                    "Использованы все \(plan.total) моек. Пакет действует до \(spokenDate(plan.end, lang: lang)), но QR-код не сработает. Выберите новый пакет."
                )
            )
        }
    }

    private func packageLink(_ title: String) -> some View {
        NavigationLink {
            PackagesView()
        } label: {
            Text(title)
                .appFont(.body, weight: .bold)
                .foregroundStyle(Theme.surface)
                .frame(maxWidth: .infinity)
                .frame(minHeight: Theme.Space.button)
                .background(Theme.navy, in: Capsule())
        }
        .buttonStyle(.plain)
        .floating()
    }

    private var tiles: some View {
        HStack(alignment: .top, spacing: Theme.Space.s10) {
            Button(action: onBranches) {
                tile(icon: "mappin", title: w.pick("ფილიალები", "Branches", "Филиалы"))
            }
            .buttonStyle(.plain)
            NavigationLink {
                if let plan, !plan.blocksQR {
                    PackageDetailView(plan: plan, onQR: onQR)
                } else if let companyOwned {
                    CompanyPackageView(company: companyOwned)
                } else {
                    PackagesView()
                }
            } label: {
                tile(icon: "drop", title: w.pick("პაკეტები", "Packages", "Пакеты"))
            }
            .buttonStyle(.plain)
        }
    }

    private func tile(icon: String, title: String) -> some View {
        VStack(spacing: Theme.Space.s8) {
            Image(systemName: icon)
                .appFont(size: 22, weight: .regular)
                .foregroundStyle(Theme.navy)
                .frame(height: 24)
                .accessibilityHidden(true)
            Text(title)
                .textBadge()
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 88)
        .card(Theme.Radius.list)
    }

    @ViewBuilder
    private var branchCard: some View {
        if let branchName, !branchName.isEmpty {
            Button(action: onBranches) {
                HStack(spacing: Theme.Space.s12) {
                    VStack(alignment: .leading, spacing: Theme.Space.s4) {
                        // TODO: say "უახლოესი" only after location sorting exists.
                        Text(w.key(.branch))
                            .textBadge()
                            .foregroundStyle(Theme.muted)
                        Text(branchName)
                            .textBodyStrong()
                            .foregroundStyle(Theme.ink)
                        if let branchAddress, !branchAddress.isEmpty {
                            Text(branchAddress)
                                .textSecondary()
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    Spacer(minLength: Theme.Space.s8)
                    ChevronMark()
                }
                .padding(Theme.Space.s16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
            .buttonStyle(.plain)
        }
    }
}



#Preview("Home count") {
    NavigationStack {
        HomeScreen(
            greeting: "დილა მშვიდობისა, ნიკა",
            points: 1240,
            carName: "Mercedes CLA",
            plate: "TB458AA",
            plan: .previewCount(),
            branchName: "Autopass · ვაკე",
            branchAddress: "ჭავჭავაძის 37"
        )
    }
    .preferredColorScheme(.light)
}

#Preview("Home unlimited") {
    NavigationStack {
        HomeScreen(
            greeting: "დილა მშვიდობისა, ნიკა",
            points: 1240,
            carName: "Mercedes CLA",
            plate: "TB458AA",
            plan: .previewUnlimited(),
            branchName: "Autopass · ვაკე",
            branchAddress: "ჭავჭავაძის 37"
        )
    }
    .preferredColorScheme(.light)
}
