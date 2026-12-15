import Foundation

/// Invoicing's `/native/*` endpoints (contract: `docs/spec/README.md`, "Contract with Invoicing"). Builds the requests
/// and reads the answers; sending them with the web view's cookies is the app's job.
public struct NativeAPI: Sendable {
    public enum Environment: String, Sendable { case sandbox, production }

    public enum Result: Equatable, Sendable {
        case ok
        /// Access or Invoicing's Basic Auth answered instead of the endpoint (AB-11).
        case needsLogin
        case failed(Int?)
    }

    public let base: URL

    public init(base: URL) { self.base = base }

    /// The web view's user agent prefix (AB-12), read by Invoicing for version gates. `native-tabs/1` (NT-8) tells
    /// Invoicing the app has its own tab bar, so Invoicing hides its web navigation; builds without it keep the web bar.
    public static func userAgentPrefix(version: String) -> String { "Rechnungen-App; app-version: \(version); native-tabs/1;" }

    public func registerDevice(apnsToken: Data, environment: Environment) -> URLRequest {
        var request = URLRequest(url: URL(string: "/native/devices", relativeTo: base)!.absoluteURL, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = ["apns_token": apnsToken.hex, "environment": environment.rawValue]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: .sortedKeys)
        return request
    }

    /// Success only when Invoicing itself answered 2xx with JSON or no content. A redirect (to Access), an answer from
    /// another host, HTML, 401 (Basic Auth) or 403 all mean a login step is missing.
    public func classify(_ response: HTTPURLResponse?) -> Result {
        guard let response else { return .failed(nil) }
        if response.url?.host() != base.host() { return .needsLogin }
        let status = response.statusCode
        let isJSON = response.value(forHTTPHeaderField: "Content-Type")?.contains("json") ?? false
        switch status {
        case 204: return .ok
        case 200..<300: return isJSON ? .ok : .needsLogin
        case 300..<400, 401, 403: return isJSON ? .failed(status) : .needsLogin
        default: return .failed(status)
        }
    }

    /// A file counts only as a 200 from Invoicing that isn't HTML. A redirect is Invoicing's own "Kein PDF hinterlegt."
    /// when it points back into Invoicing (DF-2), else Access (redirects are not followed). Another host, 401, 403 or
    /// an HTML page mean a login step is missing (DF-3).
    public func classifyDownload(_ response: HTTPURLResponse?) -> Download {
        guard let response else { return .failed(nil) }
        if response.url?.host() != base.host() { return .needsLogin }
        let isHTML = response.value(forHTTPHeaderField: "Content-Type")?.lowercased().contains("html") ?? false
        switch response.statusCode {
        case 200 where !isHTML: return .ok
        case 300..<400:
            if let location = response.value(forHTTPHeaderField: "Location"),
               let target = URL(string: location, relativeTo: base)?.absoluteURL,
               LinkPolicy.destination(of: target, base: base) == .app {
                return .page(target)
            }
            return .needsLogin
        case 200, 401, 403: return .needsLogin
        case let status: return .failed(status)
        }
    }

    public enum Download: Equatable, Sendable {
        case ok
        /// Invoicing redirected to one of its pages instead (DF-2): show that page.
        case page(URL)
        case needsLogin
        case failed(Int?)
    }
}

extension Data {
    /// APNs tokens as lowercase hex, the form APNs providers send them in.
    public var hex: String { map { String(format: "%02x", $0) }.joined() }
}
