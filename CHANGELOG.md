# Changelog

## 1.0.0 (not released)

Nothing is published: there is no TestFlight or App Store build, because the project has no paid Apple
Developer membership. See [docs/release.md](docs/release.md). The version below is what the code reports.

### Features
- Sign in against a mock bank, silent token refresh, Keychain storage, app lock with Face ID or passcode.
- Accounts with a total in EUR (fixed demo rates).
- Transactions: cached, paged, searchable and filterable, with a UIKit list for large histories.
- Transfers between currencies with a server-side price, Face ID bound to the amount and recipient, and safe
  handling of a lost connection (idempotency key, lookup before retry).
- English and Arabic (right to left), light and dark.

### Quality
- 556 package tests, 37 app unit test cases (25 test functions), UI tests for the full journey in English and Arabic, and 28 component
  snapshots. 101 tests in the mock API.
- Fastlane lanes (`test`, `ui`, `packages`, `documentation`, `build`). GitHub Actions workflows for the app (this
  repository) and for the mock API (its own repository), both written and neither run on GitHub yet.
- `MonetaNetworking` has a DocC catalog and a runnable example.
- App icon, launch color, privacy manifest, version bound to one build setting.

### Known gaps
See "Known limitations" in the README. The main ones: nothing run on a real device, VoiceOver not run, CI never
run, no TestFlight.
