import SwiftUI

@main
struct AutopassApp: App {
    @UIApplicationDelegateAdaptor(PushAppDelegate.self) private var pushDelegate
    @State private var app = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .tint(Theme.navy)
                .onOpenURL { url in
                    if let token = InviteLink.token(url) {
                        Task { await app.openInviteLink(token) }
                    } else {
                        Referral.remember(url)
                    }
                }
        }
    }
}
