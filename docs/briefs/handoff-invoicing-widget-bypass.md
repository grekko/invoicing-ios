Invoicing: narrow the Cloudflare Access Bypass from all of `/api` to exactly `/api/v1/widget`, the rest of `/api` under Service Auth

> **Superseded (2026-12-20):** Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20. Today the widget endpoint (`GET /api/v1/widget`) stands on its rate limit (60 per minute before the token check) and a 512-bit bearer token (constant-time compare) alone, and `/api/*` uses bearer tokens with no Access Bypass or Service Auth layer. The original 2026-12-14 Handoff brief is kept below for history.

## Why
The Main Operator approved (2026-12-14) one widget pattern for every companion app: the widget calls `GET /api/v1/widget` with its own read-only bearer token `widget_api.token` and nothing else; no Cloudflare service token goes on the iPhone (`rails-nas-app/reference/api.md`, rules 6 and 8 and "The widget endpoint"; `rails-companion-ios/reference/native-api.md`, "The widget pattern"). The iOS side (repo `grekko/invoicing-ios`) sends the bearer token only and maps a 3xx to "Zugang fehlt", so it works under today's Bypass on all of `/api` and after this change alike.

## What
1. Cloudflare Access: the Bypass application covers exactly `invoicing.grekko.de/api/v1/widget`; the rest of `/api` (`/api/v1/ping` and any other path) is behind the Service Auth policy.
2. `docs/adr/` note for it, and `docs/api.md` names only the Mac Keychain item `invoicing-widget-api-token` (no iPhone service token).
3. Rails rules for the endpoint as in "The widget endpoint": 60/min rate limit before the token check, answer never logged, the widget token gets 401 on every other path.

## Agreed with the Main Operator (do not reopen)
- The Scriptable widget (`grekko.scriptable-widgets`, `widgets/invoicing.js`) keeps sharing `widget_api.token` until it retires (recorded exception, 2026-12-14, rule 6).

## Done when
`curl -s -o /dev/null -w '%{http_code}' https://invoicing.grekko.de/api/v1/widget` answers 401 (no token, from the app, not Access) and any other `/api` path without a service token answers Access's redirect or 403.
