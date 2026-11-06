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
    var tickets: [ShopProduct] = []
    var ticketArchive: [ShopProduct] = []
    var ownedVouchers: [OwnedVoucher] = []
    var ownedTickets: [OwnedTicket] = []
    var agenda: [Visit] = []
    /// Company cars waiting for the driver's yes; the main screen asks about the first one.
    var fleetInvites: [FleetInvite] = []
    /// The sign-in brought back an account deleted less than 90 days ago; the main screen says so once.
    var accountRestored = false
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
        phase = user == nil ? .signedOut : .ready
    }

    func login(phone: String, password: String) async throws {
        let json = try await APIClient.shared.send(
            "login",
            method: "POST",
            body: ["phone": phone, "password": password],
            authorized: false
        )
        try await adopt(json)
        accountRestored = json.bool("restored") == true
    }

    func finishRegistration(setupToken: String, password: String) async throws {
        let json = try await APIClient.shared.send(
            "register/set_password",
            method: "POST",
            body: ["setup_token": setupToken, "password": password],
            authorized: false
        )
        try await adopt(json)
    }

    func logout() async {
        await forceSignOut()
    }

    func forceSignOut() async {
        await APIClient.shared.endSession()
        clearLists()
        user = nil
        tab = 0
        phase = .signedOut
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
        tickets = []
        ticketArchive = []
        ownedVouchers = []
        ownedTickets = []
        agenda = []
        fleetInvites = []
        draftBranchID = nil
        selectedCarID = nil
    }
}
