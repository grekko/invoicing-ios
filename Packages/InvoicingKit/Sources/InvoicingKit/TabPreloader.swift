/// Preloads the other tabs' root pages one at a time, in tab order, once a signed-in page has rendered and the
/// selected tab's page has rendered or failed (spec NT-13, ADR 0004; as depot-ios's `TabPreloader`, its ADR 0009).
/// Tabs are named by their path. A tab that already has a page (the selected one, one a route or a tap started, or one
/// already preloaded) is skipped; a tab a new Tab list adds preloads too.
public struct TabPreloader: Equatable, Sendable {
    /// Tabs whose page has rendered signed in.
    private var rendered: Set<String> = []
    /// Tabs whose last visit failed: not loading any more, but no proof of sign-in either.
    private var settled: Set<String> = []
    private var inFlight: String?
    private var attempted: Set<String> = []

    public init() {}

    /// A signed-in page rendered in the tab `path`; the in-flight preload, if it was this tab, is done.
    public mutating func pageRendered(in path: String?) {
        guard let path else { return }
        rendered.insert(path)
        if path == inFlight { inFlight = nil }
    }

    /// A visit in the tab `path` failed. No proof of sign-in, but the tab no longer counts as loading; the in-flight
    /// preload, if it was this tab, is done, so the rest still preload.
    public mutating func visitFailed(in path: String?) {
        guard let path else { return }
        settled.insert(path)
        if path == inFlight { inFlight = nil }
    }

    /// A failed tab loads again ("Erneut versuchen"): it counts as loading until it renders or fails.
    public mutating func visitStarted(in path: String?) {
        guard let path else { return }
        settled.remove(path)
    }

    /// The next tab to preload, or nil while no page has rendered, the selected tab's page is still loading, an
    /// App-Mitteilung is `holding` to be routed (its tab would load twice), a preload is running, or every tab has a
    /// page or was tried.
    public mutating func next(tabs: [String], selected: String, loaded: Set<String>, holding: Bool = false) -> String? {
        // The tab bar rebuilt with a new Tab list: a dropped tab is no longer in flight, and one added again is new.
        attempted.formIntersection(tabs)
        if let current = inFlight, !tabs.contains(current) { inFlight = nil }
        guard !rendered.isEmpty, rendered.contains(selected) || settled.contains(selected), !holding, inFlight == nil,
              let tab = tabs.first(where: { !loaded.contains($0) && !attempted.contains($0) }) else { return nil }
        inFlight = tab
        attempted.insert(tab)
        return tab
    }
}
