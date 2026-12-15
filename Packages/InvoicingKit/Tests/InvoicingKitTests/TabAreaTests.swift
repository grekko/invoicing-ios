import Testing
@testable import InvoicingKit

@Suite("Tab bar (NT-1, NT-3, NT-6, NT-8)")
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

    /// path, the tab the visit is proposed in, whether that tab's stack is empty, whether a form's answer carries it.
    @Test(arguments: [  // NT-3
        ("/invoices", TabArea.dashboard, false, false, TabVisit.showRoot(.invoices, popSource: false)),
        ("/invoices?year=2025", .invoices, false, false, .showRoot(.invoices, popSource: false)),  // a filtered root
        ("/", .invoices, false, false, .showRoot(.dashboard, popSource: false)),
        ("/invoices", .dashboard, true, false, .accept),                    // a tab's own start: its stack is empty
        ("/invoices/45", .dashboard, false, false, .accept),                // any other page pushes where it was tapped
        ("/customers/3/edit", .customers, false, true, .accept),            // a form's answer that is no root: same
        ("/settings", .settings, false, true, .showRoot(.settings, popSource: false)),  // saved in its own tab
        ("/invoices", .customers, false, true, .showRoot(.invoices, popSource: true)),  // deleted from another tab
        ("/invoices", .dashboard, false, true, .showRoot(.invoices, popSource: true)),
    ])
    func visitsToARootSwitchTabs(path: String, source: TabArea, stackEmpty: Bool, isFormAnswer: Bool, visit: TabVisit) {
        #expect(TabArea.visit(path: path, from: source, stackEmpty: stackEmpty, isFormAnswer: isFormAnswer) == visit)
    }

    @Test func userAgentNamesTheTabs() {  // NT-8
        #expect(NativeAPI.userAgentPrefix(version: "1.0") == "Rechnungen-App; app-version: 1.0; native-tabs/1;")
    }
}
