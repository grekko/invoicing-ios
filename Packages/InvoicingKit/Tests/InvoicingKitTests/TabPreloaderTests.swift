import Testing
@testable import InvoicingKit

/// Today's four tab paths, in tab order.
private let tabs = ["/", "/customers", "/invoices", "/settings"]

@Suite("Preloading the other tabs one at a time after sign-in (NT-13, ADR 0004)")
struct TabPreloaderTests {
    /// Before any signed-in page has rendered, nothing preloads (the first one may meet the Access login).
    @Test func waitsUntilASignedInPageHasRendered() {
        var preloader = TabPreloader()
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == nil)
        preloader.visitFailed(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == nil)
    }

    /// After the first signed-in page renders, the remaining tabs preload in order, one at a time.
    @Test func preloadsTheRemainingTabsOneAtATime() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/customers")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/customers"]) == nil)  // in flight
        preloader.pageRendered(in: "/")  // another page in the Dashboard doesn't clear it
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/customers"]) == nil)
        preloader.pageRendered(in: "/customers")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/customers"]) == "/invoices")
        preloader.pageRendered(in: "/invoices")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/customers", "/invoices"]) == "/settings")
        preloader.pageRendered(in: "/settings")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: Set(tabs)) == nil)
    }

    /// A tab that already has a page (selected, routed by an App-Mitteilung, or tapped) keeps it and is skipped.
    @Test func skipsTabsThatAlreadyHaveAPage() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/invoices")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/invoices"]) == "/")
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/customers", "/invoices"]) == "/settings")
    }

    /// A failed preload doesn't stall the rest, and the failed tab isn't tried again.
    @Test func aFailedPreloadGoesOnToTheNextTab() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/customers")
        preloader.visitFailed(in: "/customers")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/invoices")
    }

    /// Only the selected tab's page starts preloading: the Dashboard rendering behind a tab that is still loading
    /// (tapped, or opened by an App-Mitteilung) starts nothing next to it.
    @Test func waitsForTheSelectedTabToRender() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == nil)
        preloader.pageRendered(in: "/invoices")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == "/customers")
    }

    /// An App-Mitteilung held and not routed yet: nothing preloads, so its tab isn't preloaded and then loaded again.
    @Test func waitsWhileAHeldTargetIsToBeRouted() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"], holding: true) == nil)
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == nil)
        preloader.pageRendered(in: "/invoices")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == "/customers")
    }

    /// A failure in another tab doesn't start a second preload next to the one in flight.
    @Test func aFailureElsewhereKeepsThePreloadInFlight() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/customers")
        preloader.visitFailed(in: "/")
        preloader.visitFailed(in: nil)
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/", "/customers"]) == nil)
    }

    /// The selected tab's page failed after another page rendered: it isn't loading any more, so the rest preload.
    @Test func aFailedSelectedTabStillLetsTheRestPreload() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == nil)
        preloader.visitFailed(in: "/invoices")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == "/customers")
    }

    /// "Erneut versuchen" on the failed selected tab: nothing preloads next to the retry until it renders or fails.
    @Test func aRetryOnTheFailedTabHoldsBackTheNextPreload() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        preloader.visitFailed(in: "/invoices")
        preloader.visitStarted(in: "/invoices")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == nil)
        preloader.visitFailed(in: "/invoices")
        #expect(preloader.next(tabs: tabs, selected: "/invoices", loaded: ["/", "/invoices"]) == "/customers")
    }

    /// The tab bar rebuilt with a new Tab list: a new tab preloads, a kept one isn't loaded again, and dropping the
    /// tab in flight lets the rest go on.
    @Test func followsAChangedTabList() {
        var preloader = TabPreloader()
        preloader.pageRendered(in: "/")
        #expect(preloader.next(tabs: tabs, selected: "/", loaded: ["/"]) == "/customers")
        let withoutCustomers = ["/", "/invoices", "/settings"]
        #expect(preloader.next(tabs: withoutCustomers, selected: "/", loaded: ["/"]) == "/invoices")
        preloader.pageRendered(in: "/invoices")
        #expect(preloader.next(tabs: withoutCustomers, selected: "/", loaded: ["/", "/invoices"]) == "/settings")
        preloader.pageRendered(in: "/settings")
        let added = ["/", "/customers", "/invoices", "/settings", "/reports"]
        #expect(preloader.next(tabs: added, selected: "/", loaded: ["/", "/invoices", "/settings"]) == "/customers")
        preloader.pageRendered(in: "/customers")
        #expect(preloader.next(tabs: added, selected: "/", loaded: ["/", "/customers", "/invoices", "/settings"]) == "/reports")
    }
}
