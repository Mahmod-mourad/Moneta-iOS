# Moneta

A native iOS personal-finance app in the style of a European digital bank, built with Swift and SwiftUI.

**Status: work in progress.** This is a portfolio project. All data is mock data. There are no real bank connections or payments.

## What works today

- Sign in against a local mock bank API, restore the session at launch, log out.
- Access tokens (2 minutes) renew silently. Many requests that fail at once share one refresh, proven by a test with 10 parallel requests and exactly one refresh call.
- Tokens are stored only in the Keychain. The request log carries no token, body or query value.
- Offline, timeout, server error and an ended session each have their own message and a way forward.
- App lock with Face ID, Touch ID or passcode after 30 seconds in the background, and a cover over the app switcher.
- English and Arabic (right to left), switchable inside the app.
- Home: accounts with their balances and a total in EUR, converted with fixed demo rates.
- Transactions: grouped by day, paged by cursor, cached with SwiftData, with search, filters, sorting and details.
- Saved accounts and transactions show first and are refreshed in the background. They are removed when you log out. After an expired session they stay on the device until the next sign-in.
- The long list is a UIKit `UICollectionView` inside SwiftUI. An IBAN checksum validator is written in Objective-C (not used on a screen yet).

- Transfers: send money to an IBAN from any account, in any of the five currencies. The server prices it first (rate, fee, what leaves your account) and the review screen shows that price.
- A transfer needs Face ID or the passcode for exactly the amount and recipient on the review screen. Without a passcode on the phone, transfers are refused. Editing a field while the prompt is open cancels the confirmation.
- If the connection drops while sending, the app does not guess. It asks the server whether the transfer exists, by its key, and only sends again, with the same key, if the server never saw it. A retry after a lost answer does not create a second transfer, because the mock server de-duplicates by key. Killing the app while the outcome is unknown loses the key (see Known limitations). The state machine has a test for every state variant and event (180 pairs) against a hand-written table of 27 legal moves.
- Declined, refused, price changed, still processing and "we do not know yet" each have their own screen.

| Home | Transactions | Details |
|---|---|---|
| ![Home](docs/screenshots/03-home-en-light.png) | ![Transactions](docs/screenshots/03-transactions-en-light.png) | ![Details](docs/screenshots/03-transaction-detail-en-light.png) |

| Filters | No match | Home (Arabic) |
|---|---|---|
| ![Filters](docs/screenshots/03-filter-sheet-en-light.png) | ![No match](docs/screenshots/03-filter-none-en-light.png) | ![Home in Arabic](docs/screenshots/03-home-ar.png) |

| Loading | Empty | First load failed |
|---|---|---|
| ![Loading](docs/screenshots/03-transactions-loading-en-light.png) | ![Empty](docs/screenshots/03-home-empty-en-light.png) | ![Error](docs/screenshots/03-home-error-en-light.png) |

| Offline, Transactions | Offline, Home | Server unreachable |
|---|---|---|
| ![Offline](docs/screenshots/03-transactions-offline-en-light.png) | ![Offline Home](docs/screenshots/03-home-offline-en-light.png) | ![Unreachable](docs/screenshots/03-transactions-unreachable-en-light.png) |

| Review | Processing | Completed |
|---|---|---|
| ![Review](docs/screenshots/04-review-en-light.png) | ![Pending](docs/screenshots/04-pending-en-light.png) | ![Completed](docs/screenshots/04-completed-en-light.png) |

| Price changed | Declined | Outcome unknown |
|---|---|---|
| ![Conflict](docs/screenshots/04-conflict-en-light.png) | ![Declined](docs/screenshots/04-declined-en-light.png) | ![Unknown](docs/screenshots/04-unknown-en-light.png) |

| Form | Sending | Review (Arabic) |
|---|---|---|
| ![Form](docs/screenshots/04-form-en-light.png) | ![Sending](docs/screenshots/04-sending-en-light.png) | ![Review in Arabic](docs/screenshots/04-review-ar.png) |

| Result (Arabic) | Processing (Arabic) | Price changed (Arabic) |
|---|---|---|
| ![Result in Arabic](docs/screenshots/04-result-ar.png) | ![Pending in Arabic](docs/screenshots/04-pending-ar.png) | ![Conflict in Arabic](docs/screenshots/04-conflict-ar.png) |

The screenshots come from the UI tests, which run against a built-in stand-in server, so rows like "Shop 1" are generated. The sample-state buttons at the bottom of Home are leftovers from module 1. The offline shots use a stand-in connectivity signal, so they show how the screens react to it, not the system network monitor itself.

### Scrolling 10,000 rows

iPhone 18 Pro simulator (iOS 27.2), Debug build, `ScrollPerformanceUITests`: 10,000 generated rows already loaded, four fast swipes, five iterations each. Not measured on a device. Frame hitches were not measured.

| Metric | UIKit list | SwiftUI `List` |
|---|---|---|
| Peak memory | 97 MB | 124 MB |
| CPU time | 3.52 s | 3.61 s |

Memory is the difference, about a fifth less. The CPU time gap is within run-to-run noise.

| Sign in | Home | Session ended |
|---|---|---|
| ![Wrong password](docs/screenshots/02-wrong-password.png) | ![Home](docs/screenshots/02-home.png) | ![Session ended](docs/screenshots/02-session-ended.png) |

| Refresh failed | App lock | Settings (Arabic) |
|---|---|---|
| ![Refresh failed](docs/screenshots/02-refresh-failed.png) | ![Locked](docs/screenshots/02-locked.png) | ![Settings in Arabic](docs/screenshots/02-settings-ar.png) |

