import InvoicingKit
@preconcurrency import HotwireNative
import SafariServices
import SwiftUI
import UIKit

/// Owns the window's root: the tab bar of Hotwire Navigators, or the Access login before it (spec anmeldung-and-browse.md,
/// native-tabs.md).
/// Answers Invoicing's Basic Auth challenge with the native sheet, opens PDFs natively, holds an App-Mitteilung's target
/// until a page has loaded signed in (spec AM-3) or the Basic sheet is answered, and shows Widget-Zugang.
@MainActor
final class AppRouter: NSObject, @preconcurrency NavigatorDelegate {
    static let shared = AppRouter()

    private var window: UIWindow?
    private var tabBar: TabBarController?
    private var held = HeldTarget()
    private var submitting: Visitable?
    private var lastUser = ""
    /// Challenges waiting for the Basic sheet's answer: one answer covers them all.
    private var basicWaiting: [(URLSession.AuthChallengeDisposition, URLCredential?) -> Void] = []
    private var pathConfigurationReloaded = false
    private var preloader = TabPreloader()

    func attach(_ window: UIWindow) {
        self.window = window
        start(at: AppConfig.base)
    }

    /// A fresh tab bar on the home tab (the Dashboard): at launch and after the Access login (NT-7), from the stored Tab
    /// list, then `url` in its tab unless that is the home tab's own start.
    private func start(at url: URL) {
        let list = TabStore().load(or: .builtIn)
        preloader = TabPreloader()
        let isHome = list.root(of: url.path()) == list.home
        let tabBar = TabBarController(list: list, homeURL: isHome ? url : nil, navigatorDelegate: self)
        self.tabBar = tabBar
        window?.rootViewController = tabBar
        tabBar.startSelected()
        if !isHome { tabBar.show(url) }
    }

    /// A valid Tab list from Invoicing's hidden web navigation (NT-11, NT-12): stored when it is new, and the tab bar on
    /// screen rebuilt at once when it differs, keeping the tabs that stay with their pages (ADR 0004).
    func tabsArrived(_ list: TabList) {
        if TabStore().save(list) {
            log.info("tabs: new Tab list stored: \(list.tabs.map(\.path), privacy: .public)")
        }
        guard let tabBar, tabBar.list != list else { return }
        tabBar.update(list)
        tabBar.startSelected()  // the home tab, when the selected one is gone
        preloadNext()  // a new tab preloads
    }

    /// An App-Mitteilung's page: a new screen over the current one (spec AM-1). Held while the Access login or the
    /// Basic sheet is up, and until a page has loaded signed in (AM-3).
    func open(_ target: PushTarget) {
        let url = target.url(base: AppConfig.base)
        held.hold(url)  // the newest target, until its page has loaded: an older one never opens over it
        guard tabBar != nil, basicWaiting.isEmpty else {
            log.info("App-Mitteilung held: \(url.path(), privacy: .public)")
            return
        }
        log.info("App-Mitteilung opens \(url.path(), privacy: .public)")
        held.routed()
        closePresented { $0.show(url) }
    }

    /// A page a redirect or a file answer names: visited in the tab on screen, over what it shows.
    func route(_ url: URL) {
        closePresented { $0.activeNavigator.route(url) }
    }

    /// Closes what is presented over the page (a preview, Safari, Widget-Zugang), then does `then` with the tab bar.
    private func closePresented(then: @escaping (TabBarController) -> Void) {
        guard let tabBar else { return }
        FilePreview.clear()
        if tabBar.presentedViewController != nil {
            tabBar.dismiss(animated: false) { then(tabBar) }
        } else {
            then(tabBar)
        }
    }

    /// A file download met a login answer: reload as a cold boot, which meets Access (the route handler shows its
    /// login) or the Basic challenge (the native sheet) (spec DF-3).
    func reloadForLogin(of navigator: Navigator? = nil) {
        log.info("login answer: reloading the page as a cold boot")
        (navigator ?? tabBar?.activeNavigator)?.reload()
    }

