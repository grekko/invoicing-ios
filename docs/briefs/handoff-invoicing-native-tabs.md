Invoicing: hide the web navigation (`nav.app-nav`) for the Rechnungen-App, which now has a native tab bar

## Why
On 2026-12-14 the Main Operator asked for native tabs from Invoicing's main navigation ("build native tabs from the main navigation"). The Rechnungen-App (repo `grekko/invoicing-ios`, Project "Invoicing iOS") now shows Dashboard, Kunden, Rechnungen and Einstellungen as a native tab bar. Invoicing's own `nav.app-nav` (`app/views/layouts/application.html.erb`) still renders in every page, so inside the app the navigation shows twice. Spec: `~/scm/invoicing-ios/docs/spec/native-tabs.md`, ADR 0002.

The app already works while the nav shows (a web nav link to a tab's root switches to that tab); this only removes the duplicate.

## Work
1. **Hide `nav.app-nav` for the app, by a token, not by `hotwire_native_app?`.** The app adds `native-tabs/1` to its user agent: `Rechnungen-App; app-version: 1.0; native-tabs/1; Hotwire Native iOS; Turbo Native iOS; bridge-components: []`. `hotwire_native_app?` is true for every build of the app, including an older TestFlight build without a tab bar, which would lose its only navigation. Add a helper to `ApplicationHelper`:
   ```ruby
   # The Rechnungen-App sends `native-tabs/` once it has its own tab bar (invoicing-ios ADR 0002).
   def native_tabs_app?
     request.user_agent.to_s.include?("native-tabs/")
   end
   ```
   and wrap the `<nav class="app-nav container">…</nav>` of the layout in `<% unless native_tabs_app? %>`. Browsers and older app builds keep the nav. No CSS, no path-configuration rule, no new page.
2. **Test** in `test/integration/native_test.rb` (create it if it is missing: the earlier Handoff, `handoff-invoicing-native.md`, adds it, and may not have landed yet): with the user agent above, `GET /` has no `nav.app-nav`; with `Rechnungen-App; app-version: 1.0; Hotwire Native iOS; …` (no token) and with a browser user agent it has.
3. Nothing about the Dashboard's `<title>` changes (the earlier Handoff item 3 stands: the native bar shows it).

## Deploy order
The TestFlight build with the token goes first, then this change, so no installed build is ever left without navigation. If this deploys first, builds without the token keep their web nav (the token is what hides it), so the order does not break anything.

## Done when
`bin/rails test` green, deployed; in the app from TestFlight the page shows no web navigation under the native bar; in a browser it still shows.
