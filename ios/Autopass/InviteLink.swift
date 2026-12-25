import Foundation

/// The one-time sign-in link in a company invite SMS: `https://autopass.ge/i/<token>` (opens the app through
/// Universal Links) or `autopass://login?t=<token>` (the "open in app" button on that web page).
enum InviteLink {
    static func token(_ url: URL) -> String? {
        var raw: String?
        if url.scheme == "autopass", url.host == "login" {
            raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "t" }?.value
        } else if url.scheme == "https", url.host == Server.base.host || url.host == "autopass.ge" {
            let parts = url.pathComponents
            if parts.count == 3, parts[1] == "i" { raw = parts[2] }
        }
        guard let raw, (16...64).contains(raw.count),
              raw.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        return raw
    }
}
