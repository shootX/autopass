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
                .onOpenURL { url in Referral.remember(url) }
        }
    }
}
