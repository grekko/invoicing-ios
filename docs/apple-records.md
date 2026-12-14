# Apple records (created 2026-12-14)

Team ID: `G42DG8HWAK`

| Record | Value |
|---|---|
| App ID (app) | `de.grekko.invoicing-ios`, portal id `P8K997YKJX`. Existed already; Push Notifications switched on 2026-12-14 (In-App Purchase was already on). |
| App ID (widget) | `de.grekko.invoicing-ios.RechnungsWidget`. Existed already; left unchanged. |
| App Store Connect record | Apple ID `6846982108`, platform iOS, SKU `invoicing-ios`, primary language German (de-DE), full access |
| App Store Connect name | `Rechnungen – grekko` ("Rechnungen" is taken store-wide). The home-screen name stays "Rechnungen" (`CFBundleDisplayName`). |
| Profile (app) | `Invoicing iOS App Store`, uuid `44ba1fb0-890d-440b-a0ea-896f890da65a`, ACTIVE, expires 2027-10-29 |
| Profile (widget) | `Invoicing iOS RechnungsWidget App Store`, uuid `f9d11e4e-e6da-453c-a663-fcb6b1ba0443`, ACTIVE, expires 2027-10-29 |
| APNs key `Invoicing APNs` | **Not created.** Apple: "You have already reached the maximum allowed number of team scoped Keys for this service in production and sandbox environment." |

Keychain sharing needs no capability (team-prefix group). Push Notifications is the only capability the entitlements need.

## Profile note
Switching Push on invalidated the existing `Invoicing iOS App Store` profile (it was INVALID). It was deleted (id `S8VNYA2A98`) and `bin/make-profiles` recreated it. Any copy of the old profile in `~/Library/MobileDevice/Provisioning Profiles/` is stale.

## APNs key: open
The team already has two APNs keys (both Team Scoped, Sandbox & Production):
- `2KDWVWC8JA` Depot iOS APNs
- `379F5C574M` Command Center APNs

No `.p8` was downloaded. Options for Proposal #1821: reuse one of these keys (an APNs key works for all the team's apps; its `.p8` is already in that app's credentials), or the Main Operator revokes one in the portal and asks for a new `Invoicing APNs` key.
