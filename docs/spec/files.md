# Journey: Open an invoice PDF or mite export

Persona: the Main Operator. Screens: an invoice (`/invoices/:id`: "PDF öffnen", "Zeiterfassung"), a draft's edit page ("PDF-Vorschau", "Zeiterfassung-Vorschau"), the send form (`/invoices/:id/email/new`: the attachment links), then a native preview.

Invoicing serves both files inline (`InvoicesController#pdf`, `#mite_export`, `disposition: "inline"`), behind Invoicing's Rails login like every page (Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20), with links `target="_blank"`.

## Acceptance criteria

- **DF-1** Given a link to `/invoices/:id/pdf` or `/invoices/:id/mite_export` (with or without `target="_blank"`), when tapped, then the app downloads it with the web view's cookies and shows it in a native preview (`QLPreviewController`) over the page, titled with the file name from `Content-Disposition` (e.g. `RE-202612-02.pdf`), with the share button (Mail, Files, AirDrop, Print). Closing it returns to the same page.
- **DF-2** Given the download answers with a redirect (Invoicing's "Kein PDF hinterlegt." or "Keine mite-Zeiteinträge hinterlegt."), then the app shows the page it redirects to, with its flash, not a preview.
- **DF-3** Given the download fails (offline, 5xx, a 401 or an unexpected login redirect), then a native alert shows `file.failed` and the page stays.
- **DF-4** Given a preview was shown, then its file is gone from the app's caches folder once the preview closes.

## Kit tests

`LinkPolicy` puts both paths, with and without a query, in `.file`; the file name from `Content-Disposition` (quoted, `filename*=UTF-8''`, missing: falls back to the last path component plus `.pdf`); the answer classification of DF-2 and DF-3.
