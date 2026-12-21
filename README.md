# Invoicing iOS: the Rechnungen-App

[![CI](https://github.com/grekko/invoicing-ios/actions/workflows/ci.yml/badge.svg)](https://github.com/grekko/invoicing-ios/actions/workflows/ci.yml)

The Main Operator's iPhone and iPad companion app for the self-hosted Invoicing web app (`invoicing.grekko.de`): the full web UI rendered through Hotwire Native, plus native additions — a dynamic native tab bar, Quick Look PDF previews with share sheet, APNs push notifications (`App-Mitteilungen`), a Home/Lock Screen WidgetKit extension (`Rechnungs-Widget`), and a clipboard-to-Keychain token screen (`Widget-Zugang`). Built for single-operator TestFlight distribution rather than general-purpose hosting.

Stage: TestFlight (Implementation approved 2026-12-14; Specification approved 2026-12-13)

## Requirements

- macOS with Xcode 26+ (iOS 26 SDK, Swift 6.2)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) — `Invoicing.xcodeproj` is generated from `project.yml` and git-ignored
- [gitleaks](https://github.com/gitleaks/gitleaks) (`brew install gitleaks`) for the pre-commit secret check (`git config core.hooksPath bin/git-hooks`)

## Development and Testing

- **Pure Swift logic (`InvoicingKit`):**
  ```sh
  cd Packages/InvoicingKit && swift test
  ```
- **Generate the Xcode project:**
  ```sh
  xcodegen generate
  ```
- **Local stub server (Debug simulator testing without a backend):**
  ```sh
  bin/stub-server
  ```
  See [docs/simulator-checks.md](docs/simulator-checks.md) for pointing Debug simulator builds at the stub and driving flows.
- **Full local verification (tests, Debug + unsigned Release builds, and Release gate):**
  ```sh
  bin/check
  ```

## Repository Layout

- `Packages/InvoicingKit/` — Swift package holding all non-UIKit/WebKit/WidgetKit logic and unit tests
- `App/` — Hotwire Native iOS/iPadOS shell, native tab bar, file preview, push registration, `Widget-Zugang`, and `#if DEBUG`-only hooks in `App/Debug/`
- `RechnungsWidget/` — WidgetKit extension (small/medium Home Screen and Lock Screen rectangular widgets)
- `Shared/` — code shared between the app and widget targets (`SharedKeychain`, `NoRedirects`)
- `bin/` — local check, stub server, release gate, TestFlight, and git-hook helpers
- `docs/` — [specification](docs/spec/README.md), [architecture decisions](docs/adr/README.md), [simulator checks](docs/simulator-checks.md), and Apple records

## Documentation and Policies

- Domain terms: [GLOSSARY.md](GLOSSARY.md)
- Architecture decisions: [docs/adr/README.md](docs/adr/README.md)
- Specification: [docs/spec/README.md](docs/spec/README.md)
- Agent and repository ground rules: [AGENTS.md](AGENTS.md)
- Security policy: [SECURITY.md](SECURITY.md)
- License: [MIT](LICENSE)
