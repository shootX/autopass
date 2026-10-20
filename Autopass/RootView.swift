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
        .preferredColorScheme(.light)
        .task { await app.restore() }
    }

    private var splash: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            RadialGradient(
                colors: [Theme.lime.opacity(0.55), Theme.lime.opacity(0)],
                center: UnitPoint(x: 0.5, y: 0.05),
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    MarkView().frame(width: 36, height: 36)
                    Text("autopass")
                        .font(.system(size: 28, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                }
                Text("\(app.text(.packages)) · QR")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
            .offset(y: -40)
        }
    }

    private var offline: some View {
        ZStack {
            Theme.foam.ignoresSafeArea()
            VStack(spacing: 16) {
                Text(app.text(.offline))
                    .font(.system(size: 20, weight: .bold))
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

struct MainView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack(alignment: .bottom) {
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
            Dock(items: items, selection: app.tab) { app.tab = $0 }
        }
        .background(Theme.foam)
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
            ("qrcode", app.text(.showQR)),
            ("bag", app.text(.shop)),
            ("person", app.text(.profile)),
        ]
    }
}
