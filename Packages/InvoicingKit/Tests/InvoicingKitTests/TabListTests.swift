import Foundation
import Testing
@testable import InvoicingKit

/// Today's four tabs, as the app's built-in Tab list holds them (the titles come from the app's String Catalog).
let fourTabs = TabList([
    NativeTab(title: "Dashboard", path: "/", icon: "chart.bar"),
    NativeTab(title: "Kunden", path: "/customers", icon: "person.2"),
    NativeTab(title: "Rechnungen", path: "/invoices", icon: "doc.text"),
    NativeTab(title: "Einstellungen", path: "/settings", icon: "gearshape"),
])!

private func tab(_ path: String) -> NativeTab { fourTabs.tabs.first { $0.path == path }! }

@Suite("Tab bar (NT-1, NT-3, NT-6, NT-8)")
struct TabListTests {
    @Test(arguments: [
        ("/", "/"), ("/customers", "/customers"), ("/invoices", "/invoices"), ("/settings", "/settings"),
        ("/invoices?year=2026", "/invoices"), ("/customers/", "/customers"), ("/?x=1", "/"),
        ("", "/"),  // the bare base URL, where the Dashboard tab starts
    ])
    func rootPathsAreTabRoots(path: String, root: String) {
        #expect(fourTabs.root(of: path) == tab(root))
    }

    @Test(arguments: ["/invoices/45", "/invoices/new", "/customers/3/edit", "/invoicesx", "/history/Invoice/45", "/settings/x"])
    func otherPathsAreNoRoot(path: String) {
        #expect(fourTabs.root(of: path) == nil)
    }

    @Test(arguments: [  // NT-6
        ("/", "/"), ("/history/Invoice/45", "/"), ("/unknown", "/"),
        ("/customers", "/customers"), ("/customers/3", "/customers"), ("/customers/3/edit?x=1", "/customers"),
        ("/invoices", "/invoices"), ("/invoices/45", "/invoices"), ("/invoices/45/email/new", "/invoices"),
        ("/invoices?year=2026#top", "/invoices"), ("/invoicesx", "/"),
        ("/settings", "/settings"), ("/settings?x=1", "/settings"),
    ])
    func entryPointsOpenInTheirTab(path: String, root: String) {
        #expect(fourTabs.tab(for: path) == tab(root))
    }

    @Test func entryPointsPreferTheLongestRoot() {
        let list = TabList([
            NativeTab(title: "Dashboard", path: "/", icon: "chart.bar"),
            NativeTab(title: "Rechnungen", path: "/invoices", icon: "doc.text"),
            NativeTab(title: "Entwürfe", path: "/invoices/drafts", icon: "pencil"),
        ])!
        #expect(list.tab(for: "/invoices/drafts/3").path == "/invoices/drafts")
        #expect(list.tab(for: "/invoices/drafts/").path == "/invoices/drafts")
        #expect(list.tab(for: "/invoices/3").path == "/invoices")
        #expect(list.tab(for: "/history").path == "/")
    }

    @Test func theHomeTabIsTheFirstAndIsTheDashboard() {  // NT-1, NT-11
        #expect(fourTabs.home == tab("/"))
        let dashboardSecond = [NativeTab(title: "Kunden", path: "/customers", icon: "person.2"),
                               NativeTab(title: "Dashboard", path: "/", icon: "chart.bar")]
        #expect(TabList(dashboardSecond) == nil)
        #expect(TabList([NativeTab(title: "Kunden", path: "/customers", icon: "person.2")]) == nil)  // no `/` at all
    }

    /// path, the tab the visit is proposed in, whether that tab's stack is empty, whether a form's answer carries it.
    @Test(arguments: [  // NT-3
        ("/invoices", "/", false, false, TabVisit.showRoot(tab("/invoices"), popSource: false)),
        ("/invoices?year=2025", "/invoices", false, false, .showRoot(tab("/invoices"), popSource: false)),  // a filtered root
        ("/", "/invoices", false, false, .showRoot(tab("/"), popSource: false)),
        ("/invoices", "/", true, false, .accept),                     // a tab's own start: its stack is empty
        ("/invoices/45", "/", false, false, .accept),                 // any other page pushes where it was tapped
        ("/customers/3/edit", "/customers", false, true, .accept),    // a form's answer that is no root: same
        ("/settings", "/settings", false, true, .showRoot(tab("/settings"), popSource: false)),  // saved in its own tab
        ("/invoices", "/customers", false, true, .showRoot(tab("/invoices"), popSource: true)),  // deleted from another tab
        ("/invoices", "/", false, true, .showRoot(tab("/invoices"), popSource: true)),
    ])
    func visitsToARootSwitchTabs(path: String, source: String, stackEmpty: Bool, isFormAnswer: Bool, visit: TabVisit) {
        #expect(fourTabs.visit(path: path, from: tab(source), stackEmpty: stackEmpty, isFormAnswer: isFormAnswer) == visit)
    }

    @Test func userAgentNamesTheTabs() {  // NT-8
        #expect(NativeAPI.userAgentPrefix(version: "1.0") == "Rechnungen-App; app-version: 1.0; native-tabs/1;")
    }
}

@Suite("Tab list from the web navigation (NT-11, NT-12)")
struct TabListMessageTests {
    let base = URL(string: "https://invoicing.grekko.de")!
    let known: Set<String> = ["chart.bar", "person.2", "doc.text", "gearshape", "chart.pie"]

    func parse(_ json: String) -> TabList? {
        TabList(message: Data(json.utf8), base: base, isSymbol: known.contains)
    }

