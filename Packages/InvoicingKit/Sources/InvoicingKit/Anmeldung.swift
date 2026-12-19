import Foundation

/// The pure parts of the Anmeldung (spec anmeldung-and-browse.md): which page is Invoicing's own sign-in, and how long
/// the Access cookie lives.
public enum Anmeldung {
    /// Invoicing's own sign-in page (Rails 8 authentication): a page that loads, but is no signed-in page (AB-2, AM-3).
    public static func isSignInPage(_ url: URL, base: URL) -> Bool {
        url.host() == base.host() && url.path() == "/session/new"
    }

    /// The `exp` of a JWT such as `CF_Authorization`: the end of the Access session.
    public static func jwtExpiry(_ token: String) -> Date? {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = json["exp"] as? TimeInterval else { return nil }
        return Date(timeIntervalSince1970: exp)
    }
}
