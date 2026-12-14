Invoicing: server side for the Rechnungen-App (iPhone, Hotwire Native): native test, path configuration, /native/devices, App-Mitteilungen from the NAS, widget tokens in docs/api.md

## Why
On 2026-12-13 the Main Operator asked for an iOS companion app for Invoicing (repo `grekko/invoicing-ios`, Project "Invoicing iOS", Blueprint `rails-companion-ios`). It shows Invoicing's web UI through Hotwire Native and adds the Rechnungs-Widget and App-Mitteilungen. The Main Operator approved its Specification on 2026-12-13; the contract below is its section "Contract with Invoicing" (`~/scm/invoicing-ios/docs/spec/README.md`). The app is built in parallel against `bin/stub-server`.

## Agreed with the Main Operator (do not reopen)
- App-Mitteilungen in v1: the overdue notice and the daily reminder digest, each sent next to its mail, which stays (the Main Operator, 2026-12-13).
- The Scriptable widget (`grekko.scriptable-widgets`, `widgets/invoicing.js`) retires once the Rechnungs-Widget shows live data on the iPhone (the Main Operator, 2026-12-13). Until then it keeps working as the Service Auth switch for `/api` leaves it.
- `GET /api/v1/widget` keeps its shape (ADR-021). The app reads `generated_at`, `year`, `open`, `overdue` (with `max_days_overdue`), `drafts`, `paid_ytd` and `invoices[]` (`id`, `number`, `customer`, `gross`, `due_date`, `days_overdue`, `overdue`).

Your alignment to the rails-nas-app Blueprint already covers `docs/api.md`, the ping endpoint and moving `invoicing.grekko.de/api` from the Bypass to Service Auth. Nothing here repeats it; the app's widget sends `CF-Access-Client-Id` / `CF-Access-Client-Secret` whenever they are stored, so it works before and after that switch.

## Work
Follow `~/.claude/skills/rails-hotwire-native/SKILL.md`, "Add a native app to an existing Rails app", with these specifics:

1. **Turbo on every page, checked with the app's user agent.** Turbo already loads in `<head>` (importmap), no view has a `<script>` in `<body>`, forms answer 303 or 422. Add `test/integration/native_test.rb` (from `rails-hotwire-native` `files/rails/`) with the user agent `Rechnungen-App; app-version: 1.0; Hotwire Native iOS; Turbo Native iOS; bridge-components: []`: every page renders 200 with Turbo in `<head>` and no `<script>` in `<body>`. `allow_browser versions: :modern` stays. A submit that may take seconds (mite pull, Rechnung ausstellen, Rechnung senden) answers within about 2 s, or a native user taps twice; measure and fix what doesn't.
2. **`GET /native/path_configuration/ios.json`** from a controller, behind Access and Basic Auth like every page, serving exactly:
   ```json
   { "settings": {},
     "rules": [
       { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
       { "patterns": ["/new$", "/edit$"], "properties": { "pull_to_refresh_enabled": false } } ] }
   ```
   `Native::BaseController` and `Native::PathConfigurationsController` from `rails-hotwire-native` `files/rails/`, adapted to Invoicing's Basic Auth (`ApplicationController#require_http_basic_auth`, ADR-004/017), not Rails' generated authentication. A test pins the JSON.
3. **Dashboard title:** `content_for :title, "Dashboard"` (the native bar shows `<title>`; every other page has one).
4. **`POST /native/devices`** with JSON `{"apns_token": "<lowercase hex>", "environment": "sandbox" | "production"}`: upsert per token (32 to 200 hex characters), 204; 422 on bad input; 415 without `Content-Type: application/json`. Behind Access and the `invoicing_auth` cookie like every page; CSRF skipped on `/native/*` only. The app posts after the first signed-in page and on every launch.
5. **App-Mitteilungen from the NAS** over APNs with an APNs key in its credentials (ADR-013), as Depot does (`~/scm/grekko.depot`: `AppMitteilung`, its ADR 0018 and 0022; `rails-hotwire-native/reference/push.md`, "Single-user or team app, iOS only"). Topic `de.grekko.invoicing-ios`, APNs host by the token's `environment`. The APNs key: Depot's key `2KDWVWC8JA` (team `G42DG8HWAK`), reused because the team is at Apple's limit of keys; it goes into Invoicing's credentials without passing through a chat (decided 2026-12-14).
   - Next to `OverdueInvoiceMailer#overdue` (ADR-018), at the same fire time and only when the mail would send. Example: `~/scm/invoicing-ios/docs/spec/payloads/overdue.apns` (title "Rechnung überfällig", body number · customer · gross, fällig seit <due_date>; `path` `/invoices/<id>`).
   - Next to `ReminderSweepJob`'s digest, whenever it sends: `docs/spec/payloads/digest.apns` (title "Rechnungs-Erinnerungen", one line of counts, the month-start line; `path` `/`).
   - Each: `aps.alert.title`, `aps.alert.body`, `aps.sound` `default`, `aps.thread-id` `invoicing`, `aps.interruption-level` `active`, relative `path`. The wording is yours.
   - Forget a device on 410, `BadDeviceToken`, `DeviceTokenNotForTopic`; retry 5xx, 429, `ExpiredProviderToken`. A failed send is logged (Sentry) and never stops or fails the mail.
6. **Widget tokens in `docs/api.md`** (`rails-companion-ios/reference/native-api.md`, "Putting the tokens on the iPhone", step 1): the Mac's Keychain item `invoicing-widget-api-token` holding `widget_api.token` (create it by `rails-nas-app/reference/api.md` "Setup" if it is missing; the Main Operator stores the value), and the service token `invoicing iphone-widget`, which the Main Operator creates (non-expiring) in the Cloudflare dashboard and adds to the Service Auth policy of `invoicing.grekko.de/api` once it is on Service Auth. Never a value; the Mac keeps no copy of the iPhone's service token.
7. **An ADR and glossary terms** for the app: Rechnungen-App, App-Mitteilung, Geräte-Token, pointing to `~/scm/invoicing-ios/GLOSSARY.md`.

## Done when
- `bin/rails test` green, with `native_test.rb`, the path configuration JSON test, `/native/devices` (auth, 204 upsert, 415, 422) and the APNs payload and forget rules tested.
- Deployed to the NAS; `https://invoicing.grekko.de/native/path_configuration/ios.json` answers the JSON above in a signed-in browser.
- A test App-Mitteilung (a rake task, like Depot's `app_mitteilung:test`) reaches a registered device once the Main Operator has the app from TestFlight.
- `docs/api.md` names both widget tokens. The Handback names anything that changed in this contract, so Project "Invoicing iOS" can follow.
