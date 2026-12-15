# Journey: Move between Dashboard, Kunden, Rechnungen and Einstellungen

Persona: the Main Operator, on their iPhone. Asked for on 2026-12-14: "build native tabs from the main navigation". This reverses the Specification's default for open question 3 ("Native tab bar? no"); ADR 0002 records why.

## Behaviour

The app opens on a native tab bar at the bottom with four tabs, one per link of Invoicing's main navigation (`app/views/layouts/application.html.erb`, `nav.app-nav`), left to right. Each tab is a Hotwire Native Navigator with its own stack of pages. A page opened in a tab is pushed in that tab; switching tabs keeps each stack as it was. The Anmeldung and the connection error screen behave as before (ADR 0002).

## The tabs

| # | Tab (`tab.*` in the String Catalog) | SF Symbol | Root URL | Pages under it |
|---|---|---|---|---|
| 1 | Dashboard | `chart.bar` | `/` | the Dashboard; every page no other tab owns (`/history/…`) |
| 2 | Kunden | `person.2` | `/customers` | `/customers/…` |
| 3 | Rechnungen | `doc.text` | `/invoices` | `/invoices/…` |
| 4 | Einstellungen | `gearshape` | `/settings` | `/settings` |

Widget-Zugang is not a tab and not a web page: it stays a sheet over whatever is on screen, opened by the widget, `invoicing-ios://widget-access` and the Home Screen quick action (`widget-access.md`). Einstellungen is Invoicing's own page (profile data), so putting a link to Widget-Zugang there would need a server change; none is asked for.

## Acceptance criteria

