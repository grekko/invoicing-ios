# 1. The widget's tokens live in a Keychain group the app and the widget share

Status: accepted 2026-12-13 (spec `widget-access.md`, decision 4: the first build's check)

The Rechnungs-Widget calls `/api/v1/widget` itself, with a bearer token and, behind Access Service Auth, a Cloudflare service token. Both are secrets the Mac never keeps (rails-companion-ios `native-api.md`). The app's Widget-Zugang pastes them from the clipboard into the Keychain, and the widget extension reads them there, so both targets carry `keychain-access-groups: [$(AppIdentifierPrefix)de.grekko.invoicing-ios.shared]`. The items are written with that group and `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`: they never leave this iPhone, not even in a backup.

The alternatives were an App Group's shared UserDefaults (plain text in the container, in backups) and WidgetKit configuration intents (the token typed into the widget's Edit sheet, stored per widget and readable in its configuration). Both keep a secret outside the Keychain.

The App Store profiles ("Invoicing iOS App Store" 44ba1fb0…, remade 2026-12-14 with Push, and "Invoicing iOS RechnungsWidget App Store" f9d11e4e…) list `keychain-access-groups` `G42DG8HWAK.*`, so this group needs no capability in the developer portal and no profile change. Checked with `security cms -D -i <profile>.mobileprovision | plutil -extract Entitlements xml1 -o - -`. If a later profile lists only explicit groups, the widget can't read the items and shows "Zugang fehlt" forever: check this again whenever a profile is remade.
