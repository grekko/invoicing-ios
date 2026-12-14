import InvoicingKit
@preconcurrency import HotwireNative
import UIKit

/// The tab bar (spec native-tabs.md, ADR 0002): Dashboard, Kunden, Rechnungen, Einstellungen, one Navigator each, so a
/// tab keeps its own stack while another shows. Tabs load when first selected, so only the Dashboard meets the Access
/// and Basic Auth challenges at launch.
@MainActor
final class TabBarController: HotwireTabBarController {
    private var hotwireTabs: [TabArea: HotwireTab] = [:]
    /// Set while `showRoot` routes a tab's root page: that visit is the answer to a root link, not another one.
    private(set) var isReplacingRoot = false

    init(navigatorDelegate: NavigatorDelegate) {
        super.init(navigatorDelegate: navigatorDelegate, lazyLoadTabs: true)
    }

    func load() {
        let tabs = TabArea.allCases.map { area in
            HotwireTab(id: area.rawValue, title: area.title, image: UIImage(systemName: area.symbol), url: area.startURL)
        }
        hotwireTabs = Dictionary(uniqueKeysWithValues: zip(TabArea.allCases, tabs))
        load(tabs)
    }

    var selectedArea: TabArea { selectedTab.flatMap { TabArea(rawValue: $0.identifier) } ?? .dashboard }

    func navigator(_ area: TabArea) -> Navigator? { hotwireTabs[area].flatMap { navigator(for: $0) } }

    /// An entry point from outside the app (NT-6): its tab, then the page pushed there; a tab's root page replaces it.
    func show(_ url: URL) {
        let area = TabArea(path: url.path())
        if TabArea.root(of: url.path()) != nil { return showRoot(url, in: area) }
        select(area)
        navigator(area)?.route(url)
    }

    /// A link to a tab's root page, with or without a query (NT-3): that tab, back at its root, which shows `url`. A tab
    /// that never loaded gets `url` as its first page before it is selected, so selecting it doesn't load its root first.
    func showRoot(_ url: URL, in area: TabArea) {
        guard let navigator = navigator(area) else { return }
        let started = !navigator.rootViewController.viewControllers.isEmpty
        isReplacingRoot = true
        defer { isReplacingRoot = false }
        if started {
            selectedTab = tabs.first { $0.identifier == area.rawValue }
            navigator.rootViewController.dismiss(animated: false)
            navigator.rootViewController.popToRootViewController(animated: false)
            navigator.route(url, options: .init(action: .replace))
        } else {
            navigator.route(url)
            selectedTab = tabs.first { $0.identifier == area.rawValue }
        }
    }

    private func select(_ area: TabArea) {
        selectedTab = tabs.first { $0.identifier == area.rawValue }
        navigator(area)?.start()  // only loads a tab that never did
    }

    // MARK: UITabBarControllerDelegate

    /// NT-2: the selected tab tapped again pops its stack to the root, or scrolls the root to the top.
    @objc(tabBarController:shouldSelectTab:)
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard let area = TabArea(rawValue: tab.identifier), area == selectedArea, let navigator = navigator(area) else { return true }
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

extension TabArea {
    var title: String {
        switch self {
        case .dashboard: String(localized: "tab.dashboard", defaultValue: "Dashboard")
        case .customers: String(localized: "tab.customers", defaultValue: "Kunden")
        case .invoices: String(localized: "tab.invoices", defaultValue: "Rechnungen")
        case .settings: String(localized: "tab.settings", defaultValue: "Einstellungen")
        }
    }

    /// The Dashboard starts at the bare base URL, as the single Navigator did.
    var startURL: URL {
        self == .dashboard ? AppConfig.base : URL(string: rootPath, relativeTo: AppConfig.base)!.absoluteURL
    }

    var symbol: String {
        switch self {
        case .dashboard: "chart.bar"
        case .customers: "person.2"
        case .invoices: "doc.text"
        case .settings: "gearshape"
        }
    }
}
