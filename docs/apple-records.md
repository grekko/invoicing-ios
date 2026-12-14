# Apple records (created 2026-12-14)

Team ID: `G42DG8HWAK`

| Record | Value |
|---|---|
| App ID (app) | `de.grekko.invoicing-ios`, portal id `P8K997YKJX`. Existed already; Push Notifications switched on 2026-12-14 (In-App Purchase was already on). |
| App ID (widget) | `de.grekko.invoicing-ios.RechnungsWidget`, portal id `S88JM2WZ76`. Existed already. **Pending:** Data Protection capability (Complete) for the widget's `default-data-protection` entitlement (spec RW-10); not switched on yet, waits for the Main Operator's approval. |
| App Store Connect record | Apple ID `6846982108`, platform iOS, SKU `invoicing-ios`, primary language German (de-DE), full access |
| App Store Connect name | `Rechnungen – grekko` ("Rechnungen" is taken store-wide). The home-screen name stays "Rechnungen" (`CFBundleDisplayName`). |
| Profile (app) | `Invoicing iOS App Store`, uuid `44ba1fb0-890d-440b-a0ea-896f890da65a`, ACTIVE, expires 2027-10-29 |
| Profile (widget) | `Invoicing iOS RechnungsWidget App Store`, uuid `f9d11e4e-e6da-453c-a663-fcb6b1ba0443`, ACTIVE, expires 2027-10-29. **Pending:** lacks Data Protection; delete and remake with `bin/make-profiles` once the App ID has it. |
| APNs key `Invoicing APNs` | **Not created.** Apple: "You have already reached the maximum allowed number of team scoped Keys for this service in production and sandbox environment." |

Keychain sharing needs no capability (team-prefix group). Push Notifications is the only capability the entitlements need.

## Profile note
Switching Push on invalidated the existing `Invoicing iOS App Store` profile (it was INVALID). It was deleted (id `S8VNYA2A98`) and `bin/make-profiles` recreated it. The stale local copy `74217f0c-….mobileprovision` in `~/Library/Developer/Xcode/UserData/Provisioning Profiles/` was decoded (name matched, no `aps-environment`) and deleted; `~/Library/MobileDevice/Provisioning Profiles/` holds only the new `44ba1fb0`.

## APNs key: none created
The team already has two APNs keys (both Team Scoped, Sandbox & Production):
- `2KDWVWC8JA` Depot iOS APNs
- `379F5C574M` Command Center APNs

No APNs key was created and no `.p8` was downloaded. Decision (2026-12-14): Invoicing reuses Depot's key `2KDWVWC8JA`.
