import SwiftUI

private enum ProfileRoute: Hashable {
    case cars, packages, points, vouchers, edit, notifications, phone, email, password, unlock, help
}

struct ProfileView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @Environment(\.openURL) private var openURL
    @State private var route: ProfileRoute?
    @State private var error = ""
    @State private var confirmLogout = false
    @State private var confirmDelete = false
    @State private var choosingLanguage = false

    private var w: Words { Words(lang: lang) }
    private var isManager: Bool { app.user?.isManager == true }

    var body: some View {
        NavigationStack {
            Screen {
                // Same title as the other tabs: large, on the left.
                Text(app.text(.profile))
                    .textLargeTitle()
                    .foregroundStyle(Theme.ink)
                    .padding(.top, Theme.Space.s16)
                header
                if !error.isEmpty { Note(text: error, bad: true) }
                if !isManager {
                    ListGroup {
                        ListRow(icon: "car", title: app.text(.cars), subtitle: w.carCount(app.cars.count), showsDivider: true) {
                            route = .cars
                        }
                        ListRow(icon: "drop", title: app.text(.packages), subtitle: packageLine, showsDivider: Features.shop) {
                            route = .packages
                        }
                        if Features.shop {
                            ListRow(icon: "star", title: app.text(.myPoints), subtitle: pointsLine, showsDivider: true) {
                                route = .points
                            }
                            ListRow(icon: "tag", title: app.text(.myVouchers)) {
                                route = .vouchers
                            }
                        }
                    }
                }
                SectionHeader(title: app.text(.settings))
                    .padding(.top, Theme.Space.s16)
                ListGroup {
                    ListRow(icon: "person", title: w.personalData, subtitle: personLine, showsDivider: true) {
                        route = .edit
                    }
                    ListRow(icon: "phone", title: w.changePhone, subtitle: spokenPhone(app.user?.phone ?? ""), showsDivider: true) {
                        route = .phone
                    }
                    ListRow(icon: "envelope", title: w.email, subtitle: emailLine, showsDivider: true) {
                        route = .email
                    }
                    ListRow(icon: "key", title: PasswordView.title(app.user?.hasPassword == true, w), subtitle: app.user?.hasPassword == true ? nil : w.pick("სურვილისამებრ, SMS კოდის გარდა", "Optional, besides the SMS code", "По желанию, кроме SMS-кода"), showsDivider: true) {
                        route = .password
                    }
                    ListRow(icon: AppLock.biometryIcon, title: w.pick("სწრაფი შესვლა", "Quick unlock", "Быстрый вход"), subtitle: app.lock.hasPin ? (app.lock.biometricsOn ? "PIN · \(AppLock.biometryName)" : "PIN") : nil, showsDivider: true) {
                        route = .unlock
                    }
                    ListRow(icon: "bell", title: w.notifications, showsDivider: true) {
                        route = .notifications
                    }
                    ListRow(icon: "globe", title: app.text(.language), trailing: Words.languageName(app.lang), showsDivider: true) {
                        choosingLanguage = true
                    }
                    ListRow(icon: "questionmark.circle", title: w.help, showsDivider: true) {
                        route = .help
                    }
                    ListRow(icon: "lock", title: app.text(.privacy)) {
                        openURL(Server.privacy)
                    }
                }
                ListGroup {
                    ListRow(icon: "rectangle.portrait.and.arrow.right", title: app.text(.logout), showsChevron: false, showsDivider: true) {
                        confirmLogout = true
                    }
                    ListRow(icon: "trash", title: app.text(.deleteAccount), subtitle: w.numberReleased, showsChevron: false, destructive: true) {
                        confirmDelete = true
                    }
                }
                .padding(.top, Theme.Space.s8)
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await load() }
            .navigationDestination(item: $route) { route in
                switch route {
                case .cars: CarsView()
                case .packages: PackagesView()
                case .points: PointsView()
                case .vouchers: VoucherHistoryView()
                case .edit: ProfileEditView()
                case .notifications: NotificationSettingsView()
                case .phone: ChangePhoneView()
                case .email: EmailView()
                case .password: PasswordView()
                case .unlock: QuickUnlockSettingsView()
                case .help: HelpView()
                }
            }
            .confirmationDialog(app.text(.language), isPresented: $choosingLanguage, titleVisibility: .visible) {
                ForEach(["ka", "en", "ru"], id: \.self) { code in
                    Button(Words.languageName(code)) { app.setLang(code) }
                }
                Button(app.text(.cancel), role: .cancel) {}
            }
            .confirmationDialog(app.text(.signOutTitle), isPresented: $confirmLogout, titleVisibility: .visible) {
                Button(app.text(.logout), role: .destructive) { Task { await app.logout() } }
                Button(app.text(.cancel), role: .cancel) {}
            }
            .confirmationDialog(app.text(.deleteConfirm), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(app.text(.deleteAccount), role: .destructive) { Task { await erase() } }
                Button(app.text(.cancel), role: .cancel) {}
            }
        }
    }

    private var header: some View {
        HStack(spacing: Theme.Space.s16) {
            Text(personInitials(app.user?.name ?? "", app.user?.surname ?? "", app.user?.phone ?? ""))
                .appFont(.title2, weight: .bold)
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(Theme.navy, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.user?.displayName ?? "")
                    .appFont(.title2, weight: .bold)
                    .foregroundStyle(Theme.ink)
                if let phone = app.user?.phone, !phone.isEmpty {
                    Text(spokenPhone(phone))
                        .textSecondary()
                        .foregroundStyle(Theme.ink2)
                }
            }
        }
        .padding(.top, Theme.Space.s16)
        .padding(.bottom, Theme.Space.s8)
        .accessibilityElement(children: .combine)
    }

    private var packageLine: String {
        // With several live packages, count them instead of describing one car's.
        let live = app.passes.filter { !$0.isOver }
        if live.count > 1 { return w.activePackages(live.count) }
        // The one live package, even when it is on another car than the selected one.
        guard let pass = live.first ?? app.selectedCar.flatMap({ app.bestPass(plate: $0.plate) }) else { return w.noPackage }
        let plate = displayPlate(pass.plate)
        let state = pass.isOver ? app.text(.expired) : pass.unlimited ? w.unlimited : w.washesLeftOf(pass.left, pass.total)
        return plate.isEmpty ? state : "\(plate) · \(state)"
    }

    private var emailLine: String {
        guard let email = app.user?.email, !email.isEmpty else { return w.noEmail }
        return app.user?.emailVerified == true ? email : "\(email) · \(w.notVerified)"
    }

    private var pointsLine: String {
        "\((app.user?.spendable ?? 0).formatted()) · \(app.text(.referrals))"
    }

    private var personLine: String {
        let name = [app.user?.name ?? "", app.user?.surname ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
        let sex: String
        switch app.user?.sex {
        case "male": sex = app.text(.male)
        case "female": sex = app.text(.female)
        default: sex = ""
        }
        return [name, sex].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func load() async {
        guard !isManager else { return }
        if app.cars.isEmpty { _ = await app.loadCars() }
        if app.passes.isEmpty { _ = await app.loadPasses() }
    }

    private func erase() async {
        do { try await app.deleteAccount() } catch { self.error = app.describe(error) }
    }
}

struct ProfileEditView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.appLanguage) private var lang
    @State private var name = ""
    @State private var surname = ""
    @State private var sex = ""
    @State private var error = ""
    @State private var notice = ""
    @State private var busy = false

    var body: some View {
        Screen {
            Entry(title: app.text(.name), text: $name)
            Entry(title: app.text(.surname), text: $surname)
            VStack(alignment: .leading, spacing: Theme.Space.s6) {
                Text(app.text(.sex))
                    .textBadge()
                    .foregroundStyle(Theme.muted)
                HStack(spacing: Theme.Space.s8) {
                    Chip(title: app.text(.male), selected: sex == "male") { sex = "male" }
                    Chip(title: app.text(.female), selected: sex == "female") { sex = "female" }
                }
            }
            if !notice.isEmpty { Note(text: notice) }
            if !error.isEmpty { Note(text: error, bad: true) }
            PrimaryButton(title: app.text(.save), loading: busy, action: save)
                .padding(.top, Theme.Space.s8)
        }
        .navigationTitle(Words(lang: lang).personalData)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onAppear(perform: fill)
    }

    private func fill() {
        name = app.user?.name ?? ""
        surname = app.user?.surname ?? ""
        sex = app.user?.sex ?? ""
    }

    private func save() {
        // The server keeps a name it has and refuses an empty one: clearing a filled field is said here,
        // instead of a "saved" over the old name that stays.
        let pairs: [(typed: String, saved: String)] = [(name, app.user?.name ?? ""), (surname, app.user?.surname ?? "")]
        let cleared = pairs.contains { pair in
            pair.typed.trimmingCharacters(in: .whitespaces).isEmpty && !pair.saved.trimmingCharacters(in: .whitespaces).isEmpty
        }
        if cleared {
            notice = ""
            error = Words(lang: lang).nameRequired
            return
        }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await app.saveProfile(name: name.trimmingCharacters(in: .whitespaces), surname: surname.trimmingCharacters(in: .whitespaces), sex: sex)
                notice = app.text(.saved)
                error = ""
            } catch {
                notice = ""
                self.error = app.describe(error)
            }
        }
    }
}
