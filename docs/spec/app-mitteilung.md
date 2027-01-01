# Journey: Open an App-Mitteilung

Persona: the Main Operator. Screens: the iOS Lock Screen and Notification Centre, then the page the App-Mitteilung names: an invoice (`/invoices/:id`) or the Dashboard (`/`).

Sent from the NAS by Invoicing. Since 2027-01-01 the only App-Mitteilung is the reminder digest, with no mail next to it (contract item 5 in `README.md`).

## Payloads (examples; the text is Invoicing's)

Overdue invoice: an example of a push that opens an invoice (AM-1), `payloads/overdue.apns`. Invoicing doesn't send it today; `OverdueInvoiceMailer` sends nothing.

```json
{
  "aps": {
    "alert": { "title": "Rechnung überfällig", "body": "RE-202611-03 · Acme GmbH · 1.100,00 €, fällig seit 04.12.2026" },
    "sound": "default",
    "thread-id": "invoicing",
    "interruption-level": "active"
  },
  "path": "/invoices/45"
}
```

Reminder digest, from `ReminderSweepJob` (checks daily at 08:00; Invoicing's ADR-018 says when it sends), no mail next to it: `payloads/digest.apns`.

```json
{
  "aps": {
    "alert": { "title": "Rechnungs-Erinnerungen", "body": "2 überfällig · 1 nicht versendet · 1 alter Entwurf\nMonatsanfang: November abrechnen" },
    "sound": "default",
    "thread-id": "invoicing",
    "interruption-level": "active"
  },
  "path": "/"
}
```

## Acceptance criteria

- **AM-1** Given an App-Mitteilung with `path`, when the Main Operator taps it (app closed, in the background or open), then the app shows that page (base URL + `path`) in the tab its path belongs to (`native-tabs.md` NT-6): a page under `/invoices` is pushed over the Rechnungen tab's stack with a back button, a tab's root path (the digest's `/`) shows that tab at its root.
- **AM-2** Given a `path` that is not relative (doesn't start with one `/`, starts with `//`, has a scheme, a host, a backslash or whitespace), or none, then the app shows the Dashboard. A push never loads another site.
- **AM-3** Given the app was not running, when an App-Mitteilung is tapped, then the app launches and opens its target once the first signed-in page has loaded, also after an Anmeldung; a second one tapped before that wins over the first.
- **AM-4** Given the app is open, when an App-Mitteilung arrives, then it shows as a banner with sound.
- **AM-5** Given a body with two lines (the digest's month-start line), then the expanded notification shows both.

## Kit tests

`PushTarget` from `userInfo` (every case of AM-1 and AM-2, from `payloads/*.apns`), the held target of AM-3 (the newest wins, opens once, waits for a signed-in page and while the sign-in page is up).
