# Journey: Anmeldung and browsing the web UI

Persona: the Main Operator, on their iPhone with iOS 26 or later. Screens: the live pages of invoicing.grekko.de (Dashboard `/`, Kunden `/customers`, Rechnungen `/invoices`, an invoice `/invoices/:id`, its forms, Einstellungen `/settings`) and Invoicing's own sign-in page `/session/new` ("Anmelden").

## Behaviour

The app opens on the Dashboard in a Hotwire Native web view (hotwire-native-ios, pinned exactly; 1.3.1 at the time of writing). Pages and `/native/*` are behind Invoicing's Rails 8 login alone (Invoicing ADR-023: `SessionsController`, `resource :session`): pages redirect (302) to `/session/new`, `/native/*` answer 401 without a session, and only `/session/new` (throttled) and `/up` are public. The sign-in page runs in one plain web view on `WKWebsiteDataStore.default()` that replaces the whole tab bar (`native-tabs.md` NT-15): the app takes any visit or page load that lands on `/session/new` (and Abmelden's 303 to it) as the sign-in, and a fresh tab bar opens with the Dashboard once the web view is on another Invoicing page. The form's fields are `email_address` and `password`. Invoicing answers with the permanent signed cookie `session_id` (httponly, `SameSite=Lax`), which WebKit keeps in the default data store. The app never sees or stores the password; iOS may offer to save it in Passwords. Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20, and its handling from the app on 2026-12-21.

Every page and form works as in Safari. The web nav is the native tab bar (`native-tabs.md`); the native bar shows the page's `<title>`. A link pushes a new screen with a back button in the tab it was tapped in; a form that redirects to the page it was on replaces it.

## States

- First launch: the sign-in page (`/session/new`), then the Dashboard.
- Signed in: the tab bar, the Dashboard with its title in the native bar.
- Session cookie gone, expired or ended by Abmelden (Einstellungen): a request is a 302 to `/session/new`, and the one sign-in page shows over every tab.
- Wrong password: the sign-in page shows its own error; nothing native.
- Offline or server down: the connection error screen with `error.retry`.

## Acceptance criteria

- **AB-1** Given a fresh install against `invoicing.grekko.de`, when the Main Operator opens the app, then the sign-in page ("Anmelden", `/session/new`) shows directly inside the app, not in Safari.
- **AB-2** Given the sign-in page (`/session/new`, title "Anmelden"), when they sign in, then a fresh tab bar opens with the Dashboard and the `session_id` cookie is in `WKWebsiteDataStore.default()`. The app stores nothing of the login: no Keychain item of its own, no defaults key, no native sheet, no `URLCredential`. The sign-in page is no signed-in page: no preload of the other tabs, no notification permission (AB-9) while it shows.
- **AB-3** Given a wrong password, then Invoicing redirects back to `/session/new` with its flash "E-Mail-Adresse oder Passwort stimmt nicht."; the page stays and the app adds nothing.
- **AB-4** Given the Main Operator signed in, when they quit and reopen the app, then the Dashboard shows with no login.
- **AB-5** Given a signed-out request in any tab (302 to `/session/new`), or Abmelden's 303 to it, then the one sign-in page replaces the whole tab bar (`native-tabs.md` NT-15). The path rule `/session/new` with `replace_root` stays as the fallback for the Navigator. A 401 on a page load is a connection error with `error.retry`: Invoicing no longer sends Basic challenges.
- **AB-6** Given a page, when they tap a link to another Invoicing page, then it opens as a new screen with a back button and the new page's title; a form that redirects (Entwurf gespeichert, Rechnung ausstellen, Stundung) shows the target page with its flash, and a spinner shows while the submit runs.
- **AB-7** Given a link to another host (mite, a customer's site), when tapped, then it opens in a Safari sheet inside the app (`SFSafariViewController`); `mailto:` and `tel:` open their system app.
- **AB-8** Given a page, when they pull down, then it reloads.
- **AB-9** Given the first signed-in page after the Anmeldung, then the app asks for notification permission once (alert, sound, badge off), after a keyboard that is closing (the Sign in's) has closed, so its bar can't stay over the tab bar; on Allow it registers for remote notifications and posts `POST /native/devices {apns_token, environment}` (JSON, lowercase hex) with the data store's cookies, and again on every later launch. A first page that fails is not a signed-in page. The app also reads the permission at launch and whenever it becomes active (iOS does that when the question closes); when it is allowed and no Geräte-Token has arrived in this launch, it registers for remote notifications there, so an Allow tapped after the app ended with the question open and was reopened registers with no page loading after it. Launch and activation never ask and never post: a token that arrives before a signed-in page waits for that page. Only a signed-in page asks. (Only with App-Mitteilungen, `README.md` open question 1.)
- **AB-10** Given no network, when the app opens, then the connection error screen shows `error.offline.title`, `error.offline.body` and `error.retry`, which reloads.
- **AB-11** Given a native request whose answer is a redirect, HTML, a 401 or 403, or comes from another host, then the Kit classifies it as "needs login", never success, and the app retries after the next signed-in page load (`rails-companion-ios/reference/native-api.md`, "In the app process").
- **AB-12** Given any page, then its user agent starts with `Rechnungen-App; app-version: <CFBundleShortVersionString>;` (then `native-tabs/1;`, `native-tabs.md` NT-8).
- **AB-13** Given a Debug build with `baseURL` set in defaults (`xcrun simctl spawn <udid> defaults write de.grekko.invoicing-ios baseURL http://127.0.0.1:<port>`), then the app uses that server; a Release build has no such code and always uses `https://invoicing.grekko.de`.

## Kit tests

`Anmeldung.isSignInPage` (AB-2, AB-5, NT-15), `LinkPolicy` (app page, file, external: AB-1, AB-7, `files.md`), `NativeAPI` answer classification (AB-11), the user agent prefix (AB-12), the device registration body and what each permission status asks for, with asking allowed (a signed-in page) and not (launch, activation) (AB-9).
