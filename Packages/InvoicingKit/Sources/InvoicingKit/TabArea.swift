import Foundation

/// The tab bar's four tabs, one per link of Invoicing's main navigation, left to right (spec native-tabs.md).
public enum TabArea: String, CaseIterable, Sendable {
    case dashboard, customers, invoices, settings

    /// The page the tab starts on; a link to it switches to the tab (NT-3).
    public var rootPath: String {
        switch self {
        case .dashboard: "/"
        case .customers: "/customers"
        case .invoices: "/invoices"
        case .settings: "/settings"
        }
    }

    /// The tab whose root `path` is (a query, a fragment or a trailing slash ignored), nil for any other page.
    public static func root(of path: String) -> TabArea? {
        var bare = Self.bare(path)
        if bare.count > 1, bare.hasSuffix("/") { bare.removeLast() }
        return allCases.first { $0.rootPath == bare }
    }

    /// The tab an entry point from outside the app opens `path` in (NT-6): the pages under a tab's root in that tab,
    /// every other page (history) in the Dashboard.
    public init(path: String) {
        let bare = Self.bare(path)
        self = Self.allCases.first { $0 != .dashboard && (bare == $0.rootPath || bare.hasPrefix($0.rootPath + "/")) }
            ?? .dashboard
    }

    /// NT-3: what a visit proposed in the tab `source` becomes. A link to a tab's root page, or a form's answer that
    /// redirects to one, shows that page at the root of that tab; every other visit is a push in `source`. Not a tab's
    /// own start (its stack is empty). A form's answer that leaves its own tab also pops the page it came from, which
    /// the redirect made stale.
    public static func visit(path: String, from source: TabArea, stackEmpty: Bool, isFormAnswer: Bool) -> TabVisit {
        guard !stackEmpty, let tab = root(of: path) else { return .accept }
        return .showRoot(tab, popSource: isFormAnswer && tab != source)
    }

    /// The path without query or fragment; the bare base URL's empty path is `/`.
    private static func bare(_ path: String) -> String {
        let bare = String(path.prefix { $0 != "?" && $0 != "#" })
        return bare.isEmpty ? "/" : bare
    }
}

/// What the app does with a visit Turbo proposes (`TabArea.visit`).
public enum TabVisit: Equatable, Sendable {
    case accept
    case showRoot(TabArea, popSource: Bool)
}
