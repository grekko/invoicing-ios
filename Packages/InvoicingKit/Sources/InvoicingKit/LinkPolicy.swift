import Foundation

/// Where a link opens (spec AB-1, AB-7, DF-1): Invoicing's pages in Hotwire, an invoice PDF or mite export in a
/// native preview, every other site in a Safari sheet inside the app.
public enum LinkPolicy {
    public enum Destination: Equatable, Sendable {
        case app
        /// A file the app downloads with its cookies and previews (`/invoices/:id/pdf`, `/invoices/:id/mite_export`).
        case file
        /// Another site: http(s) in a Safari sheet over the current page, `mailto:` and `tel:` in their system app.
        case external
    }

    public static func destination(of url: URL, base: URL) -> Destination {
        if sameOrigin(url, base) {
            if isFile(url.path()) { return .file }
            return .app
        }
        return .external
    }

    /// `/invoices/<id>/pdf` and `/invoices/<id>/mite_export` (Invoicing's `InvoicesController#pdf`, `#mite_export`).
    static func isFile(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0].isEmpty, parts[1] == "invoices",
              !parts[2].isEmpty, parts[2].allSatisfy(\.isNumber) else { return false }
        return parts[3] == "pdf" || parts[3] == "mite_export"
    }

    static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        a.scheme == b.scheme && a.host() == b.host() && a.port == b.port
    }
}
