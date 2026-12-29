import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @State private var animationDone = false
    @State private var splashVisible = true
    @State private var offerQuickUnlock = false

    var body: some View {
        ZStack {
            Group {
                switch app.phase {
                case .restoring:
                    splashBackdrop
                case .signedOut:
                    AuthView()
                case .ready:
                    MainView()
                case .offline:
                    offline
                }
            }
            // Under the lock screen the app stays drawn: VoiceOver must not read the plate, tabs or QR there.
            .accessibilityHidden(app.phase == .ready && app.lock.locked)
            if app.phase == .ready, app.lock.locked {
                LockView()
                    .transition(.opacity)
                    .zIndex(0.5)
            }
            if splashVisible {
                SplashView {
                    animationDone = true
                }
                .ignoresSafeArea()
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .onChange(of: animationDone) { _, _ in leaveSplashIfReady() }
        .onChange(of: app.phase) { _, _ in leaveSplashIfReady() }
        .environment(\.appLanguage, app.lang)
        .environment(\.font, .custom(AppFont.postScriptName(lang: app.lang, weight: .regular), size: 17, relativeTo: .body))
        // The splash and the sign-in screen sit on navy, so their status bar text is white.
        .preferredColorScheme(splashVisible || app.phase == .restoring || app.phase == .signedOut || (app.phase == .ready && app.lock.locked) ? .dark : .light)
        .task { await app.restore() }
        // The system's push question waits until the PIN offer is answered (and the app is unlocked):
        // asked at once, it covered the PIN setup screen.
        .task(id: pushMayAsk) {
            if pushMayAsk { await PushRegistration.start() }
        }
        // After the first sign-in: offer a PIN and Face ID / Touch ID, once.
        .task(id: app.phase) {
            if app.phase == .ready, !app.lock.hasPin, !app.lock.offered {
                try? await Task.sleep(for: .milliseconds(600))
                if app.phase == .ready, !app.lock.hasPin, !app.lock.offered { offerQuickUnlock = true }
            }
        }
        .fullScreenCover(isPresented: $offerQuickUnlock) {
            QuickUnlockSetupView()
                .environment(app)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: app.lock.enteredBackground()
            case .active: app.lock.becameActive()
            default: break
            }
        }
    }

    private var pushMayAsk: Bool {
        app.phase == .ready && !app.lock.locked && !offerQuickUnlock && (app.lock.hasPin || app.lock.offered)
    }

    private var splashBackdrop: some View {
        Color(red: 0x13 / 255, green: 0x3A / 255, blue: 0x6B / 255)
            .ignoresSafeArea()
    }

    private func leaveSplashIfReady() {
        guard splashVisible, animationDone, app.phase != .restoring else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            splashVisible = false
        }
    }

    private var offline: some View {
        ZStack {
            Theme.foam.ignoresSafeArea()
            VStack(spacing: 16) {
                Text(app.text(.offline))
                    .appFont(size: 20, weight: .bold)
                    .foregroundStyle(Theme.ink)
                Text(app.text(.network))
                    .foregroundStyle(Theme.muted)
                PrimaryButton(title: app.text(.retry)) {
                    Task { await app.restore(force: true) }
                }
                .padding(.horizontal, 22)
            }
        }
    }
}

#Preview("Splash") {
    SplashView(onFinished: {})
        .ignoresSafeArea()
        .preferredColorScheme(.light)
}

struct MainView: View {
    @Environment(AppModel.self) private var app
    /// Company invites the driver swiped away; the next app start asks again.
    @State private var postponed: Set<Int> = []

    /// A company car waiting for the driver's yes (never for a manager).
    private var invite: FleetInvite? {
        guard app.user?.isManager != true else { return nil }
        return app.fleetInvites.first { !postponed.contains($0.id) }
    }

    var body: some View {
        // The bar sits below the screen, not over it: pinned bottom buttons inside a
        // NavigationStack ended up under it when it was only a safe-area inset.
        VStack(spacing: 0) {
            screen
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            AppTabBar(items: items, selection: app.tab) { app.tab = $0 }
        }
        .background(Theme.background)
        .sheet(isPresented: Binding(get: { app.accountRestored }, set: { app.accountRestored = $0 })) {
            RestoredSheet()
        }
        // Closes by itself once answered: the invite leaves the list.
        .sheet(item: Binding(get: { invite }, set: { _ in })) { item in
            FleetInviteSheet(invite: item) { _ = postponed.insert(item.id) }
        }
    }

    @ViewBuilder
    private var screen: some View {
        Group {
            if app.user?.isManager == true {
                switch app.tab {
                case 0: ManagerAgendaView()
                case 1: ScannerScreen()
                default: ProfileView()
                }
            } else {
                switch app.tab {
                case 0: HomeView()
                case 1: BranchesView()
                case 2: QRView()
                case 3 where Features.shop: ShopView()
                default: ProfileView()
                }
            }
        }
    }

    private var items: [(icon: String, title: String)] {
        if app.user?.isManager == true {
            return [
                ("calendar", app.text(.agenda)),
                ("qrcode.viewfinder", app.text(.scan)),
                ("person", app.text(.profile)),
            ]
        }
        let shop: [(icon: String, title: String)] = Features.shop ? [("bag", app.text(.shop))] : []
        return [
            ("house", app.text(.home)),
            ("map", Words(lang: app.lang).branchesTitle),
            ("qrcode", "QR"),
        ] + shop + [("person", app.text(.profile))]
    }
}
