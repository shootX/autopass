import SwiftUI
import UIKit
import UserNotifications

/// Push without a vendor SDK: the app asks for permission, hands the raw APNs token to the server
/// (`POST device/apns`) with the app's language, and the server sends to Apple itself.
final class PushAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { await PushRegistration.upload(token) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Simulator or no push entitlement: nothing to send, the app works without push.
    }

    /// Show the banner while the app is open too.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}

enum PushRegistration {
    static let tokenKey = "autopass.apnsToken"

    /// This phone's APNs token, if the system gave one.
    static var deviceToken: String? {
        UserDefaults.standard.string(forKey: tokenKey).flatMap { $0.isEmpty ? nil : $0 }
    }
    /// Called once the user is signed in: asks the first time, re-registers on later launches.
    @MainActor
    static func start() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
            if granted { UIApplication.shared.registerForRemoteNotifications() }
        case .authorized, .provisional, .ephemeral:
            UIApplication.shared.registerForRemoteNotifications()
        default:
            break
        }
    }

    static func upload(_ token: String) async {
        #if DEBUG
        let sandbox = true
        #else
        let sandbox = false
        #endif
        // The server writes the push in this language, so a change of language uploads the token again.
        let lang = UserDefaults.standard.string(forKey: "autopass.lang") ?? "ka"
        // Kept so signing out on this phone can tell the server to stop pushing here (other phones keep theirs).
        UserDefaults.standard.set(token, forKey: tokenKey)
        _ = try? await APIClient.shared.send("device/apns", method: "POST", body: ["token": token, "sandbox": sandbox, "lang": lang])
    }

    /// Whether the system lets the app show notifications at all (the profile says so next to the switches).
    static func systemAllowed() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }
}