- **NT-1** Given the app opens signed in, then the tab bar shows Dashboard, Kunden, Rechnungen, Einstellungen in that order with the symbols above, Dashboard selected, its root `/` loaded. The other three load their root the first time they are selected, not at launch (`lazyLoadTabs`), so the Access login and the Basic sheet come once, from the Dashboard.
- **NT-2** Given a page in any tab, when they tap a link to a page that is not a tab's root, then it is pushed in the same tab with a back button, whatever its path: an invoice from the Dashboard or from a customer opens in the tab it was tapped in, not in Rechnungen. The tab bar stays visible on pushed pages. Tapping the selected tab again pops its stack to the root; on the root it scrolls the page to the top.
- **NT-3** Given any tab, when a link, a form's redirect or an entry point goes to a tab's root (`/`, `/customers`, `/invoices`, `/settings`, with or without a query, e.g. `/invoices?year=2026`), then that tab is selected, its stack pops to its root and the root shows that URL (a visit that replaces the root page, so the query is kept); nothing is pushed. A form's answer brings the page Turbo already fetched after the redirect, which is shown as it is: Invoicing's flash ("Stammdaten aktualisiert.", "Rechnung gelöscht.") survives, and the page is fetched once. When that form was in another tab (an invoice deleted from a customer's page in Kunden), that tab pops to its root as well, so no page the redirect made stale stays on its stack; a plain link leaves the stack it came from. This is how "← Alle Rechnungen" and the Dashboard's year links land on the Rechnungen tab, and how a form that redirects to a list (an invoice deleted, a customer archived) shows the list without the pages behind it. A tab's own first load is not a link: it just loads.
- **NT-4** Given they switch to another tab and back, then each tab shows the page it showed, with its scroll position and any typed form value (the web view stays alive).
- **NT-5** Given a page that is no tab's root pushed in a tab, then the native bar shows the page's title and the back button; the tab's own title shows only on a root (the page's `<title>`, as before).
- **NT-6** Given an entry point from outside the app, then it opens in the tab its path belongs to (`TabArea` in `InvoicingKit`: `/customers` and below in Kunden, `/invoices` and below in Rechnungen, `/settings` in Einstellungen, every other path in the Dashboard). The tab is selected, started at its root if it never loaded, and the page is pushed over that (a tab's root path is NT-3 instead). Entry points are:
  - an App-Mitteilung tap (`app-mitteilung.md`, AM-1): the overdue notice's `/invoices/45` is pushed over the Rechnungen list; the digest's `/` shows the Dashboard;
  - the page the Access login returns to (`landed`, or a target still held);
  - a file answer's page (`files.md`, DF-2: "Kein PDF hinterlegt."): not an entry point but a redirect, so it is pushed in the tab on screen.
- **NT-7** Given the Access login takes over (first launch, or the session expired), then it replaces the whole tab bar once, never per tab. After the login a fresh tab bar opens with the Dashboard, and the page Access returns to or a held App-Mitteilung is shown in its tab (NT-6). The Basic sheet and the connection error screen work per tab as before: a failed tab shows the error over its page with `error.retry`, the other tabs are unaffected.
- **NT-8** Given the app, then its user agent is `Rechnungen-App; app-version: <version>; native-tabs/1; Hotwire Native iOS; …`. Invoicing hides its own `nav.app-nav` when the user agent has `native-tabs/`, so the navigation shows once; a build without the tab bar never sends it and keeps the web navigation. Until Invoicing deploys that, the web navigation shows under the tab bar, and its links behave by NT-3 (they switch tabs).
- **NT-9** Dark mode: the tab bar, the native bar and the pages follow the system appearance.
- **NT-10** Manual check, iPhone, signed in, from the running app (`bin/stub-server`, `STUB_HIDE_NAV=1` for the hidden nav):
  1. The tab bar shows four tabs; the Dashboard shows without a web nav (with `STUB_HIDE_NAV=1`).
  2. On the Dashboard tap "RE-202611-03": the invoice is pushed, the Dashboard tab stays selected, the back button returns.
  3. Tap Rechnungen, then the Dashboard: the invoice is still there when you go back (NT-4).
  4. In Rechnungen open an invoice, tap "← Alle Rechnungen": the list shows "Jahr: 2026" and no invoice page behind it (NT-3).
  5. Open an invoice, tap the Rechnungen tab again: back at the list (NT-2). Tap it again: it scrolls to the top.
  6. From the Dashboard tap "Alle 2026": the Rechnungen tab is selected at the 2026 list (NT-3).
  7. `xcrun simctl push … overdue.apns`, tap the banner: invoice 45 is pushed in Rechnungen (NT-6).
  8. `invoicing-ios://widget-access` opens Widget-Zugang over the selected tab (WA-1).
  9. Switch the simulator to dark mode (NT-9).

Checked on the simulator (iPhone 17, iOS 27.0, `bin/stub-server` with `STUB_HIDE_NAV=1`, 2026-12-14): NT-1 (four tabs, one Access login, the other tabs load on first selection), NT-2 (push in the same tab, tab tap pops to the root, a second tap on a root scrolls to the top), NT-3 (Dashboard's "Alle 2026" into a never-loaded Rechnungen tab, "← Alle Rechnungen" from a pushed invoice: the 2026 list without a back button; Einstellungen saved: "Stammdaten aktualisiert." shows, one fetch; an invoice deleted from a customer's page in Kunden: Rechnungen, never loaded, shows the list with "Rechnung gelöscht." from one fetch, and Kunden is back at its root), NT-4 (switching away and back), NT-6 (push `/invoices/45` selects Rechnungen and pushes over its list; `/` shows the Dashboard; a push held behind the Access login, or behind the Basic sheet, opens in Rechnungen after it), NT-7 (Access login replaces the tabs; the connection error shows in the Kunden tab), NT-9 (dark mode), the last row of a long page scrolls above the bar, Widget-Zugang over the tab bar. Screenshots (git-ignored): `tmp/shots/` of the Worker's worktree, shared in its Session Chat.

## Kit tests

`TabArea` in `InvoicingKit` (root paths, which path belongs to which tab, and `TabArea.visit`, which decides whether a proposed visit is accepted or shows a tab's root, and whether it pops the source tab: NT-1, NT-3, NT-6) and the user agent prefix (NT-8), test-first. The routing of a visit is the app's glue (`TabBarController`, `AppRouter.handle`).

## Contract

What Invoicing builds for it (`docs/briefs/handoff-invoicing-native-tabs.md`): hide `nav.app-nav` when the user agent has `native-tabs/`. Nothing else: no page, no path-configuration rule (Hotwire Native 1.3.1's path configuration has no property for switching tabs, so tab switching is the app's code).
