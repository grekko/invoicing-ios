import Foundation

/// What tapping an App-Mitteilung opens (spec AM-1, AM-2): its `path` if it can only be an Invoicing page, else the
/// Dashboard.
public enum PushTarget: Equatable, Sendable {
    case page(String)
    case dashboard

    public init(userInfo: [AnyHashable: Any]) {
        self = Self.validPath(userInfo["path"] as? String).map { .page($0) } ?? .dashboard
    }

    /// A path that can only resolve to Invoicing itself: starts with one "/", no backslash, no whitespace, no host.
    public static func validPath(_ path: String?) -> String? {
        guard let path, path.hasPrefix("/"), !path.hasPrefix("//"),
              !path.contains("\\"), !path.contains(where: \.isWhitespace),
              URLComponents(string: path)?.host == nil else { return nil }
        return path
    }

    public func url(base: URL) -> URL {
        let path = if case .page(let path) = self { path } else { "/" }
        return URL(string: path, relativeTo: base)!.absoluteURL
    }
}

/// The app's one outside link (spec WA-1, decision 9): `invoicing-ios://widget-access` opens Widget-Zugang.
public enum AppLink {
    public static let widgetAccess = URL(string: "invoicing-ios://widget-access")!

    public static func isWidgetAccess(_ url: URL) -> Bool {
        url.scheme == widgetAccess.scheme && url.host() == widgetAccess.host() && (url.path().isEmpty || url.path() == "/")
    }
}

/// An App-Mitteilung's page, held until a page has loaded signed in (spec AM-3): the newest wins, it opens once, and
/// not while the Basic sheet is up.
public struct HeldTarget: Equatable, Sendable {
    public private(set) var url: URL?
    /// The app has routed it: it is loading, so another page's load doesn't open it again.
    private var isRouted = false

    public init() {}

    /// Held and not routed yet: it opens once a page has loaded.
    public var waiting: Bool { url != nil && !isRouted }

    public mutating func hold(_ url: URL) {
        self.url = url
        isRouted = false
    }

    public mutating func routed() {
        isRouted = url != nil
    }

    /// A page finished loading signed in. Returns the held target when it must open now: not when that page was it or
    /// the target was routed already (a redirect can land it elsewhere), and not while Invoicing's sign-in page is up.
    public mutating func pageLoaded(_ loaded: URL, signInUp: Bool) -> URL? {
        guard let url else { return nil }
        if url == loaded || isRouted {
            self.url = nil
            isRouted = false
            return nil
        }
        guard !signInUp else { return nil }
        self.url = nil
        return url
    }
}
