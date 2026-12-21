# Security Policy

## Scope

`invoicing-ios` is a single-operator iOS/iPadOS companion app (distributed via TestFlight) for a private self-hosted invoicing web application. There is no public hosted service, no public user accounts, and no bug bounty program.

- **In scope:** vulnerabilities in the Swift source code, Xcode project configuration, widget extension, or helper scripts in this repository (for example: credential handling, Keychain configuration, URL/redirect validation, or accidental secret exposure).
- **Out of scope:** probing, scanning, or testing against any live personal infrastructure, Cloudflare Access endpoints, or external services.

## Reporting a Vulnerability

Please do **not** open a public GitHub issue for security reports.

Use **GitHub Private Vulnerability Reporting** on this repository (`Security` › `Advisories` › `Report a vulnerability`) so the report stays confidential until resolved. Include enough detail to reproduce or understand the issue; a response will follow on a best-effort basis.
