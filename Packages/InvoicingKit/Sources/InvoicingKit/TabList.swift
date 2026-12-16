import Foundation

/// One tab of the tab bar: a link of Invoicing's main navigation (spec native-tabs.md, ADR 0003).
public struct NativeTab: Codable, Hashable, Sendable {
    /// The link's text.
    public let title: String
    /// The tab's root page, a bare path (no query, no fragment, no trailing slash); also the tab's identifier.
    public let path: String
    /// An SF Symbol name.
    public let icon: String

    /// The symbol of a tab whose icon this iOS doesn't have.
    public static let fallbackIcon = "square.grid.2x2"

    public init(title: String, path: String, icon: String) {
        self.title = title
        self.path = path
        self.icon = icon
    }
}

/// The Tab list: the tabs of the tab bar, left to right (spec native-tabs.md NT-1, NT-11). Invoicing's hidden web
/// navigation sends it through the `tabs` bridge component; the app stores it and builds the tab bar from it at the
/// next launch, from a built-in list until one is stored.
public struct TabList: Codable, Equatable, Sendable {
    /// One to five tabs with distinct paths: a sixth would land behind iOS's own "Mehr" list, where its pages don't
    /// show (depot-ios ADR 0007).
    public let tabs: [NativeTab]

    public static let maxTabs = 5

    public init?(_ tabs: [NativeTab]) {
        guard (1...Self.maxTabs).contains(tabs.count), Set(tabs.map(\.path)).count == tabs.count else { return nil }
        self.tabs = tabs
    }

    /// A stored list passes the same check as a new one.
    public init(from decoder: Decoder) throws {
        let tabs = try decoder.container(keyedBy: CodingKeys.self).decode([NativeTab].self, forKey: .tabs)
        guard let list = TabList(tabs) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [CodingKeys.tabs], debugDescription: "invalid Tab list"))
        }
        self = list
    }

    /// The `tabs` bridge component's `connect` message (`{"tabs": [{"title", "path", "icon"}], "metadata": …}`), nil
    /// when the list is empty or any tab is invalid: a tab needs a title, a path to one of Invoicing's pages (relative,
    /// or absolute on `base`'s origin) and an icon. An icon `isSymbol` doesn't know becomes `NativeTab.fallbackIcon`.
    public init?(message: Data, base: URL, isSymbol: (String) -> Bool) {
        struct Message: Decodable { let tabs: [Tab] }
        struct Tab: Decodable { let title: String?, path: String?, icon: String? }
        guard let message = try? JSONDecoder().decode(Message.self, from: message) else { return nil }
        var tabs: [NativeTab] = []
        for tab in message.tabs {
            let title = tab.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let icon = tab.icon?.trimmingCharacters(in: .whitespaces) ?? ""
            guard !title.isEmpty, !icon.isEmpty, let path = tab.path, path.hasPrefix("/") || path.contains("://"),
                  let url = URL(string: path, relativeTo: base)?.absoluteURL,
                  LinkPolicy.destination(of: url, base: base) == .app else { return nil }
            tabs.append(NativeTab(title: title, path: Self.root(url.path()), icon: isSymbol(icon) ? icon : NativeTab.fallbackIcon))
        }
        self.init(tabs)
    }

    /// Where a page belongs when no other tab's root is above it: the tab of `/`, else the first.
    public var home: NativeTab { tabs.first { $0.path == "/" } ?? tabs[0] }

    /// The tab whose root `path` is (a query, a fragment or a trailing slash ignored), nil for any other page.
    public func root(of path: String) -> NativeTab? {
        let root = Self.root(path)
        return tabs.first { $0.path == root }
    }

    /// The tab an entry point from outside the app opens `path` in (NT-6): the tab with the longest root at or above
    /// `path`, every other page (history) in the home tab.
    public func tab(for path: String) -> NativeTab {
        let bare = Self.bare(path)
        return tabs.filter { $0.path != "/" && (bare == $0.path || bare.hasPrefix($0.path + "/")) }
            .max { $0.path.count < $1.path.count } ?? home
    }

    /// NT-3: what a visit proposed in the tab `source` becomes. A link to a tab's root page, or a form's answer that
    /// redirects to one, shows that page at the root of that tab; every other visit is a push in `source`. Not a tab's
    /// own start (its stack is empty). A form's answer that leaves its own tab also pops the page it came from, which
    /// the redirect made stale.
    public func visit(path: String, from source: NativeTab, stackEmpty: Bool, isFormAnswer: Bool) -> TabVisit {
        guard !stackEmpty, let tab = root(of: path) else { return .accept }
        return .showRoot(tab, popSource: isFormAnswer && tab != source)
    }

    /// The path without query, fragment or trailing slash; the bare base URL's empty path is `/`.
    static func root(_ path: String) -> String {
        var bare = bare(path)
        if bare.count > 1, bare.hasSuffix("/") { bare.removeLast() }
        return bare
    }

    private static func bare(_ path: String) -> String {
        let bare = String(path.prefix { $0 != "?" && $0 != "#" })
        return bare.isEmpty ? "/" : bare
    }
}

/// What the app does with a visit Turbo proposes (`TabList.visit`).
public enum TabVisit: Equatable, Sendable {
    case accept
    case showRoot(NativeTab, popSource: Bool)
}

/// The last valid Tab list Invoicing sent (NT-12), in UserDefaults: it is not secret.
public struct TabStore {
    static let key = "tabs"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// The stored list, or `builtIn` when none is stored or it can't be read.
    public func load(or builtIn: TabList) -> TabList {
        defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(TabList.self, from: $0) } ?? builtIn
    }

    /// Stores `list`; true when it differs from the stored one. The tab bar shows it from the next launch.
    @discardableResult
    public func save(_ list: TabList) -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(list), data != defaults.data(forKey: Self.key) else { return false }
        defaults.set(data, forKey: Self.key)
        return true
    }
}
