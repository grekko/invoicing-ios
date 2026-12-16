import InvoicingKit
@preconcurrency import HotwireNative
import UIKit

/// The tab bar (spec native-tabs.md, ADRs 0002 and 0003): one Navigator per tab of the Tab list it was built with, so
/// a tab keeps its own stack while another shows. The list is fixed for this tab bar's life: one Invoicing sends later
/// shows from the next launch. Only the first tab loads at launch, so only it meets the Access and Basic Auth
/// challenges; the others load when first selected, or when the router preloads them (ADR 0004).
@MainActor
final class TabBarController: HotwireTabBarController {
    let list: TabList
    private var hotwireTabs: [NativeTab: HotwireTab] = [:]
    /// Set while `showRoot` routes a tab's root page: that visit is the answer to a root link, not another one.
    private(set) var isReplacingRoot = false

    init(list: TabList, navigatorDelegate: NavigatorDelegate) {
        self.list = list
        super.init(navigatorDelegate: navigatorDelegate, lazyLoadTabs: true)
    }

    /// `homeURL` is where the home tab (the Dashboard, always first) starts: its root, or the root with a query when the
    /// Access login returned there.
    func load(homeURL: URL? = nil) {
        let tabs = list.tabs.map { tab in
            HotwireTab(id: tab.path, title: tab.title, image: UIImage(systemName: tab.icon),
                       url: tab == list.home ? homeURL ?? startURL(of: tab) : startURL(of: tab))
        }
        hotwireTabs = Dictionary(uniqueKeysWithValues: zip(list.tabs, tabs))
        load(tabs)  // selects and starts the first tab, the home tab
    }

    /// The Dashboard starts at the bare base URL, as the single Navigator did.
    private func startURL(of tab: NativeTab) -> URL {
        tab.path == "/" ? AppConfig.base : URL(string: tab.path, relativeTo: AppConfig.base)!.absoluteURL
    }

    /// The Navigator whose stack holds `controller`.
    func navigator(holding controller: UIViewController) -> Navigator? {
        list.tabs.compactMap { navigator($0) }.first { $0.rootViewController.viewControllers.contains(controller) }
    }

    /// The paths of the tabs that have a page (shown, routed or preloading).
    var loadedPaths: Set<String> {
        Set(list.tabs.filter { !(navigator($0)?.rootViewController.viewControllers.isEmpty ?? true) }.map(\.path))
    }

    /// Starts the tab `path` at its root, unless it has a page already (a preload, ADR 0004).
    func start(_ path: String) {
        list.tabs.first { $0.path == path }.flatMap { navigator($0) }?.start()
    }

    var selectedNativeTab: NativeTab { list.tabs.first { $0.path == selectedTab?.identifier } ?? list.home }

    func navigator(_ tab: NativeTab) -> Navigator? { hotwireTabs[tab].flatMap { navigator(for: $0) } }

    func tab(of navigator: Navigator) -> NativeTab? { list.tabs.first { self.navigator($0) === navigator } }

    /// An entry point from outside the app (NT-6): its tab, then the page pushed there; a tab's root page replaces it.
    func show(_ url: URL) {
        if let root = list.root(of: url.path()) { return showRoot(url, in: root) }
        let tab = list.tab(for: url.path())
        select(tab)
        navigator(tab)?.route(url)
    }

    /// A visit to a tab's root page, with or without a query (NT-3): that tab, back at its root, which shows `url`. A
    /// form's answer brings the page Turbo already rendered (`response`, with Invoicing's flash, which a second fetch
    /// would not get again). A tab that never loaded gets `url` as its first page before it is selected, so selecting
    /// it doesn't load its root first.
    func showRoot(_ url: URL, in tab: NativeTab, response: VisitResponse? = nil) {
        guard let navigator = navigator(tab) else { return }
        let started = !navigator.rootViewController.viewControllers.isEmpty
        isReplacingRoot = true
        defer { isReplacingRoot = false }
        if started {
            select(tab)
            navigator.rootViewController.popToRootViewController(animated: false)
            navigator.route(url, options: .init(action: .replace, response: response))
        } else {
            navigator.route(url, options: .init(response: response))
            select(tab)
        }
    }

    private func select(_ tab: NativeTab) {
        selectedTab = tabs.first { $0.identifier == tab.path }
        navigator(tab)?.start()  // only loads a tab that never did
    }

    // MARK: UITabBarControllerDelegate

    /// NT-2: the selected tab tapped again pops its stack to the root, or scrolls the root to the top.
    @objc(tabBarController:shouldSelectTab:)
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard tab.identifier == selectedNativeTab.path, let navigator = navigator(selectedNativeTab) else { return true }
        let stack = navigator.rootViewController
        if stack.viewControllers.count > 1 {
            stack.popToRootViewController(animated: true)
        } else {
            let scrollView = navigator.session.webView.scrollView
            scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: true)
        }
        return false
    }
}
