import Foundation

/// The Rechnungs-Widget's request to `GET /api/v1/widget` (Invoicing ADR-021) and how it reads the answer (spec
/// widget.md). Sent from the extension with the tokens from the shared Keychain, never with the app's cookies.
public struct WidgetAPI: Sendable {
    public enum Outcome: Equatable, Sendable {
        case summary(WidgetSummary)
        /// No bearer token, 401 (wrong bearer token) or 403 (Access refused the service token): "Zugang fehlt" (RW-4).
        case needsAccess
        /// Offline, 429, 5xx, a redirect, HTML or another host: keep the last good figures (RW-5).
        case keepLast
    }

    public let base: URL

    public init(base: URL) { self.base = base }

    /// Nil without a bearer token: nothing is sent (RW-4). The service token goes along when both halves are stored.
    public func request(_ tokens: WidgetTokens) -> URLRequest? {
        guard let token = tokens.apiToken?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty else { return nil }
        var request = URLRequest(url: URL(string: "/api/v1/widget", relativeTo: base)!.absoluteURL, timeoutInterval: 15)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let service = tokens.serviceToken {
            request.setValue(service.id, forHTTPHeaderField: "CF-Access-Client-Id")
            request.setValue(service.secret, forHTTPHeaderField: "CF-Access-Client-Secret")
        }
        return request
    }

    /// Only an answer from the base URL's host counts; the caller doesn't follow redirects.
    public func outcome(data: Data?, response: URLResponse?) -> Outcome {
        guard let http = response as? HTTPURLResponse, http.url?.host() == base.host() else { return .keepLast }
        if http.statusCode == 401 || http.statusCode == 403 { return .needsAccess }
        let isJSON = http.value(forHTTPHeaderField: "Content-Type")?.contains("json") ?? false
        guard http.statusCode == 200, isJSON, let data, let summary = try? WidgetSummary.decode(data) else { return .keepLast }
        return .summary(summary)
    }
}
