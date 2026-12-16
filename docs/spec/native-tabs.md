# Journey: Move between Dashboard, Kunden, Rechnungen and Einstellungen

Persona: the Main Operator, on their iPhone. Asked for on 2026-12-14: "build native tabs from the main navigation". This reverses the Specification's default for open question 3 ("Native tab bar? no"); ADR 0002 records why. On 2026-12-16, after build 41, the Main Operator asked for the hidden web navigation to be the tab bar's source of truth (ADR 0003, NT-11, NT-12).

## Behaviour

The app opens on a native tab bar at the bottom with one tab per link of Invoicing's main navigation (`app/views/layouts/application.html.erb`, `nav.app-nav`), left to right: the Tab list, which Invoicing's hidden navigation sends and the app shows from the next launch (NT-11, NT-12). Each tab is a Hotwire Native Navigator with its own stack of pages. A page opened in a tab is pushed in that tab; switching tabs keeps each stack as it was. The Anmeldung and the connection error screen behave as before (ADR 0002).

## The tabs

The built-in Tab list, shown until Invoicing has sent one (`TabList.builtIn` in `App/TabsComponent.swift`). Today Invoicing's navigation sends the same four.

| # | Tab (`tab.*` in the String Catalog) | SF Symbol | Root URL | Pages under it |
|---|---|---|---|---|
| 1 | Dashboard | `chart.bar` | `/` | the Dashboard; every page no other tab owns (`/history/…`) |
| 2 | Kunden | `person.2` | `/customers` | `/customers/…` |
| 3 | Rechnungen | `doc.text` | `/invoices` | `/invoices/…` |
| 4 | Einstellungen | `gearshape` | `/settings` | `/settings` |

Widget-Zugang is not a tab and not a web page: it stays a sheet over whatever is on screen, opened by the widget, `invoicing-ios://widget-access` and the Home Screen quick action (`widget-access.md`). Einstellungen is Invoicing's own page (profile data), so putting a link to Widget-Zugang there would need a server change; none is asked for.

## Acceptance criteria

- **NT-1** Given the app opens signed in with no Tab list stored (the first launch, offline too), then the tab bar shows Dashboard, Kunden, Rechnungen, Einstellungen in that order with the symbols above, Dashboard selected, its root `/` loaded. With a Tab list stored, it shows that list's tabs instead; its first tab is always the Dashboard (NT-11), selected. The other tabs load their root the first time they are selected, not at launch (`lazyLoadTabs`), so the Access login and the Basic sheet come once, from the Dashboard.
- **NT-2** Given a page in any tab, when they tap a link to a page that is not a tab's root, then it is pushed in the same tab with a back button, whatever its path: an invoice from the Dashboard or from a customer opens in the tab it was tapped in, not in Rechnungen. The tab bar stays visible on pushed pages. Tapping the selected tab again pops its stack to the root; on the root it scrolls the page to the top.
- **NT-3** Given any tab, when a link, a form's redirect or an entry point goes to a tab's root (`/`, `/customers`, `/invoices`, `/settings`, with or without a query, e.g. `/invoices?year=2026`), then that tab is selected, its stack pops to its root and the root shows that URL (a visit that replaces the root page, so the query is kept); nothing is pushed. A form's answer brings the page Turbo already fetched after the redirect, which is shown as it is: Invoicing's flash ("Stammdaten aktualisiert.", "Rechnung gelöscht.") survives, and the page is fetched once. When that form was in another tab (an invoice deleted from a customer's page in Kunden), that tab pops to its root as well, so no page the redirect made stale stays on its stack; a plain link leaves the stack it came from. This is how "← Alle Rechnungen" and the Dashboard's year links land on the Rechnungen tab, and how a form that redirects to a list (an invoice deleted, a customer archived) shows the list without the pages behind it. A tab's own first load is not a link: it just loads.
- **NT-4** Given they switch to another tab and back, then each tab shows the page it showed, with its scroll position and any typed form value (the web view stays alive).
- **NT-5** Given a page that is no tab's root pushed in a tab, then the native bar shows the page's title and the back button; the tab's own title shows only on a root (the page's `<title>`, as before).
- **NT-6** Given an entry point from outside the app, then it opens in the tab its path belongs to (`TabList.tab(for:)` in `InvoicingKit`, by the tab bar's own list: the tab with the longest root at or above the path, so `/customers` and below in Kunden, `/invoices` and below in Rechnungen, `/settings` in Einstellungen, every other path in the home tab, the Dashboard). The tab is selected, started at its root if it never loaded, and the page is pushed over that (a tab's root path is NT-3 instead). Entry points are:
  - an App-Mitteilung tap (`app-mitteilung.md`, AM-1): the overdue notice's `/invoices/45` is pushed over the Rechnungen list; the digest's `/` shows the Dashboard;
  - the page the Access login returns to (`landed`, or a target still held);
  - a file answer's page (`files.md`, DF-2: "Kein PDF hinterlegt."): not an entry point but a redirect, so it is pushed in the tab on screen.
