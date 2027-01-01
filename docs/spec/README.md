# Specification: Rechnungen-App v1

Stage Specification of the `rails-companion-ios` Blueprint (`ios-app-pipeline/reference/specification.md` without the design system). Audit, Design System, Journeys and Mockups are skipped: the app shows the existing Invoicing web UI, so the "screens" are live pages of invoicing.grekko.de, the only Persona is the Main Operator, and no spec has "Mockup deltas".

## What the app adds to the web UI

The Brief asked which widgets, Live Activities, pushes and Lock Screen actions are worth having for Invoicing. The answer, each with its reason:

| Addition | In v1? | Why |
|---|---|---|
| The whole web UI through Hotwire Native, with Invoicing's own sign-in page (Anmeldung) | yes | The base of every companion app; Invoicing's login is the Rails 8 login (Invoicing ADR-023), its session cookie permanent. (Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20.) |
| Invoice PDFs and the mite export in a native preview with the share sheet | yes | The PDFs open in a new tab in Safari today; on the phone they should open in place and go on to Mail or Files. |
| The Rechnungs-Widget (Home Screen small and medium, Lock Screen rectangular) | yes | Open, overdue and paid-this-year figures are what the Main Operator checks most (Invoicing ADR-021); the endpoint already exists. |
| The Widget-Zugang screen (bearer token into the shared Keychain) | yes | `reference/native-api.md`: an app with private figures needs the widget's 512-bit bearer token on the device. |
| App-Mitteilungen: the reminder digest | yes (open question 1) | Since 2027-01-01 the digest is Invoicing's only App-Mitteilung and no mail goes with it (Invoicing ADR-018); a tap opens the Dashboard. The app also opens an invoice from a push (AM-1). Costs one APNs sender and `/native/devices` on Invoicing. |
| A Live Activity | no | Invoicing has no live, minutes-long event to follow; an invoice changes state only when the Main Operator acts. |
| A Lock Screen or widget action (mark paid, issue, send) | no | Issue, e-mail and mark-paid are irreversible or stay in the browser by Invoicing's own rules (ADR-022, its `CLAUDE.md`); a one-tap action from the Lock Screen is the wrong place for them. The Lock Screen gets the read-only widget instead. |
| A native tab bar | yes (open question 3, reversed 2026-12-14) | Asked for by the Main Operator on 2026-12-14; `native-tabs.md`, ADR 0002. |

## Files

| Journey | File | Prefix |
|---|---|---|
| Anmeldung and browsing the web UI | `anmeldung-and-browse.md` | `AB` |
| Open an invoice PDF or mite export | `files.md` | `DF` |
| The Rechnungs-Widget | `widget.md` | `RW` |
| The Widget-Zugang screen | `widget-access.md` | `WA` |
| Open an App-Mitteilung | `app-mitteilung.md` | `AM` |
| The native tab bar | `native-tabs.md` | `NT` |

Companion files: `decisions.md` (specification decisions), `path-configuration.md` (Hotwire Native path rules), `payloads/` (the widget fixture and push payloads, used by the Kit tests, `bin/stub-server` and `xcrun simctl push`). A spec nearing 50 KB (`bin/md-size` warns at 48 KB) splits at its headings into parts flat beside it.

Until the server side is live, the app is checked against `bin/stub-server`.

## Contract with Invoicing

The server belongs to the Project "Invoicing"; this repo never edits `~/scm/grekko.invoicing`. What the app needs from it, handed over as one Handoff once this spec is approved. Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20: pages and `/native/*` are behind Invoicing's Rails login alone (pages redirect to `/session/new`, `/native/*` answer 401 without a session; only `/session/new` (throttled) and `/up` are public), and `/api/*` uses bearer tokens.

