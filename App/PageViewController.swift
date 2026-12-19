@preconcurrency import HotwireNative
import UIKit
import WebKit

/// Every Invoicing page. Shows the page's `<title>` in the native bar: Hotwire reads it once at the render, when
/// WebKit may not have it yet (G-HUI-1). Tells the router when a page has rendered, the proof of a signed-in page.
final class PageViewController: HotwireWebViewController {
    private var titleObservation: NSKeyValueObservation?

    /// On iPad the top tab bar takes the bar's centre, so the title goes to the leading edge (ADR 0005).
    override init(url: URL) {
        super.init(url: url)
        if UIDevice.current.userInterfaceIdiom == .pad { navigationItem.style = .editor }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func visitableDidActivateWebView(_ webView: WKWebView) {
        super.visitableDidActivateWebView(webView)
        titleObservation = webView.observe(\.title) { [weak self] webView, _ in
            MainActor.assumeIsolated {
                guard let title = webView.title, !title.isEmpty else { return }
                self?.navigationItem.title = title
            }
        }
    }

    override func visitableWillDeactivateWebView() {
        titleObservation = nil
        super.visitableWillDeactivateWebView()
    }

    override func visitableDidRender() {
        super.visitableDidRender()
        if let landed = visitableView.webView?.url { AppRouter.shared.pageRendered(landed: landed, in: self) }
    }
}
