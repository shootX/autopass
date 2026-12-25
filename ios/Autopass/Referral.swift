import Foundation

/// The inviter's code from a referral link (`geocar://ref?code=XXXXX`, or the web link `/ref/XXXXX`),
/// kept until the new driver registers with it.
enum Referral {
    private static let key = "autopass.referralCode"

    static var code: String? {
        UserDefaults.standard.string(forKey: key)
    }

    static func remember(_ url: URL) {
        guard let code = parse(url) else { return }
        UserDefaults.standard.set(code, forKey: key)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func parse(_ url: URL) -> String? {
        let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var raw = parts?.queryItems?.first { $0.name == "code" }?.value
        if raw == nil, let index = url.pathComponents.firstIndex(of: "ref"), index + 1 < url.pathComponents.count {
            raw = url.pathComponents[index + 1]
        }
        let code = (raw ?? "").uppercased().filter { $0.isLetter || $0.isNumber }
        return code.count == 5 ? code : nil
    }
}
