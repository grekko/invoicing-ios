import InvoicingKit
import UIKit
import WebKit

/// The Access login (email one-time PIN) and Invoicing's own sign-in page (`/session/new`) in a plain web view on the
/// default data store, so the cookies they set are the ones the Hotwire web views and native requests use (spec AB-1,
/// AB-2). It replaces the whole tab bar (NT-7, NT-15). Done when the web view is on an Invoicing page that is not the
/// sign-in page. Turbo submits the sign-in form without a navigation (no `didFinish`) and pushes a visit's URL before
/// its answer, which may redirect back to the sign-in page: so a page counts when it has rendered, by Turbo's `turbo:load`.
final class LoginViewController: UIViewController, WKNavigationDelegate {
    private let url: URL
    private let done: (URL) -> Void
    private var finished = false
    private lazy var webView: WKWebView = {
        let configuration = WKWebViewConfiguration()
        let script = "document.addEventListener('turbo:load', () => window.webkit.messageHandlers.rendered.postMessage(location.href))"
        configuration.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        configuration.userContentController.add(RenderedHandler { [weak self] in self?.landed(URL(string: $0)) }, name: "rendered")
        return WKWebView(frame: .zero, configuration: configuration)
    }()

    init(url: URL, done: @escaping (URL) -> Void) {
        self.url = url
        self.done = done
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        webView.navigationDelegate = self
        #if DEBUG
        webView.isInspectable = true
        #endif
        view = webView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        webView.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let target = action.request.url, action.targetFrame?.isMainFrame ?? false else { return .allow }
        if AppConfig.destination(of: target) == .external {
            await UIApplication.shared.open(target)
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        landed(webView.url)
    }

    private func landed(_ landed: URL?) {
        guard let landed, AppConfig.destination(of: landed) == .app,
              !Anmeldung.isSignInPage(landed, base: AppConfig.base) else { return }
        finish(at: landed)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard !finished else { return }
        ConnectionErrorView.present(on: self) { [weak self] in
            guard let self else { return }
            webView.load(URLRequest(url: url))
        }
    }

    private func finish(at landed: URL) {
        guard !finished else { return }
        finished = true
        log.info("Login done at \(landed.path(), privacy: .public)")
        Task { await NativeClient.keepAccessCookie() }  // a no-op without the Access cookie
        done(AppConfig.destination(of: landed) == .app ? landed : AppConfig.base)
    }
}

/// Turbo's `turbo:load` from the page, without the content controller keeping the login screen alive.
private final class RenderedHandler: NSObject, WKScriptMessageHandler {
    let rendered: (String) -> Void
    init(_ rendered: @escaping (String) -> Void) { self.rendered = rendered }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        if let href = message.body as? String { rendered(href) }
    }
}
