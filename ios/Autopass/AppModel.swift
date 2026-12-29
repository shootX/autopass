import Foundation

enum Phase: Equatable {
    case restoring
    case signedOut
    case ready
    case offline
}

@MainActor
@Observable
final class AppModel {
    var lang: String
    var phase: Phase = .restoring
    var user: Account?
    var tab = 0
    var draftBranchID: Int?
    var selectedCarID: Int?
    var branches: [Branch] = []
    var cars: [Car] = []
    var visits: [Visit] = []
    var passes: [WashPass] = []
    var offers: [CatalogOffer] = []
    var offersCarID: Int?
    var vouchers: [ShopProduct] = []
    var ownedVouchers: [OwnedVoucher] = []
    var agenda: [Visit] = []
    /// Company cars waiting for the driver's yes; the main screen asks about the first one.
    var fleetInvites: [FleetInvite] = []
    /// The sign-in brought back an account deleted less than 90 days ago; the main screen says so once.
    var accountRestored = false
    /// PIN / Face ID quick unlock on this phone.
    let lock = AppLock()
    /// Why the last invite link didn't sign in; the sign-in screen shows it.
    var linkError = ""
    private var started = false

    init() {
        let stored = UserDefaults.standard.string(forKey: "autopass.lang") ?? "ka"
        lang = ["ka", "en", "ru"].contains(stored) ? stored : "ka"
    }

    func text(_ key: CopyKey) -> String {
        Copy.text(lang, key)
    }

    func setLang(_ code: String) {
        lang = code
        UserDefaults.standard.set(code, forKey: "autopass.lang")
        if phase == .ready { Task { await PushRegistration.start() } }
    }

    func describe(_ error: Error) -> String {
        switch error {
        case APIError.network:
            return text(.network)
        case APIError.unauthorized:
            guard phase == .ready else { return text(.errorGeneric) }
            Task { await forceSignOut() }
            return text(.sessionExpired)
        case APIError.conflict:
            return text(.conflict)
        case APIError.resetRequired:
            return text(.resetRequired)
        case APIError.tooManyAttempts:
            return Words(lang: lang).tooManyAttempts
        case APIError.server(let message), APIError.inviteUnavailable(let message), APIError.rejected(let message):
            if message == "expired" { return text(.qrExpired) }
            return message.isEmpty ? text(.errorGeneric) : message
        default:
            return text(.errorGeneric)
        }
    }

    func statusText(_ code: Int) -> String {
        switch code {
        case 1: return text(.confirmed)
        case 2: return text(.cancelled)
        case 3: return text(.done)
        case 4: return text(.expired)
        case 5: return text(.moved)
        default: return text(.pending)
        }
    }

    func restore(force: Bool = false) async {
        if started, !force { return }
        started = true
        guard KeychainStore.read() != nil else {
            phase = .signedOut
            return
        }
        phase = .restoring
        do {
            let json = try await APIClient.shared.send("me")
            user = Account(json["user"])
            fleetInvites = json["fleet_invites"]?.array.compactMap(FleetInvite.init) ?? []
        } catch APIError.unauthorized {
            await forceSignOut()
            return
        } catch APIError.resetRequired {
            await forceSignOut()
            return
        } catch {
            phase = .offline
            return
        }
        // Also after "Try again" on the offline screen: that path is still a cold start, so the PIN is asked
        // (2026-12-29 test: skipping it here opened the app without the PIN).
        if user != nil { lock.lockIfSet() }
        phase = user == nil ? .signedOut : .ready
    }

    /// Sign-in step 2 (no password since 2026-12-18): the one-time SMS code.
    func signIn(tempCode: String, code: String) async throws {
        let json = try await APIClient.shared.send(
            "auth/verify",
            method: "POST",
            body: ["temp_code": tempCode, "code": code],
            authorized: false
        )
        try await adopt(json)
        accountRestored = json.bool("restored") == true
    }

    /// Optional password sign-in (2026-12-26), next to the SMS code.
    func signIn(phone: String, password: String) async throws {
        let json = try await APIClient.shared.send(
            "login",
            method: "POST",
            body: ["phone": phone, "password": password],
            authorized: false
        )
        try await adopt(json)
        accountRestored = json.bool("restored") == true
    }

    /// The profile set a password: the server signed the other devices out and handed this one a fresh session.
    func passwordSet(_ json: JSON) {
        if let account = Account(json["user"]) { user = account }
    }

    /// The one-time link from a company invite SMS (autopass.ge/i/<token>). A phone that is already signed in
    /// keeps its session and ignores the link.
    func openInviteLink(_ token: String) async {
        guard phase != .ready else { return }
        linkError = ""
        do {
            let json = try await APIClient.shared.send("auth/link", method: "POST", body: ["token": token], authorized: false)
            try await adopt(json)
            accountRestored = json.bool("restored") == true
        } catch {
            linkError = describe(error)
            if phase == .restoring { phase = .signedOut }
        }
    }

    func logout() async {
        await forceSignOut()
    }

    func forceSignOut() async {
        await APIClient.shared.endSession()
        lock.reset()
        clearLists()
        user = nil
        tab = 0
        phase = .signedOut
    }

    /// Five wrong PINs: sign out and say why on the sign-in screen (it showed nothing before, 2026-12-29 test).
    func signOutAfterWrongPins() async {
        await forceSignOut()
        linkError = Words(lang: lang).pick(
            "PIN 5-ჯერ არასწორად შეიყვანეთ, ამიტომ აპიდან გამოხვედით. შედით თავიდან.",
            "The PIN was wrong 5 times, so you were signed out. Please sign in again.",
            "PIN введён неверно 5 раз, поэтому вы вышли из приложения. Войдите снова."
        )
    }

    func reloadMe() async {
        do {
            let json = try await APIClient.shared.send("me")
            user = Account(json["user"])
            fleetInvites = json["fleet_invites"]?.array.compactMap(FleetInvite.init) ?? []
        } catch {
            _ = describe(error)
        }
    }

    private func adopt(_ json: JSON) async throws {
        if let account = Account(json["user"]) {
            user = account
        } else {
            let me = try await APIClient.shared.send("me")
            user = Account(me["user"])
        }
        guard user != nil else { throw APIError.server(text(.errorGeneric)) }
        tab = 0
        started = true
        phase = .ready
    }

    private func clearLists() {
        branches = []
        cars = []
        visits = []
        passes = []
        offers = []
        vouchers = []
        ownedVouchers = []
        agenda = []
        fleetInvites = []
        draftBranchID = nil
        selectedCarID = nil
    }
}
