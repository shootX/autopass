import Foundation

enum APIError: Error {
    case network
    case unauthorized
    case conflict
    case resetRequired
    case server(String)
    case inviteUnavailable(String)
    /// 401 on a call made without a session, such as a wrong phone or password at sign-in.
    case rejected(String)
    /// 429: the server's rate limit (sign-in allows 5 tries a minute per phone).
    case tooManyAttempts
}

actor APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private var accessToken: String?
    private var refreshTask: Task<Void, Error>?

    private init() {
        let config = URLSessionConfiguration.default
        // The refresh cookie lives only in the Keychain. No cookie jar, so it is never written to disk in plain form.
        config.httpCookieStorage = nil
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 30
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: config)
        Self.dropLegacyCookies()
    }

    /// Older builds also kept `ap_refresh` in the shared cookie jar. The Keychain copy is the one in use.
    private static func dropLegacyCookies() {
        let storage = HTTPCookieStorage.shared
        for cookie in storage.cookies ?? [] where cookie.name == "ap_refresh" {
            storage.deleteCookie(cookie)
        }
    }

    func adopt(_ token: String) {
        accessToken = token
    }

    func send(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        authorized: Bool = true,
        didRefresh: Bool = false
    ) async throws -> JSON {
        let (data, http) = try await raw(path, method: method, body: body, authorized: authorized, cookie: false)
        if http.statusCode == 401, authorized, !didRefresh {
            try await refresh()
            return try await send(path, method: method, body: body, authorized: true, didRefresh: true)
        }
        let json = (try? JSON.parse(data)) ?? JSON([:])
        if json.bool("password_reset_required") == true {
            throw APIError.resetRequired
        }
        if http.statusCode == 401 {
            if !authorized { throw APIError.rejected(json.failureText ?? "") }
            throw APIError.unauthorized
        }
        if http.statusCode == 429 { throw APIError.tooManyAttempts }
        if http.statusCode == 409 { throw APIError.conflict }
        if path.hasPrefix("fleet-invites/"),
           let code = json.string("error_code"),
           (http.statusCode == 404 && code == "invite_gone") ||
           (http.statusCode == 422 && ["body_conflict", "plate_taken", "model_missing"].contains(code)) {
            throw APIError.inviteUnavailable(json.failureText ?? "")
        }
        if http.statusCode >= 400 || json.bool("success") == false {
            throw APIError.server(json.failureText ?? "")
        }
        if let token = json.string("access_token"), !token.isEmpty {
            accessToken = token
        }
        return json
    }

    func bytes(_ path: String, didRefresh: Bool = false) async throws -> (Data, HTTPURLResponse) {
        let (data, http) = try await raw(path, method: "GET", body: nil, authorized: true, cookie: false)
        if http.statusCode == 401, !didRefresh {
            try await refresh()
            return try await bytes(path, didRefresh: true)
        }
        if http.statusCode >= 400 {
            let json = (try? JSON.parse(data)) ?? JSON([:])
            if http.statusCode == 401 { throw APIError.unauthorized }
            if http.statusCode == 409 { throw APIError.conflict }
            throw APIError.server(json.failureText ?? "")
        }
        return (data, http)
    }

    func endSession() async {
        if accessToken != nil || KeychainStore.read() != nil {
            // This phone stops getting the account's pushes; the account's other phones keep theirs.
            let device: [String: Any]? = PushRegistration.deviceToken.map { ["apns_token": $0] }
            _ = try? await raw("refresh/logout", method: "POST", body: device, authorized: accessToken != nil, cookie: true)
        }
        accessToken = nil
        KeychainStore.clear()
        Self.dropLegacyCookies()
    }

    private func refresh() async throws {
        if let refreshTask {
            try await refreshTask.value
            return
        }
        let task = Task { try await self.rotate() }
        refreshTask = task
        defer { refreshTask = nil }
        try await task.value
    }

    private func rotate() async throws {
        var (data, http) = try await raw("refresh", method: "POST", body: nil, authorized: false, cookie: true)
        if http.statusCode == 409 {
            (data, http) = try await raw("refresh", method: "POST", body: nil, authorized: false, cookie: true)
        }
        // Only the server saying the session is over (401) signs out. A busy server (429), a server error (5xx)
        // or a refresh still racing another one (409) keeps the saved session for the next try.
        // 403 here: the company took the car away or blocked it (2026-12-18), so the session is over too.
        if http.statusCode == 401 || http.statusCode == 403 {
            accessToken = nil
            KeychainStore.clear()
            throw APIError.unauthorized
        }
        let json = (try? JSON.parse(data)) ?? JSON([:])
        guard (200..<300).contains(http.statusCode),
              json.bool("success") != false,
              let token = json.string("access_token"),
              !token.isEmpty else {
            throw APIError.network
        }
        accessToken = token
    }

    private func raw(
        _ path: String,
        method: String,
        body: [String: Any]?,
        authorized: Bool,
        cookie: Bool
    ) async throws -> (Data, HTTPURLResponse) {
        guard let url = Server.api(path) else {
            throw APIError.server("")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // The server answers in the language picked in the app, not the phone's.
        let lang = UserDefaults.standard.string(forKey: "autopass.lang") ?? "ka"
        let appLang = ["ka", "en", "ru"].contains(lang) ? lang : "ka"
        request.setValue(appLang, forHTTPHeaderField: "X-App-Lang")
        request.setValue(appLang, forHTTPHeaderField: "Accept-Language")
        if let body {
            do {
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
            } catch {
                throw APIError.server("")
            }
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if authorized, let accessToken, !accessToken.isEmpty {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        if cookie {
            request.httpShouldHandleCookies = false
            if let refresh = KeychainStore.read() {
                request.setValue("ap_refresh=\(refresh)", forHTTPHeaderField: "Cookie")
            }
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.network
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.network }
        capture(http)
        return (data, http)
    }

    private func capture(_ response: HTTPURLResponse) {
        // Case-insensitive, and several Set-Cookie headers arrive joined with ",", which `storeRefresh` stops at.
        if let header = response.value(forHTTPHeaderField: "Set-Cookie") {
            storeRefresh(header)
        }
    }

    private func storeRefresh(_ header: String) {
        guard let range = header.range(of: "ap_refresh=") else { return }
        let value = header[range.upperBound...].prefix { $0 != ";" && $0 != "," && !$0.isWhitespace }
        if value.isEmpty { KeychainStore.clear() } else { KeychainStore.save(String(value)) }
    }
}
