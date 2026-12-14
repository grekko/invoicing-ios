import Testing
@testable import InvoicingKit

@Suite("Tab bar (NT-1, NT-3, NT-6)")
struct TabAreaTests {
    @Test func tabsInOrderWithTheirRoots() {  // NT-1
        #expect(TabArea.allCases == [.dashboard, .customers, .invoices, .settings])
        #expect(TabArea.allCases.map(\.rootPath) == ["/", "/customers", "/invoices", "/settings"])
    }

    @Test(arguments: [
        ("/", TabArea.dashboard), ("/customers", .customers), ("/invoices", .invoices), ("/settings", .settings),
        ("/invoices?year=2026", .invoices), ("/customers/", .customers), ("/?x=1", .dashboard),
        ("", .dashboard),  // the bare base URL, where the Dashboard tab starts
    ])
    func rootPathsAreTabRoots(path: String, tab: TabArea) {
        #expect(TabArea.root(of: path) == tab)
    }

    @Test(arguments: ["/invoices/45", "/invoices/new", "/customers/3/edit", "/invoicesx", "/history/Invoice/45", "/settings/x"])
    func otherPathsAreNoRoot(path: String) {
        #expect(TabArea.root(of: path) == nil)
    }

    @Test(arguments: [  // NT-6
        ("/", TabArea.dashboard), ("/history/Invoice/45", .dashboard), ("/unknown", .dashboard),
        ("/customers", .customers), ("/customers/3", .customers), ("/customers/3/edit?x=1", .customers),
        ("/invoices", .invoices), ("/invoices/45", .invoices), ("/invoices/45/email/new", .invoices),
        ("/invoices?year=2026#top", .invoices), ("/invoicesx", .dashboard),
        ("/settings", .settings), ("/settings?x=1", .settings),
    ])
    func entryPointsOpenInTheirArea(path: String, tab: TabArea) {
        #expect(TabArea(path: path) == tab)
    }

    @Test(arguments: [  // NT-3
        ("/invoices", false, TabArea?.some(.invoices)),
        ("/invoices?year=2025", false, .invoices),  // a root with a query is the root page, filtered
        ("/", false, .dashboard),
        ("/invoices", true, nil),                   // a tab's own start: its stack is empty
        ("/invoices/45", false, nil),               // any other page pushes in the tab it was tapped in
        ("/customers/3/edit", false, nil),
    ])
    func rootLinksSwitchTabs(path: String, stackEmpty: Bool, target: TabArea?) {
        #expect(TabArea.switchTarget(path: path, stackEmpty: stackEmpty) == target)
    }

    @Test func userAgentNamesTheTabs() {  // NT-8
        #expect(NativeAPI.userAgentPrefix(version: "1.0") == "Rechnungen-App; app-version: 1.0; native-tabs/1;")
    }
}
