# Journey: The Rechnungs-Widget

Persona: the Main Operator. Screens: the iOS Home Screen with the Rechnungs-Widget (small or medium), the Lock Screen with its rectangular form, then the Rechnungen-App.

## Data (contract: Invoicing ADR-021, `app/services/widget_summary.rb`)

`GET https://invoicing.grekko.de/api/v1/widget` with `Authorization: Bearer <widget_api.token>` and nothing else (`widget-access.md`). The widget endpoint stands on its rate limit (60 per minute before the token check) and a 512-bit bearer token (constant-time compare) alone; Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20. A wrong token gets a bare 401, then 429 on rate limit. Money is a fixed-2 string (`"11245.50"`), dates ISO 8601. The widget reads `generated_at`, `year`, `open.count`/`open.gross` (every issued, unpaid invoice, overdue ones included), `overdue.count`/`overdue.gross`, `drafts.count`/`drafts.gross`, `paid_ytd.count`/`paid_ytd.gross`, and `invoices[]` (the open invoices, most overdue first, at most 8: `id`, `customer`, `gross`, `days_overdue`, `overdue`). Decoding fails without any of these but `generated_at`. It ignores the rest, among them `months`, `paid_months`, `overdue.max_days_overdue` and the invoices' `number` and `due_date`. Fixture: `payloads/widget.json` (made-up figures; Kit tests and `bin/stub-server`).

## Decisions

1. **Figures are gross** (what the customer pays and what arrives), as the Dashboard's open totals.
2. **Euros whole**, German separators, rounded once half away from zero: `"11245.50"` shows `11.246 €`, `"0.00"` shows `0 €`. The invoice list in the app has the cents.
3. **Colour** (`AGENTS.md`, Colour): overdue is orange with the word `widget.overdue` and the `exclamationmark.triangle.fill` symbol as the second signal; nothing overdue is plain text, never green. Black background, white text, in light and dark mode alike. The Lock Screen form is monochrome, so there the word and symbol carry it alone.
4. **The last good answer** is cached in the extension's own container, so an offline refresh still shows figures.
5. **Refresh:** one request per timeline, the next asked for after 15 minutes (iOS decides the real interval). A second entry at the next local midnight makes the time show its date (RW-6).
6. **Where the request runs:** in the extension, with the token from the shared Keychain (`rails-companion-ios/reference/native-api.md`, "A widget's timeline"). Only an answer from `invoicing.grekko.de` (Debug: the `INVOICING_BASE_URL` build setting's host) counts; redirects are not followed (a 3xx is "access missing").
7. **Families:** small, medium and the Lock Screen rectangle on iPhone; on iPad medium and the Lock Screen rectangle, since small is about 135 pt wide there (ADR 0005, as the Depot's Positionen-Widget). Not checked on the iPad simulator: the widget gallery.

## Acceptance criteria

- **RW-1** Given the token is right, then the small widget shows `widget.open` with `open.gross` (`11.246 €`) and `open.count` beneath it, then the overdue line (RW-2), then the footer time. The medium widget shows the same on its left plus `widget.paid` (with `year`) and `paid_ytd.gross`, and `widget.drafts` with `drafts.count` when it is above 0; its right half lists up to 3 rows of `invoices[]` (RW-3).
- **RW-2** Given `overdue.count` above 0, then the overdue line shows the symbol, `widget.overdue`, `overdue.count` and `overdue.gross` in orange (`⚠ Überfällig 2 · 3.100 €`). Given 0, then it shows `widget.overdue.none` in plain text.
- **RW-3** Given an invoice row (medium), then it shows `customer` (cut with "…"), `gross` and, when `overdue` is true, `days_overdue` as `widget.overdue.days` (`34 T`) in orange after the symbol; a row that is not overdue has no day figure and no colour. Rows keep the server's order.
- **RW-4** Given no token in the Keychain, or an answer of 401 (wrong bearer token), 403 or an unexpected 3xx redirect, then the widget shows `widget.access.missing` and `widget.access.hint` and no figures; a tap opens Widget-Zugang (`invoicing-ios://widget-access`, WA-1). No token sends no request.
- **RW-5** Given Invoicing can't be reached (offline, 429, 5xx, HTML, another host), then the widget keeps the last good figures and its footer reads `<time> · widget.stale` in yellow. Without any earlier answer it shows `widget.unreachable`.
- **RW-6** Given an answer, then the footer time is `generated_at` in the device's time zone: `17:04` when that is today, else with the date, `13.12. 17:04`.
- **RW-7** Given the Lock Screen (accessory rectangular), then it shows `widget.open` with `open.gross` on the first line and the overdue line of RW-2 (symbol, word, count, amount) or `widget.overdue.none` on the second; in the states of RW-4 and RW-5 it shows the same words as the Home Screen forms. Checked on the device on 2026-12-14 (build 23, stale state; build 32 under the Data Protection entitlement, RW-10): nothing cut off.
- **RW-8** When the Main Operator taps the widget with figures, then the app opens where it was.
- **RW-9** Given amounts of six figures (`"123456.78"`), then the small widget still shows them whole on one line (`123.457 €`), shrinking to no less than 85 % before cutting with "…"; tabular digits throughout.
- **RW-10** Given the iPhone is locked (Lock Screen, StandBy, Always On), then WidgetKit shows the placeholder (`Provider.placeholder`: made-up figures, no state text) in place of the widget: the extension carries `com.apple.developer.default-data-protection` = `NSFileProtectionComplete` (`project.yml`). The content shows after unlock. Checked on the device on 2026-12-14 (build 32, the blueprint's `native-api.md` "Device test, to be done once"): the placeholder while locked and in StandBy, the real figures back after unlock, and `widget.unreachable` never shown. The Application Support cache `letzte-antwort.json` stays under `NSFileProtectionComplete`; it does not move to `UserDefaults`. Open (the Main Operator confirmed on 2026-12-15 that it was not tested): the row "locked, a reload whose fetch fails (no connection)" of that device test; the cache file stays until that row is run.

## Kit tests

`InvoicingKit` `WidgetAPI` (the request with the bearer token only, the classification of RW-4 and RW-5 by status, content type and host) and `WidgetSummary` (decoding the fixture, euro formatting of decision 2 and RW-9, the overdue line of RW-2, rows of RW-3, the time of RW-6), against `payloads/widget.json`. Retrofit check "Widget tokens" (blueprint `retrofit-checks.md`): `WidgetTests.swift` keeps asserting that the `CF-Access-Client-*` headers are absent; that is the check's allowed "stays".
