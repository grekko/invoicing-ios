# Glossary

Terms of the Invoicing iOS app. Terms of the Invoicing app itself (Invoice/Rechnung, Draft/Entwurf, Issued/Offen, Paid/Bezahlt, Overdue/Überfällig, Stundung, Reminder digest, …) are defined in its `GLOSSARY.md` (`~/scm/grekko.invoicing`) and mean the same here. Native strings are German like the Invoicing app's UI; definitions English.

**Rechnungen-App**:
The Main Operator's iPhone app for the Invoicing app: the whole web UI through Hotwire Native, plus the native additions in `docs/spec/README.md`. Used by the Main Operator alone, installed through TestFlight.
_Avoid_: iOS client, wrapper

**Anmeldung**:
The Rechnungen-App's one-time two-step login: the Cloudflare Access login in a web view, then a native sheet asking for the Invoicing app's Basic Auth user and password. Afterwards the app holds only the cookies (`CF_Authorization`, `invoicing_auth`), never the password.
_Avoid_: Login (alone), Sign-in

**Rechnungs-Widget**:
The Rechnungen-App's widget: open, overdue and paid-this-year figures from Invoicing's `/api/v1/widget`, on the Home Screen (small, medium) and the Lock Screen. Not the Scriptable widget, which reads the same endpoint.
Code: `RechnungsWidget/`, `WidgetAPI` and `WidgetSummary` in `InvoicingKit`
_Avoid_: Scriptable widget, Dashboard

**Widget-Zugang**:
The native screen that puts the Rechnungs-Widget's bearer token from the clipboard into the shared Keychain, showing only whether it is stored.
_Avoid_: settings, token screen

**App-Mitteilung**:
A notification Invoicing sends to the Rechnungen-App from the NAS, next to the mail it mirrors: an overdue invoice (a tap opens it) or the daily reminder digest (a tap opens the Dashboard).
_Avoid_: Push (alone), reminder mail

**Geräte-Token**:
The APNs device token the Rechnungen-App registers on Invoicing (`POST /native/devices`), which only Invoicing reads to send App-Mitteilungen.
_Avoid_: push token

**Tab bar**:
The Rechnungen-App's native bottom bar with one tab per entry of the Tab list (today Dashboard, Kunden, Rechnungen, Einstellungen). Each tab has its own stack of pages; a link to a tab's root page switches to that tab, every other link is pushed in the tab it was tapped in (`docs/spec/native-tabs.md`).
_Avoid_: Tab-Leiste, menu, navigation (the web navigation is Invoicing's `nav.app-nav`, hidden in the app)

**Tab list**:
The ordered tabs (title, path, SF Symbol) of the Tab bar. Invoicing's hidden `nav.app-nav` sends it through the `tabs` bridge component; the app stores the last valid one and builds the Tab bar from it at the next launch, from a built-in list of today's four until one is stored (ADR 0003).
Code: `TabList`, `TabStore` in `InvoicingKit`; `TabsComponent` in `App/`
_Avoid_: menu, nav items
