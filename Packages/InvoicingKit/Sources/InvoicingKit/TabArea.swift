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
        self = Self.allCases.last { $0 != .dashboard && (bare == $0.rootPath || bare.hasPrefix($0.rootPath + "/")) }
            ?? .dashboard
    }

    /// NT-3: the tab a link to `path` switches to, or nil when it is a visit in the tab it was tapped in. Not a tab's
    /// own start (its stack is empty).
    public static func switchTarget(path: String, stackEmpty: Bool) -> TabArea? {
        stackEmpty ? nil : root(of: path)
    }

    /// The path without query or fragment; the bare base URL's empty path is `/`.
    private static func bare(_ path: String) -> String {
        let bare = String(path.prefix { $0 != "?" && $0 != "#" })
        return bare.isEmpty ? "/" : bare
    }
}
