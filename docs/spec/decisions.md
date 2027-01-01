# Specification decisions: Rechnungen-App v1

Part of `docs/spec/README.md`. Specification approved 2026-12-13 by the Main Operator as written, open questions at their defaults, with the copy under "Copy" (then titled "Copy awaiting approval").

## Decisions

1. **Hotwire Native iOS** pinned exactly through SPM (1.3.2; the `rails-hotwire-native` Blueprint was checked against 1.3.1 and read against the 1.3.1 to 1.3.2 diff, which only makes the library's own script message handlers ignore messages from embedded frames).
2. **Targets:** the app `de.grekko.invoicing-ios` (display name "Rechnungen", the Copy table's `CFBundleDisplayName` row, approved with the Specification 2026-12-13), iPhone and iPad since 2026-12-19 (ADR 0005), iOS 26; one WidgetKit extension `de.grekko.invoicing-ios.RechnungsWidget` (`widget.md`). Both sign with the `keychain-access-groups` entitlement of `widget-access.md`.
3. **`Packages/InvoicingKit`** holds everything without UIKit, WebKit, WidgetKit or ActivityKit: `LinkPolicy`, `NativeAPI` answer classification, `DeviceRegistration`, `PushTarget` and the held target, `WidgetAPI`, `WidgetSummary` and its formatting, `WidgetAccess.parse` and the Keychain queries. `swift test` runs it on macOS.
4. **Cookies for native requests** come from `WKWebsiteDataStore.default().httpCookieStore` (G-HAUTH-5).
5. **Environment:** Debug registers `sandbox`, Release `production` (`aps-environment` per configuration).
6. **Debug only:** base URL from `defaults write de.grekko.invoicing-ios baseURL …`; the widget's from the `INVOICING_BASE_URL` build setting; `bin/stub-server` (Python stdlib) plays invoicing.grekko.de with Turbo pages, the `/session/new` sign-in, `/native/*`, a PDF and `/api/v1/widget`; pushes through `xcrun simctl push` from `payloads/`.
7. **Build number** the commit count, or one above App Store Connect's highest build if that is higher (set by `bin/testflight`, which tags the upload `testflight/<build>`), version 1.0, `ITSAppUsesNonExemptEncryption` false.
8. **No analytics, no crash reporting** beyond TestFlight's.
9. **URL scheme** `invoicing-ios`, with one route: `invoicing-ios://widget-access` (`widget-access.md`).

## The Main Operator's answers

- **2027-01-01, App-Mitteilungen**: replaces the entry of 2026-12-13 below. Invoicing sends only the reminder digest, and no mail next to it (its ADR-018); there is no overdue push. The app still opens an invoice from a push (AM-1).
- **2026-12-14, native tab bar**: "build native tabs from the main navigation": Dashboard, Kunden, Rechnungen, Einstellungen (`native-tabs.md`, ADR 0002). Reverses open question 3's default.
- **2026-12-13, Scriptable widget**: retire `grekko.scriptable-widgets` `widgets/invoicing.js` once the Rechnungs-Widget shows live data on the iPhone (`README.md`, open question 2); source removed on 2026-12-14.
- **2026-12-13, App-Mitteilungen**: both in v1, the overdue notice and the daily reminder digest, sent next to their mails, which stay (`README.md`, open question 1).
