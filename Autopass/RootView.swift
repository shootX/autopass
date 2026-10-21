import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Group {
            switch app.phase {
            case .restoring:
                splash
            case .signedOut:
                AuthView()
            case .ready:
                MainView()
            case .offline:
                offline
            }
        }
        .environment(\.appLanguage, app.lang)
        .environment(\.font, .custom(AppFont.postScriptName(lang: app.lang, weight: .regular), size: 17, relativeTo: .body))
        .preferredColorScheme(.light)
        .task { await app.restore() }
    }

    private var splash: some View {
        SplashMark()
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
    SplashMark()
        .preferredColorScheme(.light)
}

struct SplashMark: View {
    @State private var shown = false

    var body: some View {
        ZStack {
            Theme.navy.ignoresSafeArea()
            AutopassLogo(onNavy: true)
                .frame(width: 220)
                .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(.easeIn(duration: 0.7)) { shown = true }
        }
    }
}

struct MainView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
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
                case 3: ShopView()
                default: ProfileView()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .safeAreaInset(edge: .bottom, spacing: 36) {
            FloatingTabBar(items: items, selection: app.tab) { app.tab = $0 }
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
        return [
            ("house", app.text(.home)),
            ("map", app.text(.branches)),
            ("qrcode", "QR"),
            ("bag", app.text(.shop)),
            ("person", app.text(.profile)),
        ]
    }
}