- **NT-7** Given the Access login takes over (first launch, or the session expired), then it replaces the whole tab bar once, never per tab. After the login a fresh tab bar opens with the Dashboard, and the page Access returns to or a held App-Mitteilung is shown in its tab (NT-6). The Basic sheet and the connection error screen work per tab as before: a failed tab shows the error over its page with `error.retry`, the other tabs are unaffected.
- **NT-8** Given the app, then its user agent is `Mozilla/5.0 (…) AppleWebKit/… (KHTML, like Gecko) Rechnungen-App; app-version: <version>; native-tabs/1; Hotwire Native iOS; Turbo Native iOS; bridge-components: [tabs]`. Invoicing renders `nav.app-nav` with `hidden` when the user agent has `native-tabs/`, so the navigation shows once and still drives the tabs (NT-11); a build without the token keeps the visible web navigation. Until Invoicing deploys that, the web navigation shows under the tab bar, its links behave by NT-3 (they switch tabs), and no Tab list arrives, so the built-in one stays.
- **NT-9** Dark mode: the tab bar, the native bar and the pages follow the system appearance.
- **NT-10** Manual check, iPhone, signed in, from the running app (`bin/stub-server`, `STUB_HIDE_NAV=1` for the hidden nav):
  1. With nothing stored (a fresh install) the tab bar shows the four built-in tabs; the Dashboard shows without a web nav (with `STUB_HIDE_NAV=1`).
  2. On the Dashboard tap "RE-202611-03": the invoice is pushed, the Dashboard tab stays selected, the back button returns.
  3. Tap Rechnungen, then the Dashboard: the invoice is still there when you go back (NT-4).
  4. In Rechnungen open an invoice, tap "← Alle Rechnungen": the list shows "Jahr: 2026" and no invoice page behind it (NT-3).
  5. Open an invoice, tap the Rechnungen tab again: back at the list (NT-2). Tap it again: it scrolls to the top.
  6. From the Dashboard tap "Alle 2026": the Rechnungen tab is selected at the 2026 list (NT-3).
  7. `xcrun simctl push … overdue.apns`, tap the banner: invoice 45 is pushed in Rechnungen (NT-6).
  8. `invoicing-ios://widget-access` opens Widget-Zugang over the selected tab (WA-1).
  9. Switch the simulator to dark mode (NT-9).
  10. Restart the stub with `STUB_TABS` (its docstring has a five-tab example: Dashboard renamed "Übersicht", a fifth "Berichte"), sign in again: still the old tabs; the log says `tabs: new Tab list stored for the next launch`. Terminate and relaunch the app: the new five show, and Berichte opens `/reports` (NT-11, NT-12).
