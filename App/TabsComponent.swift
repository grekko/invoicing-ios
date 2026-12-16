@preconcurrency import HotwireNative
import InvoicingKit
import UIKit

/// The `tabs` bridge component (spec NT-11, NT-12, ADR 0003): Invoicing's hidden web navigation sends its links as the
/// Tab list when a page connects. A valid list that differs from the stored one is stored; the tab bar shows it from
/// the next launch, never under a page on screen.
final class TabsComponent: BridgeComponent {
    override nonisolated class var name: String { "tabs" }

    override func onReceive(message: Message) {
        guard message.event == "connect" else { return }
        guard let list = TabList(message: Data(message.jsonData.utf8), base: AppConfig.base,
                                 isSymbol: { UIImage(systemName: $0) != nil }) else {
            log.error("tabs: invalid Tab list ignored")
            return
        }
        if TabStore().save(list) {
            log.info("tabs: new Tab list stored for the next launch: \(list.tabs.map(\.path), privacy: .public)")
        }
    }
}

extension TabList {
    /// Today's four tabs, until Invoicing has sent a list (NT-1): the web navigation's own words.
    static let builtIn = TabList([
        NativeTab(title: String(localized: "tab.dashboard", defaultValue: "Dashboard"), path: "/", icon: "chart.bar"),
        NativeTab(title: String(localized: "tab.customers", defaultValue: "Kunden"), path: "/customers", icon: "person.2"),
        NativeTab(title: String(localized: "tab.invoices", defaultValue: "Rechnungen"), path: "/invoices", icon: "doc.text"),
        NativeTab(title: String(localized: "tab.settings", defaultValue: "Einstellungen"), path: "/settings", icon: "gearshape"),
    ])!
}
