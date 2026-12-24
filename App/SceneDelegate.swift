@preconcurrency import HotwireNative
import InvoicingKit
import UIKit
import WebKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        Self.configureHotwire()
        let window = UIWindow(windowScene: windowScene)
        self.window = window
        // Visible before anything routes: a visit routed while the window is hidden never starts (rails-hotwire-native ios.md).
        window.makeKeyAndVisible()
        AppRouter.shared.attach(window)
        // A cold launch from the widget's "Zugang fehlt" or the quick action (spec WA-1).
        openLinks(connectionOptions.urlContexts)
        if connectionOptions.shortcutItem?.type == Self.widgetAccessShortcut { AppRouter.shared.showWidgetAccess() }
    }

    func sceneDidBecomeActive(_ scene: UIScene) { Registrar.shared.appBecameActive() }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) { openLinks(contexts) }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem) async -> Bool {
        guard shortcutItem.type == Self.widgetAccessShortcut else { return false }
        AppRouter.shared.showWidgetAccess()
        return true
    }

    /// `UIApplicationShortcutItems` in project.yml.
    private static let widgetAccessShortcut = "widget-access"

    private func openLinks(_ contexts: Set<UIOpenURLContext>) {
        if contexts.contains(where: { AppLink.isWidgetAccess($0.url) }) { AppRouter.shared.showWidgetAccess() }
    }

    private static func configureHotwire() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        Hotwire.registerBridgeComponents([TabsComponent.self])  // before any web view: its user agent names them
        Hotwire.config.applicationUserAgentPrefix = NativeAPI.userAgentPrefix(version: version)
        Hotwire.config.makeCustomWebView = { configuration in
            let webView = WKWebView(frame: .zero, configuration: configuration)
            #if DEBUG
            webView.isInspectable = true
            #endif
            return webView
        }
        Hotwire.config.defaultViewController = { url in MainActor.assumeIsolated { PageViewController(url: url) } }
        Hotwire.config.defaultNavigationController = { MainActor.assumeIsolated { PageStack() } }
        Hotwire.registerRouteDecisionHandlers([LinkPolicyRouteHandler()])
        loadPathConfiguration()
    }

    /// The bundled copy first, then Invoicing's own (spec path-configuration.md).
    static func loadPathConfiguration() {
        Hotwire.loadPathConfiguration(from: [
            .file(Bundle.main.url(forResource: "path-configuration", withExtension: "json")!),
            .server(AppConfig.base.appending(path: "native/path_configuration/ios.json")),
        ])
    }
}

/// Every Navigator's stack. Hotwire calls `dismiss` on a tab's stack at every visit, meaning a modal of its own, and
/// UIKit hands the call to whoever presents: a tab preloading in the background closed Widget-Zugang over the tab bar
/// (ADR 0004, as depot-ios ADR 0010). So a stack closes only what it presented itself: not the app's sheets, which the
/// app closes, nor another tab's Hotwire modal. UIKit names the tab bar as the presenter of what a tab's stack
/// presents, so the stack remembers it.
final class PageStack: HotwireNavigationController {
    private weak var presentedHere: UIViewController?

    override func present(_ controller: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {
        presentedHere = controller
        super.present(controller, animated: flag, completion: completion)
    }

    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        guard let presentedHere, presentedViewController === presentedHere else {
            completion?()
            return
        }
        super.dismiss(animated: flag, completion: completion)
    }
}
