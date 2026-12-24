# Journey: The Widget-Zugang screen

Persona: the Main Operator. Screens: Terminal.app on the Mac, then on the iPhone the Widget-Zugang screen (a native SwiftUI sheet over the web view), then the Rechnungs-Widget.

The first build of `rails-companion-ios/reference/native-api.md`, "The widget pattern" and "Putting the token on the iPhone": neither depot-ios nor command-center-ios has built it, so the Implementation records what the first build shows (decision 4).

## Decisions

1. **Shared Keychain:** the app and the widget extension both carry `keychain-access-groups: [$(AppIdentifierPrefix)de.grekko.invoicing-ios.shared]`. One generic-password item, service `de.grekko.invoicing-ios.widget`, account `api-token`, written with that access group and `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`.
2. **Reached three ways:** a tap on the widget in its "Zugang fehlt" state (`invoicing-ios://widget-access`, RW-4), the Home Screen quick action `access.title` (long press on the app icon), and the URL in Debug (`xcrun simctl openurl`). No button in the web UI.
3. **Values never show:** the screen shows only whether the item is stored, never a value, and has no field to type into.
4. **First-build check:** `security cms -D -i <profile>.mobileprovision | plutil -extract Entitlements.keychain-access-groups json -o - -` lists `G42DG8HWAK.*` for both App Store profiles; the result goes into an ADR.

## The Main Operator's steps (native-api.md, "Putting the token on the iPhone")

0. Once, if `security find-generic-password -s invoicing-widget-api-token -w` says "could not be found" (it did on 2026-12-14): copy Invoicing's existing `widget_api.token` into the Mac Keychain without showing it, in Terminal.app: `cd ~/scm/grekko.invoicing`, then `bin/rails runner 'print Rails.application.credentials.dig(:widget_api, :token)' | pbcopy`, then `security add-generic-password -U -s invoicing-widget-api-token -a $USER -w` (paste at both prompts), then `pbcopy </dev/null`. Check: `security find-generic-password -s invoicing-widget-api-token -w | tr -d '\n' | wc -c` prints a length above 0.
1. In Terminal.app, the bearer token (one line) on the clipboard: `security find-generic-password -s invoicing-widget-api-token -w | pbcopy`.
2. On the iPhone: Widget-Zugang › the paste button.
3. Back on the Mac: `pbcopy </dev/null`.

## Acceptance criteria

- **WA-1** Given `invoicing-ios://widget-access` or the quick action, then the app shows Widget-Zugang as a sheet over the current page: `access.title`, `access.body`, the row `access.token` with `access.stored` or `access.missing`, a system `PasteButton`, and `access.done`. A cold launch from the quick action shows the sheet over the first page.
- **WA-2** Given the clipboard holds one non-empty line (trimmed; empty lines dropped), when the Main Operator taps the paste button, then the app writes `api-token` (update, else add), empties `UIPasteboard.general`, calls `WidgetCenter.shared.reloadAllTimelines()`, and shows `access.saved` with the row `access.stored`. iOS shows no paste prompt (`PasteButton`). Given the Keychain write fails, then `access.failed` shows and the clipboard keeps the value, so a second try needs no new copy.
- **WA-3** Given two lines or more, or nothing, then nothing is written, the clipboard stays, and `access.invalid` shows.
- **WA-4** *(Removed 2026-12-21)* The launch-time deletion of the service-token Keychain items (`cf-access-client-id`, `cf-access-client-secret`) of builds before 2026-12-14 is gone: every build since ran it. The device holds one item, `api-token`; the widget endpoint stands on its rate limit and a 512-bit bearer token alone.
- **WA-5** Given the item is stored, when the iPhone is locked after its first unlock, then the extension's Keychain read still works (`AfterFirstUnlockThisDeviceOnly`); it is not in a backup and not in iCloud Keychain.
- **WA-6** Given a Release build, then neither the app nor the extension logs or shows a value, and no value is compiled in (`bin/release-gate`).

## Kit tests

`WidgetAccess.parse` (one line, whitespace and empty lines, two lines, three lines, empty: WA-2, WA-3) and the Keychain query dictionaries (service, account, access group, accessibility).