    /// The Access login took over (first launch, or the Access session expired).
    func showLogin(_ url: URL) {
        guard !(window?.rootViewController is AccessLoginViewController) else { return }
        FilePreview.clear()
        tabBar = nil
        basicWaiting.forEach { $0(.cancelAuthenticationChallenge, nil) }
        basicWaiting = []
        window?.rootViewController = AccessLoginViewController(url: url) { [weak self] landed in
            guard let self else { return }
            FilePreview.lastLoginAnswer = nil
            // The held target stays until a page has loaded signed in, so it opens after the login (AM-3).
            held.routed()
            start(at: held.url ?? landed)
        }
    }

    /// An invoice PDF or mite export: download with the web view's cookies, preview natively (spec DF-1 to DF-4).
    func openFile(_ url: URL) {
        guard let presenter = topController() else { return }
        FilePreview.open(url, from: presenter)
    }

    /// Another site's page in a Safari sheet over the current page (spec AB-7). Not Hotwire's Safari handler: it first
    /// tries the URL as a universal link, which would open the site's own app.
    func openExternal(_ url: URL) {
        guard let presenter = topController() else { return }
        let safari = SFSafariViewController(url: url)
        safari.modalPresentationStyle = .pageSheet
        presenter.present(safari, animated: true)
    }

    /// Widget-Zugang as a sheet over whatever is on screen (spec WA-1). On the next turn of the run loop: at a cold
    /// launch the window's root has only just been set, and UIKit refuses a presentation before it is in the window.
    func showWidgetAccess() {
        DispatchQueue.main.async { [weak self] in
            guard let presenter = self?.topController(),
                  !(presenter is UIHostingController<WidgetAccessView>) else { return }
            let sheet = UIHostingController(rootView: WidgetAccessView())
            presenter.present(sheet, animated: true)
        }
    }

    /// A page rendered in `controller`, `landed` as the web view ended up. Only this proves the sign-in (spec AB-9): a
    /// visit that failed (500, no network) also reaches `requestDidFinish`.
    func pageRendered(landed: URL, in controller: UIViewController) {
        guard tabBar != nil, AppConfig.destination(of: landed) == .app else { return }
        // The first load of the server's path configuration ran before any login, so it got a redirect; the cookies
        // are in place now (spec path-configuration.md).
        if !pathConfigurationReloaded {
            pathConfigurationReloaded = true
            SceneDelegate.loadPathConfiguration()
        }
        Registrar.shared.signedInPageLoaded()
        preloader.pageRendered(in: tabPath(holding: controller))
        preloadNext()
    }

    /// The path of the tab whose stack holds `controller`.
    private func tabPath(holding controller: UIViewController) -> String? {
        tabBar?.navigator(holding: controller).flatMap { tabBar?.tab(of: $0)?.path }
    }

    /// Starts the next tab that has no page, one at a time, once a signed-in page has rendered, the selected tab's page
    /// has rendered or failed, and no App-Mitteilung or Basic sheet waits (NT-13, ADR 0004).
    private func preloadNext() {
        guard let tabBar,
              let path = preloader.next(tabs: tabBar.list.tabs.map(\.path), selected: tabBar.selectedNativeTab.path,
                                        loaded: tabBar.loadedPaths, holding: held.waiting || !basicWaiting.isEmpty)
        else { return }
        log.info("tabs: preloading \(path, privacy: .public)")
        tabBar.start(path)
    }

