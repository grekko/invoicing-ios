# Journey: Open an invoice PDF or mite export

Persona: the Main Operator. Screens: an invoice (`/invoices/:id`: "PDF öffnen", "Zeiterfassung"), a draft's edit page ("PDF-Vorschau", "Zeiterfassung-Vorschau"), the send form (`/invoices/:id/email/new`: the attachment links), then a native preview.

Invoicing serves both files inline (`InvoicesController#pdf`, `#mite_export`, `disposition: "inline"`), behind Invoicing's Rails login like every page (Cloudflare Access was removed from `invoicing.grekko.de` on 2026-12-20), with links `target="_blank"`.

## Acceptance criteria

- **DF-1** Given a link to `/invoices/:id/pdf` or `/invoices/:id/mite_export` (with or without `target="_blank"`), when tapped, then the app downloads it with the web view's cookies and shows it in a native preview (`QLPreviewController`) over the page, titled with the file name from `Content-Disposition` (e.g. `RE-202612-02.pdf`), with the share button (Mail, Files, AirDrop, Print). Closing it returns to the same page.
- **DF-2** Given the download answers with a redirect to another page of Invoicing (its "Kein PDF hinterlegt." or "Keine mite-Zeiteinträge hinterlegt."), then the app shows that page, with its flash, not a preview. A redirect to the sign-in page (`/session/new`) is not this case (DF-3).
- **DF-3** Given the download gets a login answer (a redirect to `/session/new`, which an expired session produces, or to another site; a 200 with HTML; a 401 or 403), then the app reloads the page it is on as a cold boot. With an expired session the reload meets Invoicing's sign-in page (which then remembers that page, not the file); after the login the next tap opens the file. With a live session (a 401, say) the reload shows no sign-in page, and the next tap shows the alert below. Given a second login answer for the same file with no login in between, or a failure (offline, or any other status, such as a 404 or a 500, HTML error pages included), then a native alert shows `file.failed` and the page stays.
- **DF-4** Given a preview was shown, then its file (in the app's temporary folder, `tmp/FilePreview`) is gone once the preview closes, once an App-Mitteilung closes it, and at the next launch after a force-quit.

## Kit tests

`LinkPolicy` puts both paths, with and without a query, in `.file`; the file name from `Content-Disposition` (quoted, `filename*=UTF-8''`, missing: falls back to the last path component, plus the extension of the answer's MIME type when it has none); the answer classification of DF-2 and DF-3 (a 200 PDF; a redirect to an invoice page is a page; a redirect to `/session/new`, relative or absolute, or to another site, a 200 HTML, 401, 403 are login answers; 500 fails); `PreviewFileStore` (stage into a fresh subfolder, a failed stage leaves nothing behind, remove one file's folder only under its root, wipe the root).
