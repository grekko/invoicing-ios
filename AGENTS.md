# AGENTS.md

This repo builds the iPhone and iPad App Invoicing iOS (display name "Rechnungen"): the Invoicing app's Companion App for the Main Operator, bundle `de.grekko.invoicing-ios`, team `G42DG8HWAK`. It wraps the Invoicing web app (`~/scm/grekko.invoicing`, Project "Invoicing").

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight. Audit, Design System, Journeys and Mockups are skipped because it shows the existing web UI. The current Stage is the `Stage:` line in `README.md`. Each Stage ends when the user approves its output; update the `Stage:` line in the same commit as the approval. Built from blueprint `rails-companion-ios`.

- The server side (Turbo on its pages, `/native/*` endpoints, the widget endpoint, path configuration, sending pushes) belongs to the Project "Invoicing"; never edit `~/scm/grekko.invoicing` from here. Hand each change over as a Handoff to "Invoicing"; the contract: the "Contract with Invoicing" section of `docs/spec/README.md`.

Shared blueprint rules (Simulators, helpers, Markdown size, Debug-only code): `docs/blueprint-rules.md`. Add App-specific rules as their own lines here.

@docs/blueprint-rules.md

## Layout

`docs/spec/` (Specification; push payloads in `docs/spec/payloads/`), `docs/adr/`, `docs/simulator-checks.md`, `docs/briefs/` (Handoff Briefs to Invoicing), `docs/apple-records.md` (App Store Connect and developer-portal records), `bin/` (helpers), `Packages/InvoicingKit`, `App/`, `RechnungsWidget/` (the widget extension), `Shared/` (code in the app and the extension), `project.yml`.

- `Invoicing.xcodeproj` is git-ignored and generated from `project.yml`. `bin/git-hooks/` regenerates it after every merge, commit and checkout (setup: the header of `bin/git-hooks/xcodegen`). Without the hooks, run `xcodegen generate` yourself.

## Where code goes

- Logic without UIKit, WebKit, WidgetKit or ActivityKit goes in `Packages/InvoicingKit`, test-first: `cd Packages/InvoicingKit && swift test --disable-sandbox --scratch-path ../../build/kit` (`--disable-sandbox`: SwiftPM's manifest sandbox can't start inside a sandboxed Session, which macOS refuses to nest; `bin/check` passes the same to `xcodebuild` as `'OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox'` and `-IDEPackageSupportDisableManifestSandbox=YES`).
- `App/` is glue only. Debug-only hooks live in `App/Debug/` (files named `Debug*.swift`, excluded from Release) behind `#if DEBUG`; `App/ReleaseHooks.swift` holds their empty Release counterparts.
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.
- Release builds always use `https://invoicing.grekko.de`; Debug builds take `xcrun simctl spawn <udid> defaults write de.grekko.invoicing-ios baseURL http://localhost:<port>` (never a launch argument).

## Simulators

- Run, stub and drive the App: `docs/simulator-checks.md`. Read the App's output with `xcrun simctl spawn <udid> log show`; `simctl launch --console` panicked this Mac's kernel, so it is never used.

## TestFlight

`bin/deploy` (the Blueprint's, through the shim; what this Project's `cc deploy --project` runs, on its own while Auto Deploy is on for the Project; with it off, by hand only, the Orchestrator running it after each merge) uploads a build when app code changed, sets What to Test from the commit subjects since the previous build, and waits until it is in the internal group: write each commit subject that changes app code as a plain sentence a tester understands. By hand: `bin/testflight` from a clean checkout; it runs `bin/release-gate` on the archive and stops before the upload if a check fails. After a manual `bin/testflight` upload only (`bin/deploy` already set What to Test and waited; running `--notes` after it overwrites its notes), write the build's notes to a file (a bullet list, one line per user-visible change since the previous build, in plain words) and run `bin/testflight-wait --build <number> --notes <file>` in the background; omit `--attach` for this TestFlight-only app.

## Ground rules

Coding agents write all code here. The glossary and the ADRs are how a human steers.

### Domain language: `GLOSSARY.md`

- Read it before naming anything. Terms of the Invoicing app itself mean what its own `GLOSSARY.md` says.
- Add a new term in the same change that introduces the concept. Keep the glossary to definitions only.

### Language

- Native strings are in German, like the Invoicing app's UI, in a String Catalog. Repo docs are English.

### Colour

- The Main Operator has a red/green colour deficiency. In any native UI, show gain/loss and good/bad as cyan/orange (or blue/yellow), never green/red, with a sign, word or icon as the second signal, on a high-contrast background.

### Decisions: `docs/adr/`

- Read the ADRs that touch the area you are changing.
- Write a new ADR when a decision is hard to reverse, surprising without context, and the result of a real trade-off. Name it `NNNN-slug.md`, one past the highest number.
- Changing what an ADR decides, or what a glossary term means, needs the user's approval.

### Secrets

This repository is public. Never commit secrets, signing assets (`.p8`, `.p12`, `.cer`, `.pem`, `.key`, `.mobileprovision`, `.keychain-db`, `.env*`), private LAN/Tailscale IPs, other apps' key IDs, or real customer/invoice data — including in `docs/`, ADRs, fixtures, logs, or screenshots.

- **Where secrets live instead:** App Store Connect API key (`AuthKey_<ASC_KEY_ID>.p8`), config (`ASC_*`), and signing keychain live under `~/.appstoreconnect/` or env vars; provisioning profiles in `~/Library/MobileDevice/Provisioning Profiles/`; the Rechnungs-Widget bearer token in the Mac Keychain and the device's shared Keychain group; the APNs `.p8` key on the server side, never here.
- **Pre-commit guard:** `bin/git-hooks/pre-commit` runs `gitleaks` on staged diffs (`brew install gitleaks`; setup: `git config core.hooksPath bin/git-hooks`). Never pass `--no-verify` to silence a real finding.
- **If a secret slips in:** Stop immediately. Remove unpushed local commits before pushing; if pushed, treat it as compromised, notify the Main Operator to **rotate/revoke first**, then scrub history (`git filter-repo` + force-push + GitHub cache purge). Never rely on a revert commit alone.

### Git

- Run `bin/check` (tests, Debug and Release builds, no Debug code in Release) before handing back; it must pass. It can run past the Bash tool's 600 s limit: run it with `run_in_background`.
- Branch, push, pull request and merge: as the Command Center Injection says for this Project's Autonomy.