| Signing in | Restoring a session | Sign-in (Arabic, dark) |
|---|---|---|
| ![Signing in](docs/screenshots/02-signing-in.png) | ![Checking the session](docs/screenshots/02-restoring.png) | ![Sign-in in Arabic, dark](docs/screenshots/02-signin-ar-dark.png) |

| Invalid email | Log out confirmation |
|---|---|
| ![Invalid email](docs/screenshots/02-invalid-email.png) | ![Log out confirmation](docs/screenshots/02-logout-confirmation.png) |

The failing states of the app lock and Log out are in `docs/screenshots/` too (`02-lock-*`, `02-locked-*`, `02-logout-failed.png`).

## Structure

| Package | What it holds |
|---|---|
| `Packages/Core` | Money, IBAN (with a small Objective-C target), typed errors, Keychain wrapper, logger |
| `Packages/DesignSystem` | Tokens and components |
| `Packages/MonetaNetworking` | API client, retry, token store actor. No dependencies |
| `Packages/NetworkingBridge` | Turns networking errors into app errors |
| `Packages/Features/Accounts` | Accounts and the total |
| `Packages/Features/Transactions` | Transaction list, search, filters, details |
| `Packages/Features/Transfers` | Transfer form, review, Face ID confirmation, sending, status |
| `Packages/Features/Auth` | Sign-in, session, app lock |
| `Packages/Features/Settings` | Language |

The app target only connects them.

## Run it

You need Xcode 27.2, XcodeGen and Node 26.

1. Start the mock API (the separate `Moneta-Mock-API` project): `npm start`. It listens on `http://127.0.0.1:3000`.
2. `xcodegen generate`, open `Moneta.xcodeproj`, run on an iOS 27 simulator.
3. Sign in with `demo@moneta.test` / `moneta-demo-pass` (mock account).

The UI tests use a stand-in server built into debug builds, so they do not need the mock API. Test commands are in [docs/TOOLCHAIN.md](docs/TOOLCHAIN.md).

## Key decisions

- [001 Feature-first modularization](docs/adr/001-feature-first-modularization.md)
- [002 Dependency injection by hand](docs/adr/002-dependency-injection.md)
- [003 In-app language switch](docs/adr/003-in-app-language-switch.md)
- [004 Networking in its own package](docs/adr/004-networking-as-its-own-package.md)
- [005 Token refresh with an actor](docs/adr/005-token-refresh-with-an-actor.md)
- [006 Keychain storage choices](docs/adr/006-keychain-storage-choices.md)
- [007 App lock lives in Auth](docs/adr/007-app-lock-lives-in-auth.md)
- [008 Money conversion and demo rates](docs/adr/008-money-conversion-and-demo-rates.md)
- [009 Cache-first transaction feed](docs/adr/009-cache-first-transaction-feed.md)
- [010 Search cancellation with tasks](docs/adr/010-search-cancellation-with-tasks.md)
- [011 UIKit transaction list](docs/adr/011-uikit-transaction-list.md)
- [012 Objective-C IBAN validator](docs/adr/012-objective-c-iban-validator.md)
- [013 Error mapping and session client](docs/adr/013-networking-bridge-and-session-client.md)
- [014 Transfer state machine](docs/adr/014-transfer-state-machine.md)
- [015 Idempotency key per confirmed quote](docs/adr/015-idempotency-and-quotes.md)
- [016 Unknown outcome](docs/adr/016-unknown-outcome.md)

## Known limitations

- Tested on iOS 27 simulators only. The deployment target is iOS 26, which has not been run, and nothing has been run on a real device.
- VoiceOver has not been run. The accessibility review was done on the code.
- The Keychain survives deleting the app, so a reinstall restores the old session and the app lock setting.
- The app lock protects the screen, not the stored data. The passcode fallback screen has not been exercised.
- Logging out while the server is unreachable removes the session from the device only.
- There is no real server. A release build points at a placeholder HTTPS address and still carries the local-network exception used in development.
- Landscape is enabled but only the lock screen has been checked in it.
- System prompts, keyboards and alerts keep the device language when the in-app language is changed.
- Search shows the newest matches only (up to 50 per account), and says so.
- A filter or a sort may first download the whole history.
- Exchange rates are fixed demo values.
- Offline banners and new error banners are not announced to VoiceOver.
- No CI yet.
- Transfers: Face ID is checked on the phone only. The mock server accepts any signed-in request, so the app is the only gate. A real bank would bind the confirmation to a key in the Secure Enclave and check it on the server. The link between what you confirm and what is sent is enforced by the app's types and tests, not by a cryptographic signature.
- Transfers: the idempotency key lives in memory. If the app is killed while the outcome is unknown, the key is lost, and sending again makes a new transfer. The saved key would need the Keychain.
- Transfers: the transfer routes exist only in the mock API. The mock keeps its data in memory, never prunes old transfers, and has no rate limit on transfers.
- Transfers: the limit (5,000 EUR equivalent), the fee (0.5%, minimum 1.00, only across currencies) and the rates are made up.
- Transfers: no device passcode set means no transfers. This is covered by a UI test with a stand-in, not by a unit test of the real device check.
- Transfers: VoiceOver now hears screen changes and notices (added after review), but it has not been run on a device. The IBAN field is not forced left to right in Arabic. Largest text size, dark mode and landscape were not checked on the transfer screens.
