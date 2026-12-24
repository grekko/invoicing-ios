import InvoicingKit
@preconcurrency import HotwireNative
import UIKit

/// The tab bar (spec native-tabs.md, ADRs 0002 to 0004): one Navigator per tab of the Tab list, so a tab keeps its own
/// stack while another shows. A new Tab list rebuilds it at once (`update`): a tab whose path stays keeps its Navigator
/// and pages. Only the first tab loads at launch, so only it meets the sign-in page; the others
/// load when first selected, or when the router preloads them. Not Hotwire's `HotwireTabBarController`: its `load`
/// makes every Navigator anew, which would lose every tab's pages (ADR 0004, as depot-ios ADR 0007).
@MainActor
final class TabBarController: UITabBarController, UITabBarControllerDelegate {
    private(set) var list: TabList
    private var navigators: [String: Navigator] = [:]  // by the tab's path
    private unowned let navigatorDelegate: NavigatorDelegate
    /// Set while `showRoot` routes a tab's root page: that visit is the answer to a root link, not another one.
    private(set) var isReplacingRoot = false

    /// `homeURL` is where the home tab (the Dashboard, always first) starts: its root, or the root with a query when the
    /// sign-in returned there.
    init(list: TabList, homeURL: URL? = nil, navigatorDelegate: NavigatorDelegate) {
        self.list = list
        self.navigatorDelegate = navigatorDelegate
        super.init(nibName: nil, bundle: nil)
        mode = .tabBar  // bottom bar on iPhone, top bar on iPad, no sidebar (ADR 0005)
        update(list, homeURL: homeURL)  // sets the delegate
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Shows `list`. A tab whose path stays keeps its Navigator, its pages and its selection; a new tab gets a Navigator
    /// that loads when first selected or preloaded; when the selected tab is gone the home tab is selected. The caller
    /// starts the selected tab (`startSelected`).
    func update(_ list: TabList, homeURL: URL? = nil) {
        let selected = selectedTab?.identifier
        self.list = list
        navigators = Dictionary(uniqueKeysWithValues: list.tabs.map { tab in
            (tab.path, navigators[tab.path] ?? Navigator(
                configuration: .init(name: tab.path, startLocation: tab == list.home ? homeURL ?? startURL(of: tab) : startURL(of: tab)),
                delegate: navigatorDelegate))
        })
        delegate = nil  // UIKit reports a selection while the tabs change: no tab starts before the router has routed
        defer { delegate = self }
        // Workaround for an iOS bug (27.3, iPhone Duo's side bar): a shown bar keeps the kept tabs' old places, so two tabs
        // are drawn on top of each other until a tap. `setTabs(_:animated:)` and `performBatchUpdates` do the same; a bar
        // hidden during the change is laid out anew. Nothing is drawn in between, so it doesn't flicker. Only where the
        // bar stands upright (taller than wide): on an ordinary iPhone hiding it moves a page scrolled to its end 49
        // points down, so its last row sits under the bar until the next swipe, and the bug isn't there.
        let sideBar = tabBar.bounds.height > tabBar.bounds.width
        isTabBarHidden = sideBar
        defer { isTabBarHidden = false }
        tabs = list.tabs.map { tab in
            let navigator = navigators[tab.path]!
            let item = tabs.first { $0.identifier == tab.path }
                ?? UITab(title: tab.title, image: nil, identifier: tab.path) { _ in navigator.rootViewController }
            item.title = tab.title
            item.image = UIImage(systemName: tab.icon)
            // VoiceOver kept the old title of a tab renamed in place (simulator, iOS 27.3); it reads this label.
            navigator.rootViewController.tabBarItem.accessibilityLabel = tab.title
            return item
        }
        selectedTab = tabs.first { $0.identifier == selected } ?? tabs.first
    }

    /// The Dashboard starts at the bare base URL, as the single Navigator did.
    private func startURL(of tab: NativeTab) -> URL {
        tab.path == "/" ? AppConfig.base : URL(string: tab.path, relativeTo: AppConfig.base)!.absoluteURL
    }

    /// The Navigator whose stack holds `controller`.
    func navigator(holding controller: UIViewController) -> Navigator? {
        navigators.values.first { $0.rootViewController.viewControllers.contains(controller) }
    }

    var selectedNativeTab: NativeTab { list.tabs.first { $0.path == selectedTab?.identifier } ?? list.home }

    var activeNavigator: Navigator { navigator(selectedNativeTab)! }

    func navigator(_ tab: NativeTab) -> Navigator? { navigators[tab.path] }

    func tab(of navigator: Navigator) -> NativeTab? { list.tabs.first { navigators[$0.path] === navigator } }

    /// The paths of the tabs that have a page (shown, routed or preloading).
    var loadedPaths: Set<String> {
        Set(navigators.filter { !$0.value.rootViewController.viewControllers.isEmpty }.keys)
    }

    /// Starts the tab `path` at its root, unless it has a page already (a preload, ADR 0004).
    func start(_ path: String) {
        navigators[path]?.start()
    }

    /// Starts the selected tab at its root, unless it has a page already.
    func startSelected() {
        start(selectedNativeTab.path)
    }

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
        startSelected()  // only loads a tab that never did
    }

    // MARK: UITabBarControllerDelegate

    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        startSelected()
    }

    /// NT-2: the selected tab tapped again pops its stack to the root, or scrolls the root to the top.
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