    private func topController() -> UIViewController? {
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    // MARK: NavigatorDelegate

    /// Every page is a `PageViewController` (`Hotwire.config.defaultViewController`); Hotwire pushes links and
    /// replaces the page for a redirect back to it (spec AB-6).
    /// A link or a form's answer that goes to a tab's root page switches to that tab and shows it there; every other
    /// visit is a push in the tab it was proposed in (`TabList.visit`, NT-2, NT-3), by the tab bar's own Tab list.
    func handle(proposal: VisitProposal, from navigator: Navigator) -> ProposalResult {
        guard let tabBar, !tabBar.isReplacingRoot, let source = tabBar.tab(of: navigator),
              case .showRoot(let tab, let popSource) = tabBar.list.visit(
                path: proposal.url.path(), from: source, stackEmpty: navigator.rootViewController.viewControllers.isEmpty,
                isFormAnswer: proposal.options.response != nil)
        else { return .accept }
        tabBar.showRoot(proposal.url, in: tab, response: proposal.options.response)
        if popSource { navigator.rootViewController.popToRootViewController(animated: false) }
        return .reject
    }

    func requestDidFinish(at url: URL) {
        guard tabBar != nil, AppConfig.destination(of: url) == .app,
              let target = held.pageLoaded(url, sheetUp: !basicWaiting.isEmpty) else {
            preloadNext()  // nothing to open: preloading may go on (it waited while a target was held)
            return
        }
        closePresented { $0.show(target) }  // an App-Mitteilung opens in its own tab (NT-6), not the one on screen
    }

    /// Invoicing's HTTP Basic Auth during a cold boot: ask once in the native sheet; the credential is used for this
    /// one answer only (`.none`), and Invoicing's `invoicing_auth` cookie carries the login from then on (spec AB-2,
    /// AB-3).
    func didReceiveAuthenticationChallenge(_ challenge: URLAuthenticationChallenge,
                                           completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        guard Anmeldung.isBasicChallenge(host: space.host, method: space.authenticationMethod, base: AppConfig.base),
              let presenter = topController() else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        log.info("Basic Auth challenge, previous failures \(challenge.previousFailureCount)")
        basicWaiting.append(completionHandler)
        guard basicWaiting.count == 1 else { return }  // the sheet is up already: its answer covers this one too
        BasicLoginView.present(on: presenter, user: lastUser, failed: challenge.previousFailureCount > 0) { [weak self] user, password in
            guard let self else { return }
            lastUser = user
            FilePreview.lastLoginAnswer = nil
            let credential = URLCredential(user: user, password: password, persistence: .none)
            let waiting = basicWaiting
            basicWaiting = []
            waiting.forEach { $0(.useCredential, credential) }
        }
    }

    /// Turbo's progress bar is the browser adapter's; under Hotwire Native a slow submit would show nothing (AB-6).
    func formSubmissionDidStart(to url: URL) {
        submitting = tabBar?.activeNavigator.activeNavigationController.topViewController as? Visitable
        submitting?.showVisitableActivityIndicator()
    }

    func formSubmissionDidFinish(at url: URL) {
        submitting?.hideVisitableActivityIndicator()
        submitting = nil
    }

    func visitableDidFailRequest(_ visitable: Visitable, error: HotwireNativeError, retryHandler: RetryBlock?) {
        // A Turbo visit (a fetch) that got 401 never sees the challenge: reload as a cold boot, which does (AB-5).
        if error.statusCode == 401 {
            reloadForLogin(of: tabBar?.navigator(holding: visitable.visitableViewController))
            return
        }
        let failed = tabPath(holding: visitable.visitableViewController)
        preloader.visitFailed(in: failed)
        ConnectionErrorView.present(on: visitable.visitableViewController, retry: retryHandler.map { retry in
            { [weak self] in
                self?.preloader.visitStarted(in: failed)  // no preload next to the retry
                retry()
            }
        })
        preloadNext()
    }
}

/// Decides every route with InvoicingKit's LinkPolicy (spec AB-1, AB-7, DF-1). Replaces Hotwire's default handlers:
/// the Access login would otherwise open in SFSafariViewController, which doesn't share the app's cookies.
struct LinkPolicyRouteHandler: RouteDecisionHandler {
    let name = "link-policy"

    func matches(proposal: VisitProposal, configuration: Navigator.Configuration) -> Bool { true }

    func handle(proposal: VisitProposal, configuration: Navigator.Configuration, navigator: Navigating) -> Router.Decision {
        let url = proposal.url
        switch AppConfig.destination(of: url) {
        case .app:
            return .navigate
        case .accessLogin:
            MainActor.assumeIsolated { AppRouter.shared.showLogin(url) }
        case .file:
            MainActor.assumeIsolated { AppRouter.shared.openFile(url) }
        case .external:
            switch url.scheme {
            case "https", "http": MainActor.assumeIsolated { AppRouter.shared.openExternal(url) }
            case "mailto", "tel": MainActor.assumeIsolated { UIApplication.shared.open(url) }
            default: break
            }
        }
        return .cancel
    }
}
