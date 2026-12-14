import SwiftUI
import UIKit

/// Shown when a page can't load (spec AB-10), with the approved copy instead of Hotwire's default.
struct ConnectionErrorView: View {
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(String(localized: "error.offline.title", defaultValue: "Keine Verbindung"), systemImage: "wifi.exclamationmark")
        } description: {
            Text(String(localized: "error.offline.body", defaultValue: "Rechnungen ist nicht erreichbar."))
        } actions: {
            Button(String(localized: "error.retry", defaultValue: "Erneut versuchen"), action: retry)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    @MainActor
    static func present(on controller: UIViewController, retry: (() -> Void)?) {
        controller.children.filter { $0 is UIHostingController<ConnectionErrorView> }.forEach { $0.removeFromParent(); $0.view.removeFromSuperview() }
        var host: UIHostingController<ConnectionErrorView>?
        host = UIHostingController(rootView: ConnectionErrorView {
            host?.view.removeFromSuperview()
            host?.removeFromParent()
            retry?()
        })
        guard let host else { return }
        controller.addChild(host)
        host.view.frame = controller.view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        controller.view.addSubview(host.view)
        host.didMove(toParent: controller)
    }
}
