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

The Home balances and the Transactions and Transfer tabs are still sample placeholders.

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
| `Packages/Core` | Money, typed errors, Keychain wrapper, logger |
| `Packages/DesignSystem` | Tokens and components |
| `Packages/MonetaNetworking` | API client, retry, token store actor. No dependencies |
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

## Known limitations

- Tested on iOS 27 simulators only. The deployment target is iOS 26, which has not been run, and nothing has been run on a real device.
- VoiceOver has not been run. The accessibility review was done on the code.
- The Keychain survives deleting the app, so a reinstall restores the old session and the app lock setting.
- The app lock protects the screen, not the stored data. The passcode fallback screen has not been exercised.
- Logging out while the server is unreachable removes the session from the device only.
- There is no real server. A release build points at a placeholder HTTPS address and still carries the local-network exception used in development.
- Landscape is enabled but only the lock screen has been checked in it.
- System prompts, keyboards and alerts keep the device language when the in-app language is changed.
- No CI yet.