- **NT-11** Given a page of Invoicing, then its hidden `nav.app-nav` sends the Tab list through the `tabs` bridge component (event `connect`, `{"tabs": [{"title", "path", "icon"}]}` in the links' order). The app accepts it only when it is valid: one to five tabs, the first the Dashboard (`/`), distinct paths, each with a non-empty title (trimmed), a path to one of Invoicing's pages (relative, or absolute on Invoicing's origin; not the Access login or an invoice file; stored without query or trailing slash) and an icon. An icon this iOS doesn't know shows `square.grid.2x2`. An empty list, a first tab other than `/`, a sixth tab or one invalid tab makes the whole list invalid: it is ignored and the stored list stays (ADR 0003).
- **NT-12** Given a valid Tab list that differs from the stored one, then the app stores it (UserDefaults `tabs`) and shows it from the next time a tab bar is built: the next launch, or after the Access login. The tab bar on screen never changes under the Main Operator, so no stack or half-typed form is lost. Routing (NT-3, NT-6) always uses the list the tab bar on screen was built with.

Checked on the simulator (iPhone 17, iOS 27.0, `bin/stub-server` with `STUB_HIDE_NAV=1`, 2026-12-14): NT-1 (four tabs, one Access login, the other tabs load on first selection), NT-2 (push in the same tab, tab tap pops to the root, a second tap on a root scrolls to the top), NT-3 (Dashboard's "Alle 2026" into a never-loaded Rechnungen tab, "← Alle Rechnungen" from a pushed invoice: the 2026 list without a back button; Einstellungen saved: "Stammdaten aktualisiert." shows, one fetch; an invoice deleted from a customer's page in Kunden: Rechnungen, never loaded, shows the list with "Rechnung gelöscht." from one fetch, and Kunden is back at its root), NT-4 (switching away and back), NT-6 (push `/invoices/45` selects Rechnungen and pushes over its list; `/` shows the Dashboard; a push held behind the Access login, or behind the Basic sheet, opens in Rechnungen after it), NT-7 (Access login replaces the tabs; the connection error shows in the Kunden tab), NT-9 (dark mode), the last row of a long page scrolls above the bar, Widget-Zugang over the tab bar. Screenshots (git-ignored): `tmp/shots/` of the Worker's worktree, shared in its Session Chat.

Checked on the simulator (iPhone Duo, iOS 27.1, `bin/stub-server` with `STUB_HIDE_NAV=1`, 2026-12-16): NT-1 (fresh install: the built-in four, web nav hidden, the bridge message stored the same four), NT-8 (the user agent above, read from the stub's log), NT-11 and NT-12 (`STUB_TABS` with "Übersicht" and "Berichte": after the Access login the tab bar still showed the four; after a relaunch the five, Berichte loading `/reports`), NT-3 with the stored list ("Alle 2026" from Übersicht selects Rechnungen at the 2026 list). After the first-tab rule (same day, fresh install): a stub list with Kunden first and the Dashboard second was ignored (`tabs: invalid Tab list ignored`, once per page), and the built-in four showed before and after a relaunch.

## Kit tests

`TabList` in `InvoicingKit` (root paths, which path belongs to which tab, and `TabList.visit`, which decides whether a proposed visit is accepted or shows a tab's root, and whether it pops the source tab: NT-1, NT-3, NT-6, run against today's four tabs), the `tabs` message's parse and validation with the symbol fallback (NT-11), `TabStore` (the stored list, the built-in one when none is stored or it can't be read, whether a list changed: NT-12) and the user agent prefix (NT-8), test-first. The bridge component and the routing of a visit are the app's glue (`TabsComponent`, `TabBarController`, `AppRouter.handle`).

## Contract

What Invoicing builds for it (`docs/briefs/handoff-invoicing-native-tabs.md`, superseding Proposal #1883): for a user agent with `native-tabs/`, `nav.app-nav` stays in the page with `hidden`; each tab link carries `data-native-tab-icon` (an SF Symbol); a Stimulus `BridgeComponent` named `tabs` on the nav sends `connect` with `{"tabs": [{"title", "path", "icon"}]}` (hotwire-native-bridge, pinned through importmap). No page and no path-configuration rule (Hotwire Native 1.3.1's path configuration has no property for switching tabs, so tab switching is the app's code).
