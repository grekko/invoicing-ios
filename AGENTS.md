# AGENTS.md

This repo builds the iPhone and iPad App Invoicing iOS (display name "Rechnungen"): the Invoicing app's Companion App for the Main Operator, bundle `de.grekko.invoicing-ios`, team `G42DG8HWAK`. It wraps the Invoicing web app (`~/scm/grekko.invoicing`, Project "Invoicing").

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight. Audit, Design System, Journeys and Mockups are skipped because it shows the existing web UI. The current Stage is the `Stage:` line in `README.md`. Each Stage ends when the user approves its output; update the `Stage:` line in the same commit as the approval. Built from blueprint `rails-companion-ios`.

- The server side (Turbo on its pages, `/native/*` endpoints, the widget endpoint, path configuration, sending pushes) belongs to the Project "Invoicing"; never edit `~/scm/grekko.invoicing` from here. Hand each change over as a Handoff to "Invoicing"; the contract: the "Contract with Invoicing" section of `docs/spec/README.md`.

## Layout

`docs/spec/` (Specification; push payloads in `docs/spec/payloads/`), `docs/adr/`, `docs/simulator-checks.md`, `docs/briefs/` (Handoff Briefs to Invoicing), `docs/apple-records.md` (App Store Connect and developer-portal records), `bin/` (helpers), `Packages/InvoicingKit`, `App/`, `RechnungsWidget/` (the widget extension), `Shared/` (code in the app and the extension), `project.yml`.

- A Markdown file over about 50 KB comes back cut short from a plain Read: split it at its headings into parts that lie flat beside it, the core listing its parts at the end (a spec: the file table in `docs/spec/README.md`). `bin/md-size` refuses one on every commit; a finished file that is only grepped can be exempted in `bin/md-size-exempt.txt`.
- `Invoicing.xcodeproj` is git-ignored and generated from `project.yml`. `bin/git-hooks/` regenerates it after every merge, commit and checkout (setup: the header of `bin/git-hooks/xcodegen`). Without the hooks, run `xcodegen generate` yourself.

## Where code goes

- Logic without UIKit, WebKit, WidgetKit or ActivityKit goes in `Packages/InvoicingKit`, test-first: `cd Packages/InvoicingKit && swift test --disable-sandbox --scratch-path ../../build/kit` (`--disable-sandbox`: SwiftPM's manifest sandbox can't start inside a sandboxed Session, which macOS refuses to nest; `bin/check` passes the same to `xcodebuild` as `'OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox'` and `-IDEPackageSupportDisableManifestSandbox=YES`).
- `App/` is glue only. Debug-only hooks live in `App/Debug/` (files named `Debug*.swift`, excluded from Release) behind `#if DEBUG`; `App/ReleaseHooks.swift` holds their empty Release counterparts. A new Debug-only hook needs a line in `bin/release-gate-list.txt` in the same commit.
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.
- Release builds always use `https://invoicing.grekko.de`; Debug builds take `xcrun simctl spawn <udid> defaults write de.grekko.invoicing-ios baseURL http://localhost:<port>` (never a launch argument).

## Simulators

- Create, boot and shut down simulators only with `bin/simulator` (skill `ios-app-pipeline`, `reference/devices.md`): `create "<device>"`, `boot <udid>` (returns once booted; at the Mac-wide cap it waits itself for a slot, up to 540 s, naming the holders; exit 75 after that: run it again, never write your own retry loop, and on a second exit 75 in a row follow its message (Needs you entry; a holder goes only through the Command Center's `bin/cc simulator shutdown` after the Main Operator's Go with); run it with a Bash timeout of 600000 ms or in the background: the wait plus the boot can pass 10 minutes, and a killed call leaves the simulator booting, so run `boot` again), `down` before the Command Center's `bin/cc done`. Drive them through `bin/mcp.py` (tap by name with its `tap`, and name elements, never positions, in check docs), with a Bash timeout of 600000 ms and no `timeout` wrapper: it caps every answer and the whole run (540 s; split long tool lists across calls), waits for an `agent install` an earlier call left running, checks the agent's port before every call and stops on a shared one; when it stops, follow its message.
- Run, stub and drive the App: `docs/simulator-checks.md`. Read the App's output with `xcrun simctl spawn <udid> log show`; `simctl launch --console` panicked this Mac's kernel, so it is never used.

## TestFlight

`bin/deploy` (the Project's deploy command) uploads a build when app code changed and waits until it is in the internal group. By hand: `bin/testflight` from a clean checkout; it runs `bin/release-gate` on the archive and stops before the upload if a check fails. After an upload, write the build's notes to a file (a bullet list, one line per user-visible change since the previous build, in plain words) and run `bin/testflight-wait --build <number> --notes <file>` in the background; omit `--attach` for this TestFlight-only app.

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
