# Journey: The Widget-Zugang screen

Persona: the Main Operator. Screens: Terminal.app on the Mac, then on the iPhone the Widget-Zugang screen (a native SwiftUI sheet over the web view), then the Rechnungs-Widget.

The first build of `rails-companion-ios/reference/native-api.md`, "Where the tokens live" and "Putting the tokens on the iPhone": neither depot-ios nor command-center-ios has built it, so the Implementation records what the first build shows (decision 4).

## Decisions

1. **Shared Keychain:** the app and the widget extension both carry `keychain-access-groups: [$(AppIdentifierPrefix)de.grekko.invoicing-ios.shared]`. Three generic-password items, service `de.grekko.invoicing-ios.widget`, accounts `api-token`, `cf-access-client-id`, `cf-access-client-secret`, written with that access group and `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`.
2. **Reached three ways:** a tap on the widget in its "Zugang fehlt" state (`invoicing-ios://widget-access`, RW-4), the Home Screen quick action `access.title` (long press on the app icon), and the URL in Debug (`xcrun simctl openurl`). No button in the web UI.
3. **Values never show:** the screen shows only whether each item is stored, never a value, and has no field to type into.
4. **First-build check:** `security cms -D -i <profile>.mobileprovision | plutil -extract Entitlements.keychain-access-groups json -o - -` lists `G42DG8HWAK.*` for both App Store profiles; the result goes into an ADR.

## The Main Operator's steps (native-api.md, "Putting the tokens on the iPhone")

0. Once, if `security find-generic-password -s invoicing-widget-api-token -w` says "could not be found" (it did on 2026-12-14): copy Invoicing's existing `widget_api.token` into the Mac Keychain without showing it, in Terminal.app: `cd ~/scm/grekko.invoicing`, then `bin/rails runner 'print Rails.application.credentials.dig(:widget_api, :token)' | pbcopy`, then `security add-generic-password -U -s invoicing-widget-api-token -a $USER -w` (paste at both prompts), then `pbcopy </dev/null`. Check: `security find-generic-password -s invoicing-widget-api-token -w | tr -d '\n' | wc -c` prints a length above 0.
1. Once, after Invoicing's Service Auth switch for `/api`: create the service token `invoicing iphone-widget` (non-expiring) in the Cloudflare dashboard and add it to the Service Auth policy of `invoicing.grekko.de/api`. Before that switch the one-line form below is enough.
2. In Terminal.app (fish, so the snippet runs in `bash -c`), three lines on the clipboard:
   ```bash
   bash -c 'read -rs -p "Client ID: " id; echo; read -rs -p "Client Secret: " secret; echo; { security find-generic-password -s invoicing-widget-api-token -w; printf "%s\n%s\n" "$id" "$secret"; } | pbcopy'
   ```
   Only the bearer token (one line): `security find-generic-password -s invoicing-widget-api-token -w | pbcopy`.
3. On the iPhone: Widget-Zugang › the paste button.
4. Back on the Mac: `pbcopy </dev/null`.

## Acceptance criteria

- **WA-1** Given `invoicing-ios://widget-access` or the quick action, then the app shows Widget-Zugang as a sheet over the current page: `access.title`, `access.body`, the rows `access.token` and `access.service` each with `access.stored` or `access.missing`, a system `PasteButton`, and `access.done`. A cold launch from the quick action shows the sheet over the first page.
- **WA-2** Given the clipboard holds three non-empty lines (trimmed; empty lines dropped), when the Main Operator taps the paste button, then the app writes `api-token`, `cf-access-client-id` and `cf-access-client-secret` (update, else add), empties `UIPasteboard.general`, calls `WidgetCenter.shared.reloadAllTimelines()`, and shows `access.saved` with both rows `access.stored`. iOS shows no paste prompt (`PasteButton`).
- **WA-3** Given one non-empty line, then only `api-token` is written; the two `cf-access-client-*` items stay as they were (Cloudflare shows a secret once, and the Mac keeps no copy). The rest as WA-2.
- **WA-4** Given two lines, four or more, or nothing, then nothing is written, the clipboard stays, and `access.invalid` shows.
- **WA-5** Given the items are stored, when the iPhone is locked, then the widget's refresh still reads them (`AfterFirstUnlockThisDeviceOnly`); they are not in a backup and not in iCloud Keychain.
- **WA-6** Given a Release build, then neither the app nor the extension logs or shows a value, and no value is compiled in (`bin/release-gate`).

## Kit tests

`WidgetAccess.parse` (one line, three lines, whitespace and empty lines, two lines, four lines, empty: WA-2 to WA-4) and the Keychain query dictionaries (service, accounts, access group, accessibility) built for each write and read.
