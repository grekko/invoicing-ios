# The tab bar follows the Depot-App's pattern: rebuilt at once, other tabs preloaded; bridge and web symbols stay

Status: accepted 2026-12-17 by the Main Operator, as written, with the glossary changes ("approve ADR 0004, merge and deploy"). The same day they had chosen the recommendation on each of the four open points below ("Go with all four recommendations"); preloading comes from the Brief they approved on 2026-12-16. Amends ADR 0003: its bullet "Stored, then shown from the next launch, never live" and its rejected "Live rebuild" give way to this; the rest of ADR 0003 stands. Amends ADR 0002: the tab bar is no longer Hotwire's `HotwireTabBarController`, and tabs no longer wait for their first tap.

On 2026-12-16 the Main Operator asked for all their iOS companion apps to use the Depot-App's tab technique (depot-ios ADRs 0006 to 0010): "I love the way the tabs work and want that all ios apps are using the same technique." Compared point by point:

| The Depot-App's pattern | The Rechnungen-App | |
|---|---|---|
| Tabs read from the web's top navigation on every page | the same, through the `tabs` bridge component (ADR 0003) | exception: kept |
| The web bar hidden in the app only, on a user-agent token | `native-tabs/` (ADR 0002) | matches |
| The list stored, so the bar is complete before the first page | `TabStore` (ADR 0003) | matches |
| A changed list rebuilds the bar at once, keeping the tabs that stay | was: from the next launch | adopted |
| One fixed last tab with a ☰ menu | none | exception: none |
| Symbols in the app by path | sent by the web (`data-native-tab-icon`) | exception: kept |
| The other tabs preload one at a time after the first signed-in page | was: on the first tap | adopted |

- **The tab bar is rebuilt at once.** A valid Tab list that differs from the one on screen is stored and shown right away (`TabBarController.update`): a tab whose path stays keeps its Navigator, its stack, its scroll position and any half-typed form, and stays selected; a new tab loads when selected or preloaded; a removed tab's pages go, and when it was selected the Dashboard is selected. ADR 0003 waited for the next launch so no Navigator was torn down under the Main Operator, but only a removed tab loses its pages, and on an iPhone the next launch can be days later. This needs our own `UITabBarController`: Hotwire's `HotwireTabBarController.load` makes every Navigator anew (as depot-ios ADR 0007).
- **The other tabs preload, one at a time, in tab order** (`TabPreloader` in `InvoicingKit`, ported from depot-ios ADR 0009). Only the first tab loads at launch, so Access and Basic Auth still meet the app once; once the selected tab's page has rendered signed in, the next tab without a page loads its root, and the next when that one renders or fails. Nothing preloads while an App-Mitteilung waits to open (its tab would load twice) or the Basic sheet is up. A tab added by a new list preloads too. Cost: every launch fetches all tabs' roots (today four pages instead of one) from the NAS.
- **A stack closes only a Hotwire modal** (`PageStack` in `App/SceneDelegate.swift`, as depot-ios ADR 0010). Hotwire calls `dismiss` on a tab's stack at every visit, and UIKit hands the call to whoever presents: on the simulator a background preload closed Widget-Zugang. The app closes its own sheets itself (`AppRouter.closePresented`).
- **Exception: the bridge component stays.** It gives the same outcome as the Depot's page script on `nav.main > a`: every page sends the navigation's links. The Depot chose a script only because it has no JavaScript build (depot-ios ADR 0006); Invoicing has importmap, and its side is built (Handoff #1959).
- **Exception: symbols come from the web.** A new tab then gets its own symbol with no app update; in the Depot it gets a generic one until one. depot-ios ADR 0007 names a `data-` attribute as its own next step.
- **Exception: no fixed last tab.** Invoicing has no ☰ pages for a menu to hold, so every page stays in the tab it was opened in (ADR 0002), and up to five web tabs fit the iPhone before iOS's "Mehr" list (`TabList.maxTabs`).

Cached pages send no Tab list. A back navigation is a restore visit (Hotwire Native iOS goes back with `visit(visitable, action: .restore)`): Turbo 8 renders its cached copy of the page as the final page, with no request and no fresh page after it. A cached copy from before a change to the web navigation would send the old list, and the bar would drop a newer tab and its pages. Invoicing prevents it (its ADR-024, decision 8; Handoff #2029): for a `native-tabs/` user agent `nav.app-nav` carries `hidden data-turbo-temporary`, so Turbo leaves the nav out of every cached copy, and no cached page, previewed or restored, sends a list. The app keeps the list from the last freshly fetched page. The Depot-App's script posts on every `turbo:load`, a restore included, and has no such guard.

Rejected:
- **Keeping the next-launch rule** (ADR 0003): a new link would show only after a restart.
- **The Depot's page script and symbols by path**: no visible gain, and a second Handoff to Invoicing.
- **A fixed Einstellungen or Widget-Zugang tab**: no menu to hold; Widget-Zugang stays a sheet (ADR 0002).