1. **Turbo on every page, checked with the app's user agent.** Turbo already loads in `<head>` through importmap, no view has a `<script>` in `<body>`, and forms answer 303 or 422. Add `test/integration/native_test.rb` (`rails-hotwire-native` `files/rails/`) with the user agent `Rechnungen-App; app-version: 1.0; Hotwire Native iOS; Turbo Native iOS; bridge-components: []`: every page renders 200 with Turbo in `<head>` and no `<script>` in `<body>`. `allow_browser versions: :modern` stays (depot has it too and its app passes). A submit that may take seconds (mite pull, Rechnung ausstellen, Rechnung senden) answers within about 2 s, or a native user taps twice.
2. **`GET /native/path_configuration/ios.json`**, served from a controller behind Invoicing's Rails login like every page (answering 401 without a session), with exactly the rules of `path-configuration.md` (including `/session/new` with `replace_root`). `Native::BaseController` and `Native::PathConfigurationsController` from `rails-hotwire-native` `files/rails/`.
3. **A page title on the Dashboard:** `content_for :title, "Dashboard"`. Every other page has one; the native bar shows the `<title>`, so the Dashboard would read "Rechnungssystem".
4. **`POST /native/devices`** (only with App-Mitteilungen, open question 1) with JSON `{"apns_token": "<lowercase hex>", "environment": "sandbox" | "production"}`: upsert per token (32 to 200 hex characters), 204; 422 on bad input; 415 without `Content-Type: application/json`. Behind Invoicing's Rails login and session cookie like every page (answering 401 without a session), CSRF skipped on `/native/*` only. The app posts after the first signed-in page and on every launch.
5. **App-Mitteilungen sent from the NAS** (only with open question 1) over APNs with the APNs key shared with another app of the Main Operator in Invoicing's credentials (the team is at Apple's key limit; decided 2026-12-14), sending as Depot does (Depot `AppMitteilung`, ADR 0018/0022; `rails-hotwire-native/reference/push.md`, "Single-user or team app"). Topic `de.grekko.invoicing-ios`, host by the token's `environment`. One sender since 2027-01-01, `ReminderSweepJob`, which sends the reminder digest (`payloads/digest.apns`); Invoicing's ADR-018 says when it goes out. No mail goes with it, and `OverdueInvoiceMailer` sends nothing. `payloads/overdue.apns` is an example of a push that opens an invoice (AM-1); Invoicing doesn't send one today.

   Each payload has `aps.alert.title`, `aps.alert.body`, `aps.sound` `default`, `aps.thread-id` `invoicing`, `aps.interruption-level` `active`, and a relative `path`. The wording in the payload files is an example; the text is Invoicing's. Forget a device on 410, `BadDeviceToken` or `DeviceTokenNotForTopic`; a failed send is logged.
