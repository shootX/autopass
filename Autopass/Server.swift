import Foundation

/// The one place that knows the backend address.
/// Debug builds can point at another server with the `AUTOPASS_SERVER` environment variable
/// (Edit Scheme › Run › Arguments), for example `https://staging.socialsave.cc`.
enum Server {
    static let base: URL = {
        #if DEBUG
        if let raw = ProcessInfo.processInfo.environment["AUTOPASS_SERVER"],
           let url = URL(string: raw.trimmingCharacters(in: CharacterSet(charactersIn: "/"))),
           url.scheme == "https" {
            return url
        }
        #endif
        return URL(string: "https://wash.socialsave.cc")!
    }()

    static var origin: String { base.absoluteString }
    static var privacy: URL { base.appending(path: "privacy") }
    static var sedan: URL { base.appending(path: "v4/car-sedan.webp") }

    static func api(_ path: String) -> URL? {
        let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return URL(string: "\(origin)/api/\(trimmed)")
    }
}