    @Test func readsTheTabsInOrder() {
        let list = parse("""
            {"metadata": {"url": "https://invoicing.grekko.de/"}, "tabs": [
              {"title": "Dashboard", "path": "/", "icon": "chart.bar"},
              {"title": "Kunden", "path": "/customers", "icon": "person.2"},
              {"title": "Rechnungen", "path": "/invoices", "icon": "doc.text"},
              {"title": "Einstellungen", "path": "/settings", "icon": "gearshape"}]}
            """)
        #expect(list == fourTabs)
    }

    @Test func absoluteSameOriginLinksBecomePathsAndTitlesAreTrimmed() {
        let list = parse("""
            {"tabs": [{"title": " Übersicht\\n", "path": "https://invoicing.grekko.de", "icon": "chart.bar"},
                      {"title": "Berichte", "path": "/reports/?year=2026#top", "icon": "chart.pie"}]}
            """)
        #expect(list?.tabs == [NativeTab(title: "Übersicht", path: "/", icon: "chart.bar"),
                               NativeTab(title: "Berichte", path: "/reports", icon: "chart.pie")])
    }

    @Test func anUnknownSymbolFallsBack() {
        let list = parse(#"{"tabs": [{"title": "Neu", "path": "/", "icon": "no.such.symbol"}]}"#)
        #expect(list?.tabs.first?.icon == NativeTab.fallbackIcon)
    }

    @Test(arguments: [
        "",                                                                              // not JSON
        "[]",
        #"{"tabs": []}"#,                                                                // empty
        #"{"tabs": "x"}"#,
        #"{"tabs": [{"title": "", "path": "/", "icon": "chart.bar"}]}"#,                 // no title
        #"{"tabs": [{"title": "  ", "path": "/", "icon": "chart.bar"}]}"#,
        #"{"tabs": [{"path": "/", "icon": "chart.bar"}]}"#,
        #"{"tabs": [{"title": "A", "path": "", "icon": "chart.bar"}]}"#,                 // no path
        #"{"tabs": [{"title": "A", "path": "customers", "icon": "chart.bar"}]}"#,        // not from the root
        #"{"tabs": [{"title": "A", "path": "//evil.example/x", "icon": "chart.bar"}]}"#, // another host
        #"{"tabs": [{"title": "A", "path": "https://evil.example/", "icon": "chart.bar"}]}"#,
        #"{"tabs": [{"title": "A", "path": "http://invoicing.grekko.de/", "icon": "chart.bar"}]}"#,  // another scheme
        #"{"tabs": [{"title": "A", "path": "/", "icon": "chart.bar"}, {"title": "B", "path": "/invoices/45/pdf", "icon": "doc.text"}]}"#,  // a file, not a page
        #"{"tabs": [{"title": "A", "path": "/", "icon": "chart.bar"}, {"title": "B", "path": "/cdn-cgi/access/login", "icon": "doc.text"}]}"#,  // the Access login
        #"{"tabs": [{"title": "K", "path": "/customers", "icon": "person.2"}, {"title": "D", "path": "/", "icon": "chart.bar"}]}"#,  // the Dashboard not first
        #"{"tabs": [{"title": "A", "path": "/", "icon": ""}]}"#,                         // no icon
        #"{"tabs": [{"title": "A", "path": "/"}]}"#,
        #"{"tabs": [{"title": "A", "path": "/", "icon": "chart.bar"}, {"title": "B", "path": "/?x=1", "icon": "chart.bar"}]}"#,  // the same path twice
        #"{"tabs": [{"title": "A", "path": "/", "icon": "chart.bar"}, {"title": "B", "path": "/b", "icon": ""}]}"#,  // one bad tab spoils the list
    ])
    func anInvalidListIsIgnored(json: String) {
        #expect(parse(json) == nil)
    }

    @Test func atMostFiveTabs() {  // a sixth would land behind iOS's own "Mehr" list (depot-ios ADR 0007)
        let tabs = (1...6).map { #"{"title": "T\#($0)", "path": "/\#($0 == 1 ? "" : "t\($0)")", "icon": "doc.text"}"# }
        #expect(parse(#"{"tabs": [\#(tabs.prefix(5).joined(separator: ","))]}"#)?.tabs.count == 5)
        #expect(parse(#"{"tabs": [\#(tabs.joined(separator: ","))]}"#) == nil)
    }

    @Test func theStoreKeepsTheLastValidListAndSaysWhetherItChanged() throws {
        let defaults = try #require(UserDefaults(suiteName: "TabListMessageTests"))
        defaults.removePersistentDomain(forName: "TabListMessageTests")
        let store = TabStore(defaults: defaults)
        #expect(store.load(or: fourTabs) == fourTabs)  // nothing stored: the built-in list
        let five = TabList(fourTabs.tabs + [NativeTab(title: "Berichte", path: "/reports", icon: "chart.pie")])!
        #expect(store.save(five))
        #expect(!store.save(five))  // the same list again: nothing to do
        #expect(TabStore(defaults: defaults).load(or: fourTabs) == five)
        defaults.set(Data("garbage".utf8), forKey: TabStore.key)
        #expect(store.load(or: fourTabs) == fourTabs)  // unreadable: the built-in list
        for invalid in [#"{"tabs": []}"#,
                        #"{"tabs": [{"title": "A", "path": "/", "icon": "a"}, {"title": "B", "path": "/", "icon": "b"}]}"#,
                        #"{"tabs": [{"title": "K", "path": "/customers", "icon": "person.2"}]}"#] {
            defaults.set(Data(invalid.utf8), forKey: TabStore.key)
            #expect(store.load(or: fourTabs) == fourTabs, "\(invalid)")  // readable but no valid list: the built-in list
        }
    }
}
