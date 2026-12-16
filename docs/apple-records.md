# Apple records (created 2026-12-14)

Team ID: `G42DG8HWAK`

| Record | Value |
|---|---|
| App ID (app) | `de.grekko.invoicing-ios`, portal id `P8K997YKJX`. Existed already; Push Notifications switched on 2026-12-14 (In-App Purchase was already on). |
| App ID (widget) | `de.grekko.invoicing-ios.RechnungsWidget`, portal id `S88JM2WZ76`. Existed already. Data Protection (level Complete) switched on 2026-12-14 for the widget's `default-data-protection` entitlement (spec RW-10), through `bin/asc` (`POST /v1/bundleIdCapabilities`, `DATA_PROTECTION`, `DATA_PROTECTION_PERMISSION_LEVEL` = `COMPLETE_PROTECTION`): the API accepts it. |
| App Store Connect record | Apple ID `6846982108`, platform iOS, SKU `invoicing-ios`, primary language German (de-DE), full access |
| App Store Connect name | `Rechnungen - grekko` (plain hyphen; "Rechnungen" is taken store-wide, every companion app carries the suffix " - grekko"; changed from the en-dash form on 2026-12-16 through `appInfoLocalizations`). The home-screen name stays "Rechnungen" (`CFBundleDisplayName`). |
| Profile (app) | `Invoicing iOS App Store`, uuid `44ba1fb0-890d-440b-a0ea-896f890da65a`, ACTIVE, expires 2027-10-29 |
| Profile (widget) | `Invoicing iOS RechnungsWidget App Store`, uuid `6b722405-14eb-4908-bb50-0242fa393893`, ACTIVE, expires 2027-10-29. Remade 2026-12-14 (the earlier `f9d11e4e-…`, id `26S8U3Y948`, was INVALID once Data Protection was on; deleted, with its local copy). Entitlements list `com.apple.developer.default-data-protection` = `NSFileProtectionComplete` and `keychain-access-groups` `G42DG8HWAK.*`. |
| APNs key `Invoicing APNs` | **Not created.** Apple: "You have already reached the maximum allowed number of team scoped Keys for this service in production and sandbox environment." |

Keychain sharing needs no capability (team-prefix group). The entitlements need two capabilities: Push Notifications (app) and Data Protection, level Complete (widget).

## Profile note
Switching Push on invalidated the existing `Invoicing iOS App Store` profile (it was INVALID). It was deleted (id `S8VNYA2A98`) and `bin/make-profiles` recreated it. The stale local copy `74217f0c-….mobileprovision` in `~/Library/Developer/Xcode/UserData/Provisioning Profiles/` was decoded (name matched, no `aps-environment`) and deleted; `~/Library/MobileDevice/Provisioning Profiles/` holds only the new `44ba1fb0`.

## APNs key: none created
The team already has two APNs keys (both Team Scoped, Sandbox & Production):
- `2KDWVWC8JA` Depot iOS APNs
- `379F5C574M` Command Center APNs

No APNs key was created and no `.p8` was downloaded. Decision (2026-12-14): Invoicing reuses Depot's key `2KDWVWC8JA`.