6. **The widget endpoint stays as it is.** `GET /api/v1/widget` with `Authorization: Bearer <widget_api.token>` (ADR-021). The app reads `generated_at`, `year`, `open`, `overdue`, `drafts`, `paid_ytd` and `invoices[]` (`id`, `customer`, `gross`, `days_overdue`, `overdue`). The contract also keeps `overdue.max_days_overdue` and the invoices' `number` and `due_date`, which the app doesn't read today; a change to any of these fields needs `/api/v2` or this app changing first. The widget endpoint stands on its rate limit (60 per minute, checked before the token) and a 512-bit bearer token (constant-time compare) alone; Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20. A wrong token gets a bare 401 (then 429 on rate limit), and the widget maps 401, 403 or any unexpected 3xx to "Zugang fehlt".
7. **Token named in `docs/api.md`** (`rails-companion-ios/reference/native-api.md`, "Putting the token on the iPhone", step 1): the login `invoicing-widget-api-token` (read on the Mac with `~/.claude/skills/access/login read`) holding `widget_api.token`. Bearer token only (no Cloudflare service token; Access was removed on 2026-12-20).
8. **The hidden web navigation drives the tab bar** (`docs/briefs/handoff-invoicing-native-tabs.md`, superseding Proposal #1883; ADR 0003, NT-8, NT-11): for a user agent with `native-tabs/`, `nav.app-nav` is rendered with `hidden`, not removed. Its tab links carry `data-native-tab-icon` (an SF Symbol), and a Stimulus `BridgeComponent` named `tabs` (hotwire-native-bridge, pinned through importmap) sends `connect` with `{"tabs": [{"title", "path", "icon"}]}` in the links' order. The Dashboard link (`/`) stays the first tab link: a list that starts with another is ignored and the app keeps its last list. Invoicing matches on the `native-tabs/` token only. The app's user agent ends `native-tabs/1; Hotwire Native iOS; Turbo Native iOS; bridge-components: [tabs]`.
9. **An Invoicing ADR and glossary terms** for the app: Rechnungen-App, App-Mitteilung, Geräte-Token, pointing to this repo.

## Open questions, defaulted to the recommendation

1. **App-Mitteilungen in v1?** Decided 2026-12-13 by the Main Operator: yes, both the overdue notice and the daily digest, next to their mails, which stay. Changed 2027-01-01 by the Main Operator (Invoicing ADR-018): only the reminder digest is sent, and no mail goes with it.
2. **The Scriptable widget** (`grekko.scriptable-widgets`, `widgets/invoicing.js`, source removed) shares `widget_api.token` with this app's widget against `/api/v1/widget` (which stands on its rate limit and 512-bit bearer token alone since Access was removed on 2026-12-20). Decided 2026-12-13 by the Main Operator: retire it once the Rechnungs-Widget shows live data. Source removed on 2026-12-14 (`grekko.scriptable-widgets` commit a0339aa); the shared-token exception (Main Operator, 2026-12-14, `rails-nas-app/reference/api.md`, rule 6) ends once the widget and its script are off the iPhone too (not confirmed on 2026-12-31).
3. **Native tab bar?** Default was no. Decided 2026-12-14 by the Main Operator: yes, one tab per link of Invoicing's main navigation (`native-tabs.md`, ADR 0002).
4. **A tap on the widget** opens the app where it was, not a given page; in the "Zugang fehlt" state it opens Widget-Zugang (WA-1). Default: as written; a tap on one invoice row opening that invoice can follow.
5. **iPad?** Default was iPhone only (`TARGETED_DEVICE_FAMILY 1`). Decided 2026-12-19 by the Main Operator: yes, as the Depot-App (ADR 0005).
6. **Ask for notifications when?** Right after the Anmeldung, on the first signed-in page (as depot).

## Copy

Native strings, German, in the String Catalogs `App/Localizable.xcstrings` and `RechnungsWidget/Localizable.xcstrings`. The web pages' text is Invoicing's. Approved by the Main Operator with the Specification on 2026-12-13, the rows marked "approved 2026-12-14" or "approved 2026-12-15" on that day, as written.

| Key | Text | Where |
|---|---|---|
| `CFBundleDisplayName` | Rechnungen | Home Screen name (alternatives: Invoicing, Rechnungssystem) |
| `error.offline.title` | Keine Verbindung | connection error (AB-10) |
| `error.offline.body` | Rechnungen ist nicht erreichbar. | connection error |
| `error.retry` | Erneut versuchen | connection error |
| `file.failed` | Datei konnte nicht geladen werden. | file preview (DF-3) |
| `widget.name` | Rechnungen | widget gallery |
| `widget.description` | Offene und überfällige Rechnungen. | widget gallery |
| `widget.open` | Offen | widget (RW-1) |
| `widget.overdue` | Überfällig | widget (RW-2) |
| `widget.overdue.none` | Nichts überfällig | widget (RW-2) |
| `widget.overdue.days` | %d T | widget row (RW-3) |
| `widget.paid` | Bezahlt %d | widget (RW-1, year) |
| `widget.drafts` | 1 Entwurf / %d Entwürfe | widget (RW-1); the singular approved 2026-12-14 |
| `widget.stale` | nicht aktualisiert | widget (RW-5) |
| `widget.unreachable` | Rechnungen nicht erreichbar | widget (RW-5) |
| `widget.access.missing` | Zugang fehlt | widget (RW-4) |
| `widget.access.hint` | Tippen › Widget-Zugang | widget (RW-4) |
| `tab.dashboard` | Dashboard | the built-in Tab list, until Invoicing sends one (NT-1, NT-11; the web navigation's own word; approved 2026-12-15). Once a list is stored, the tab titles are the web navigation's link texts. |
| `tab.customers` | Kunden | the built-in Tab list (as the web navigation; approved 2026-12-15) |
| `tab.invoices` | Rechnungen | the built-in Tab list (as the web navigation; approved 2026-12-15) |
| `tab.settings` | Einstellungen | the built-in Tab list (as the web navigation; approved 2026-12-15) |
| `access.title` | Widget-Zugang | screen title, Home Screen quick action |
| `access.body` | Kopiere am Mac den Zugang in die Zwischenablage und setze ihn hier ein. Der Wert bleibt nur im Schlüsselbund dieses Geräts. | Widget-Zugang ("Der Wert" approved 2026-12-14, replaces "Die Werte"; "dieses Geräts" in place of "dieses iPhones" approved 2026-12-19, the app runs on iPad too) |
| `access.token` | Widget-Schlüssel | Widget-Zugang status row |
| `access.stored` | gespeichert | status row value |
| `access.missing` | fehlt | status row value |
| `access.saved` | Gespeichert. | after a paste (WA-2) |
| `access.invalid` | Die Zwischenablage enthält keinen Zugang (eine Zeile). | after a paste (WA-3; "(eine Zeile)" approved 2026-12-14, replaces "(1 oder 3 Zeilen)") |
| `access.failed` | Nicht gespeichert: Der Schlüsselbund hat abgelehnt. Bitte erneut einsetzen. | a Keychain write failed; the clipboard is kept (approved 2026-12-14) |
| `access.done` | Fertig | Widget-Zugang |
