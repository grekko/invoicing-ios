Invoicing: keep the web navigation in the page for the Rechnungen-App, hidden, and let it send the app its tabs (supersedes Proposal #1883)

**This Brief supersedes Proposal #1883** ("hide the web navigation (`nav.app-nav`) for the Rechnungen-App"). Do not leave the nav out of the page. If #1883's change has landed already, or sits in a worktree (`invoicing-server-side-for-the-9a3a` wraps the nav in `<% unless native_tabs_app? %>`), change it to what item 2 says.

## Why
The Rechnungen-App (repo `grekko/invoicing-ios`, Project "Invoicing iOS") has a native tab bar: Dashboard, Kunden, Rechnungen, Einstellungen. Build 41 has these four hard-coded. On 2026-12-16 the Main Operator tested it and asked: "now the top navigation (when loaded in the iOS app) can be omitted, right? Also: make sure that the (then-hidden) top-navigation is the source of truth for the tabbar." So `nav.app-nav` stays in every page, hidden for the app. It sends the app its links (title, path, SF Symbol) through a Hotwire Native bridge component. A link renamed, added or removed in the layout then reaches the tab bar with no app update: the app stores the list and shows it from its next launch (since invoicing-ios ADR 0004, 2026-12-17: at once; nothing changes for Invoicing). Spec: `~/scm/invoicing-ios/docs/spec/native-tabs.md` (NT-8, NT-11, NT-12); decision: ADR 0003 there.

## What the app sends and expects
The new build's user agent (read from a request, 2026-12-16):

```
Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Rechnungen-App; app-version: 1.0; native-tabs/1; Hotwire Native iOS; Turbo Native iOS; bridge-components: [tabs]
```

Match on the `native-tabs/` token only, never on this whole string: the part before `Rechnungen-App` differs by device and iOS version. Build 41, the one the Main Operator tested, sends the same with `bridge-components: []`. It has `native-tabs/1` too, because the token came in the same commit as the tab bar.

The app reads one bridge message, component `tabs`, event `connect`, data `{"tabs": [{"title": "Dashboard", "path": "/", "icon": "chart.bar"}, …]}`, in the links' order. **The Dashboard link (`/`) must stay the first tab link**: a list that starts with any other link is ignored, and the app keeps its last list until the Dashboard is first again (invoicing-ios ADR 0003). It also ignores the whole list when it is empty or has more than five tabs. It also ignores it when any tab lacks a title, a path on Invoicing's own origin (relative is fine) or an icon, or when two tabs share a path. An SF Symbol the iPhone doesn't know shows a generic icon.

## Work
1. **Add the bridge library.** Invoicing has no `@hotwired/hotwire-native-bridge` today (`config/importmap.rb` pins only Turbo and Stimulus), and Proposal #1821 (`handoff-invoicing-native.md`) does not add it. Run `bin/importmap pin @hotwired/hotwire-native-bridge`; it needs `@hotwired/stimulus`, which is pinned already. Precedent: `grekko.command-center` vendors it the same way (`vendor/javascript/@hotwired--hotwire-native-bridge.js`).
2. **Keep the nav, hidden for the app, with an icon on each tab link.** In `app/views/layouts/application.html.erb`:
   ```erb
   <nav class="app-nav container" data-controller="bridge--tabs" <%= "hidden" if native_tabs_app? %>>
     …
       <li><%= nav_link "Dashboard", root_path, icon: "chart.bar" %></li>
       <li><%= nav_link "Kunden", customers_path, controller_match: :customers, icon: "person.2" %></li>
       <li><%= nav_link "Rechnungen", invoices_path, controller_match: :invoices, icon: "doc.text" %></li>
       <li><%= nav_link "Einstellungen", settings_path, controller_match: :settings, icon: "gearshape" %></li>
   ```
   `nav_link` gains `icon:` and puts it on the link as `data-native-tab-icon`. The brand link "Rechnungssystem" gets none, so it is no tab. `native_tabs_app?` in `ApplicationHelper` is `request.user_agent.to_s.include?("native-tabs/")`; add it if #1883 did not. Use the token, not `hotwire_native_app?`: an app build without a tab bar must keep a visible nav. Pico already has `[hidden]{display:none!important}`, so no CSS is needed; check that no rule of `application.css` overrides it. The symbols are the app's current ones. A new tab needs a symbol from SF Symbols (Apple's app), named here.
3. **The bridge component** `app/javascript/controllers/bridge/tabs_controller.js` (Stimulus identifier `bridge--tabs`, loaded by the existing `pin_all_from "app/javascript/controllers"`):
   ```js
   import { BridgeComponent } from "@hotwired/hotwire-native-bridge"

   // Sends the nav's tab links to the Rechnungen-App, whose tab bar shows them (invoicing-ios ADR 0003).
   export default class extends BridgeComponent {
     static component = "tabs"

     connect() {
       super.connect()
       const tabs = [...this.element.querySelectorAll("a[data-native-tab-icon]")].map(link => ({
         title: link.textContent.trim(), path: link.getAttribute("href"), icon: link.dataset.nativeTabIcon
       }))
       this.send("connect", { tabs })
     }
   }
   ```
   In a browser, and in an app build that doesn't list `tabs`, the component is inert: `shouldLoad` reads the `bridge-components:` list of the user agent. On a cold launch `send` waits for the app's adapter and then sends; the library adds `metadata.url`, which the app checks. `native_test.rb`'s rule "no `<script>` in `<body>`" still holds: this is a Stimulus controller from `<head>`.
4. **Tests** in `test/integration/native_test.rb` (Proposal #1821 adds the file; create it if that has not landed):
   - with the user agent above, `GET /` has `nav.app-nav[hidden][data-controller="bridge--tabs"]` with four `a[data-native-tab-icon]`, in order, carrying `chart.bar`, `person.2`, `doc.text`, `gearshape`, the first has `href="/"` (so this test fails before a nav reorder freezes the app's list);
   - with `Rechnungen-App; app-version: 1.0; Hotwire Native iOS; Turbo Native iOS; bridge-components: []` (no token) and with a browser user agent, `nav.app-nav` is there without `hidden`.
5. Nothing about the Dashboard's `<title>` changes (#1821 item 3 stands: the native bar shows it).

## Deploy order
Any order works. Without this change the new build keeps its built-in four tabs, and the visible nav shows under the tab bar as it does today. Build 41 sees the nav hidden and has its own four tabs.

## Done when
`bin/rails test` green, deployed. In a browser the nav shows as before. In the app from TestFlight the page shows no web navigation, and after a second launch a link renamed in the layout (try one on a branch, or trust the test) shows as that tab's title.
