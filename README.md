# Moneta

A demo iOS app in the style of a digital bank (mock data only), built with Swift 6 and SwiftUI: accounts, transactions, and money transfers with Face ID.

[![iOS CI](https://github.com/Mahmod-mourad/Moneta-iOS/actions/workflows/ios.yml/badge.svg)](https://github.com/Mahmod-mourad/Moneta-iOS/actions/workflows/ios.yml) On `main` it covers lint, size and architecture only, not the tests.

**Status:** a portfolio project. All data is mock data. There are no real bank connections or payments, and there is no installable release: v1.0.0 is a source release on GitHub (see [docs/release.md](docs/release.md)).

**Demo (36 seconds):** sign in, search transactions, send a transfer, see the new balance. It was recorded with v1.0.0, so it has none of the later features, from the English UI journey test running on the simulator, against the built-in stand-in bank. [MP4](docs/demo/moneta-demo.mp4)

![Moneta demo: sign in, search, transfer, new balance](docs/demo/moneta-demo.gif)

| Home | Review a transfer | Completed | Review (Arabic) |
|---|---|---|---|
| ![Home](docs/screenshots/03-home-en-light.png) | ![Review](docs/screenshots/04-review-en-light.png) | ![Completed](docs/screenshots/04-completed-en-light.png) | ![Review in Arabic](docs/screenshots/04-review-ar.png) |

More pictures, including most error and empty states: [docs/screenshots.md](docs/screenshots.md).

## What it shows

Each claim names where it is checked.

| Claim | Where it is checked |
|---|---|
| Many requests failing at once cause **one** token refresh | `TokenStoreConcurrencyTests`: 10 parallel requests, one refresh call. [ADR 005](docs/adr/005-token-refresh-with-an-actor.md) |
| A transfer cannot be sent without Face ID for exactly that amount and recipient | `ConfirmedTransfer` can only be built after the check, so the compiler stops it. Editing a field cancels the confirmation. [ADR 014](docs/adr/014-transfer-state-machine.md) |
| While the app stays open, a dropped connection does not create a second transfer | The app asks the server by idempotency key before it sends again. 180 state and event pairs tested against a hand-written table of 28 legal moves. Also checked with curl against the real mock, with a lost response. [ADR 015](docs/adr/015-idempotency-and-quotes.md), [ADR 016](docs/adr/016-unknown-outcome.md) |
| Saved data shows first, then refreshes, also at a start without a connection | SwiftData cache, removed at log out. The app opens with the saved profile and asks the server afterwards: `SavedStartTests`, `SavedProfileTests`. [ADR 009](docs/adr/009-cache-first-transaction-feed.md), [ADR 035](docs/adr/035-open-before-the-server-answers.md) |
| A 10,000-row list was measured, not assumed | UIKit list inside SwiftUI: 78 MB at peak against 85 MB for `List` (below, with an older run that differed more). [ADR 011](docs/adr/011-uikit-transaction-list.md) |
| English and Arabic (right to left), light and dark, largest text | 28 component snapshots (7 components, 4 variants each) and a full journey UI test in both languages. [ADR 017](docs/adr/017-component-snapshots-with-imagerenderer.md) |
| Money is never calculated as a `Double` | `Decimal` everywhere, with tests. Only the length of a chart bar is a `Double`. The IBAN checksum is written in Objective-C. [ADR 012](docs/adr/012-objective-c-iban-validator.md) |
| The on-device model never produces a number | It can only name categories, and `Decimal` code adds up the rows. If it names fewer or more categories than the question has everyday words, no figure is shown. It can still pick a wrong category, so the screen shows how the question was read. `ModelFallbackTests`, [ADR 020](docs/adr/020-model-never-computes-money.md) |
| An edit made offline is not lost and not applied twice | Edits are saved before they are sent and survive a killed app. An edit to a note, tag, category or budget has an id that the server remembers (the last 20), so a try after a lost answer does not undo a later change (`UnseenChangeTests`, for notes, tags and categories). Receipts have no such id: the last change that arrives wins. `MockAPISyncTests` runs the normal case against the real mock: the bank cannot save, the app is closed, the bank comes back, and version 1 arrives once. A flaky connection is in `SyncEngineTests`. [ADR 026](docs/adr/026-offline-edits-and-sync.md) |
| A note written on another device is not replaced before the person has seen it | Three-way merge with `If-Match`. If both changed the note, the person chooses, and is asked again if the other version changed meanwhile. `AnnotationEditTests`, `UnseenChangeTests` |
| A budget alert is given once, and only when every transaction was read | `CheckAlertsTests`: 20 checks at once give one alert, a relaunch gives none, a refund takes it back. `MockAPIBudgetTests` runs it against the real mock: a payment passes 80%, the notification comes, the app is closed, and opening the notification (its Open button) opens the budget. [ADR 027](docs/adr/027-budget-alerts-on-the-phone.md) |
| A report shows the bank's numbers, or none | `ReportBuilderTests` (refunds, currencies, empty months) and `ReportScopeTests` (borders of periods, clock changes). `MockAPIReportTests` adds up the spending of one month from the mock's answers by itself and compares EUR, USD and AED with the screen. If one row could not be read, there is no total. [ADR 029](docs/adr/029-what-a-report-counts.md) |
| Hidden balances are not even in the file that widgets and Siri read | "Hide balances" and the app lock leave the numbers out of the file that widgets and Siri read, so there is nothing to cover. `PublishTests` and `GlanceWiringTests` check the file. `WidgetUITests` looks at the real Home Screen of a simulator. [ADR 031](docs/adr/031-what-widgets-may-show.md) |
| A receipt is a suggestion until the person saves it | Text is read on the phone. Each value comes with a certainty and a frame in the picture. A total is called clear only when its line says nothing else and every amount after it fits: the same amount again, cash with its change, or the tax in it. An amount above the total under an unknown word is not checked. A receipt never changes a transaction. Tested on 12 texts I wrote (2 are not receipts) and 5 pictures I drew (3 are read, 1 is too blurry on purpose, 1 is not a receipt), so **how well real receipts are read is not known**. [ADR 033](docs/adr/033-reading-receipts-on-the-phone.md) |
| The client library stands alone | `MonetaNetworking` has no dependencies, a DocC catalog and a [runnable example](Examples/MonetaNetworkingExample). |

## Architecture

Feature-first: one Swift package per feature, with five layers inside it (view, view model, use case, repository, store). Calls go one way. A feature never imports another feature (a script checks this). The app target only connects the packages.

```mermaid
flowchart TD
    App["Moneta app (composition root)"] --> Observability
    Observability --> Core
    App --> Sync --> Core
    Transactions & Budgets --> Sync
    Budgets --> NB & MN & Core & DS
    Receipts --> Sync & NB & MN & Core & DS
    Widgets["Widgets extension"] --> Glance --> Core & DS
    App --> Auth & Accounts & Transactions & Transfers & Settings & Insights & Budgets & Reports & Glance & Receipts & Privacy
    Reports --> Core & DS
    Auth & Accounts & Transactions & Transfers --> NB[NetworkingBridge]
    Auth & Accounts & Transactions & Transfers --> MN
    NB --> MN[MonetaNetworking]
    NB --> Core
    Auth & Accounts & Transactions & Transfers & Insights & Privacy --> Core
    Auth & Accounts & Transactions & Transfers & Settings & Insights & Privacy --> DS[DesignSystem]
    DS --> Core
```

| Package | What it holds |
|---|---|
| `Packages/Core` | Money, IBAN (with a small Objective-C target), typed errors, Keychain wrapper, logger |
| `Packages/DesignSystem` | Tokens and components |
| `Packages/MonetaNetworking` | API client, retry, token store actor. No dependencies |
| `Packages/Observability` | Event counts, MetricKit reports and feature flags. Nothing is sent |
| `Packages/Sync` | Saved edits, the sync engine and its waiting times. Knows no feature |
| `Packages/NetworkingBridge` | Turns networking errors into app errors |
| `Packages/Features/Accounts` | Accounts and the total |
| `Packages/Features/Transactions` | Transaction list, search, filters, details |
| `Packages/Features/Transfers` | Transfer form, review, Face ID confirmation, sending, status |
| `Packages/Features/Auth` | Sign-in, session, app lock, deleting the account |
| `Packages/Features/Settings` | Language |
| `Packages/Features/Insights` | Spending questions, category suggestions, last month's figures, the AI switch |
| `Packages/Features/Budgets` | Budgets per category, alerts, quiet hours, links to a budget |
| `Packages/Features/Reports` | Reports for a week, month, quarter or year, their charts, and sharing them as PDF and CSV |
| `Packages/Features/Glance` | What widgets and Siri may show, the widget views, hiding balances |
| `Packages/Features/Receipts` | Reading a receipt, checking it, keeping it with its transaction |
| `Packages/Features/Privacy` | What is stored and sent, and the export as JSON and PDF |

Decisions are written as ADRs, each with a rejected alternative:

[001 Feature-first modularization](docs/adr/001-feature-first-modularization.md) · [002 Dependency injection by hand](docs/adr/002-dependency-injection.md) · [003 In-app language switch](docs/adr/003-in-app-language-switch.md) · [004 Networking in its own package](docs/adr/004-networking-as-its-own-package.md) · [005 Token refresh with an actor](docs/adr/005-token-refresh-with-an-actor.md) · [006 Keychain storage choices](docs/adr/006-keychain-storage-choices.md) · [007 App lock lives in Auth](docs/adr/007-app-lock-lives-in-auth.md) · [008 Money conversion and demo rates](docs/adr/008-money-conversion-and-demo-rates.md) · [009 Cache-first transaction feed](docs/adr/009-cache-first-transaction-feed.md) · [010 Search cancellation with tasks](docs/adr/010-search-cancellation-with-tasks.md) · [011 UIKit transaction list](docs/adr/011-uikit-transaction-list.md) · [012 Objective-C IBAN validator](docs/adr/012-objective-c-iban-validator.md) · [013 Error mapping and session client](docs/adr/013-networking-bridge-and-session-client.md) · [014 Transfer state machine](docs/adr/014-transfer-state-machine.md) · [015 Idempotency key per confirmed quote](docs/adr/015-idempotency-and-quotes.md) · [016 Unknown outcome](docs/adr/016-unknown-outcome.md) · [017 Component snapshots with ImageRenderer](docs/adr/017-component-snapshots-with-imagerenderer.md) · [018 On-device model and Arabic](docs/adr/018-on-device-model-and-arabic.md) · [019 Category override](docs/adr/019-category-override.md) · [020 The model never computes money](docs/adr/020-model-never-computes-money.md) · [022 Category suggestion](docs/adr/022-category-suggestion.md) · [023 Monthly figures without a model](docs/adr/023-monthly-summary-without-a-model.md) · [024 Observability on the device](docs/adr/024-observability-on-the-device.md) · [025 Export and deletion](docs/adr/025-export-and-delete-in-the-app.md) · [026 Offline edits and sync](docs/adr/026-offline-edits-and-sync.md) · [027 Budget alerts on the phone](docs/adr/027-budget-alerts-on-the-phone.md) · [028 Notification permission and push](docs/adr/028-notification-permission-and-push.md) · [029 What a report counts](docs/adr/029-what-a-report-counts.md) · [030 Report as PDF and table](docs/adr/030-report-pdf-and-table.md) · [031 What widgets may show](docs/adr/031-what-widgets-may-show.md) · [032 Siri, Spotlight and Shortcuts](docs/adr/032-app-intents.md) · [033 Reading receipts on the phone](docs/adr/033-reading-receipts-on-the-phone.md) · [034 Receipts sync without pictures](docs/adr/034-receipt-sync-without-pictures.md) · [035 Opening before the server answers](docs/adr/035-open-before-the-server-answers.md)

## What works

- Sign in against a local mock bank API, restore the session at launch, log out. Tokens live only in the Keychain, and the request log carries no token, body or query value.
- Offline, timeout, server error and an ended session each have their own message and a way forward.
- App lock with Face ID, Touch ID or passcode after 30 seconds in the background, and a cover over the app switcher.
- English, Arabic and German (newer than v1.0.0), switchable inside the app. No native speaker has checked the German yet.
- Privacy (newer than v1.0.0): a plain summary of what is stored and sent, an export as a PDF and a JSON file of the profile, accounts, transactions with notes and tags, budgets, and what receipts say (what is left out is in the privacy page), and deleting the account after entering the password again. The server deletes first, and only then the phone. [docs/privacy.md](docs/privacy.md), [ADR 025](docs/adr/025-export-and-delete-in-the-app.md).
- Home: accounts with balances and a total in EUR, converted with fixed demo rates.
- Transactions: grouped by day, paged by cursor, cached, with search, filters, sorting and details.
- Transfers: send money to an IBAN from any account in EUR, USD, EGP, AED or SAR. The server prices it first (rate, fee, what leaves your account) and the review screen shows that price. Declined, refused, price changed, still processing and "we do not know yet" each have their own screen.
- Ask Moneta (newer than the v1.0.0 release): type "how much did I spend on food last month" in English, Arabic or German and get the figure, how the question was read, and the rows behind it. Fixed rules read the question. In English, Apple's on-device model can name the category for a few everyday words the rules do not cover ("films", "flat").
- Category suggestions from keywords and the on-device model, applied only when you accept. Last month's figures against the month before. A switch in Settings turns the model off.
- Budgets (newer than v1.0.0): a monthly limit per category, what is spent and left, and a notification when it gets close or is reached. Quiet hours, a threshold per budget, and links such as `moneta://budgets/Groceries`. Works offline and syncs. The permission is asked only when you turn alerts on ([ADR 028](docs/adr/028-notification-permission-and-push.md)).
- Reports (newer than v1.0.0): income and spending of a week, month, quarter or year, by category, day and shop, next to the same days of the period before. Swift Charts that also work right to left, sideways and with VoiceOver steps (written, not yet heard on a phone). Shared as a PDF or a CSV table: [sample PDF](docs/samples/report-en.pdf), [in Arabic](docs/samples/report-ar.pdf), [in German](docs/samples/report-de.pdf).
- Widgets (newer than v1.0.0): the total balance and the budgets on the Home Screen, what is left of a budget on the Lock Screen as a percentage. They are empty while balances are hidden or the app lock is on. Shortcuts for the balance, this month's spending and a note on the newest transaction, which opens in the editor and is saved by the person ([ADR 032](docs/adr/032-app-intents.md)).
- Receipts (newer than v1.0.0): scan or choose a photo, check the shop, total, currency and date that Apple's Vision read on the phone (English, Arabic, German), pick the transaction from the ones that fit, and find the receipt under it. What a receipt says syncs. The picture never leaves the phone ([ADR 034](docs/adr/034-receipt-sync-without-pictures.md)).
- Counts of closed events (no text, no amounts) and a summary of MetricKit reports, kept on the phone and shown on a debug-only screen. Two feature flags in a bundled file ([ADR 024](docs/adr/024-observability-on-the-device.md)).

### Scrolling 10,000 rows

iPhone 18 Pro simulator (iOS 27.2), Debug build, `ScrollPerformanceUITests`: 10,000 generated rows already loaded, four fast swipes, five iterations each. Not measured on a device. Frame hitches were not measured.

| Metric | UIKit list | SwiftUI `List` |
|---|---|---|
| Peak memory | 78 MB | 85 MB |
| CPU time | 3.81 s | 3.90 s |

Both gaps are small, and memory varied by up to 7% between iterations. An earlier run (2026-12-21, older app and Xcode 27.2) showed 97 MB against 124 MB, a gap that did not repeat on 2026-12-24.

### Loading a long history

A question over 5,000 rows took 3.69 s of the app's own time and now takes 0.66 s, because the saved list is no longer read again after every page. Simulator, Debug build, no network. Numbers, method and a Time Profiler recording are in [docs/performance.md](docs/performance.md).

## Run it

You need Xcode 27.2 or later, XcodeGen and, for the mock bank only, Node 26. v1.0.0 was built on 27.2, and the current numbers are from 27.3. On 2026-12-22 the packages (564 tests), the app tests, the 21 UI tests and the accessibility audit were run again on Xcode 27.3 and passed.

1. A normal run needs the mock bank API, a small Node project of mine (`Moneta-Mock-API`) that is not published yet. To try the app without it, add `-uiTesting` to the scheme's launch arguments in a debug build: it uses the built-in stand-in bank.
2. `xcodegen generate`, open `Moneta.xcodeproj`, run on an iOS 27 simulator.
3. Sign in with `demo@moneta.test` / `moneta-demo-pass` (mock account).

The UI tests use a stand-in server built into debug builds, so they do not need the mock API. Test commands are in [docs/TOOLCHAIN.md](docs/TOOLCHAIN.md) and [docs/testing.md](docs/testing.md).

## Tests

1125 package tests (10 of them only run by hand: measurements, and tests that write samples), 78 app unit tests, UI tests in English, Arabic and German, and 134 tests in the mock API (not published). Measured coverage of the logic layers (domain, service, data) is 76% to 100% in the feature packages and in the networking packages. `Core` is 65% (the Keychain wrapper is tested in the app target, and the connectivity monitor is untested) and the design system is 50%, because it is mostly views. Every number and gap is in [docs/testing.md](docs/testing.md), which also says how to run everything. `fastlane ios test`, `fastlane ios packages` and `fastlane ios build` wrap the commands. The `build` lane compiles Release without signing.

## Known limitations

- The checks that need a person or a real iPhone ([docs/manual-checks.md](docs/manual-checks.md)) **have not been done**, and no German speaker has read the German texts.
- Tested on iOS 27 simulators only. The deployment target is iOS 26, which has not been run, and nothing has been run on a real device.
- VoiceOver has not been run. Apple's accessibility audit (`performAccessibilityAudit`) runs in the UI tests, on each screen as it opens and in the main test once more after one swipe: Home, Transactions, the transfer form, review and result, Settings, Privacy, Ask Moneta, transaction details, the conflict screen, Budgets, Reports and Receipts. It passes, with exceptions that hide a real defect of the same kind in the same place: "text does not grow" on lists and forms at the normal size (the largest size is checked for it), contrast and clipping of what is partly under a bar, clipping without a name on Transactions (the system's search field) and in the form of a receipt, and a list of captions by their text that the pictures show whole. In Arabic, text that the audit finds in the picture but not in the app is only printed. Every rule is in `MonetaUITests/ScreenAudit.swift` or beside its test, with the reason.
- No audit covers sign-in, the launch error, the lock screen, the filter sheet, the sheet that deletes the account, the note editor, an answer of Ask Moneta, the other results of a transfer, the PDF preview, the sheets of a receipt, empty and offline states, the diagnostics screen and the widgets.
- iOS keeps the Keychain when an app is deleted. The session stays there, unused, until the app is installed again, and the first start removes it ([ADR 006](docs/adr/006-keychain-storage-choices.md)).
- Designed with GDPR principles in mind, which is not a claim of legal compliance. What is and is not covered is in [docs/privacy.md](docs/privacy.md), and the threats considered are in [docs/security.md](docs/security.md).
- Without a connection the app cannot know that the server has ended the session, so it still opens with the saved data until it is online again. The app lock applies, and nothing can be sent ([ADR 035](docs/adr/035-open-before-the-server-answers.md)).
- The app lock protects the screen, not the stored data. The passcode fallback screen has not been exercised.
- Logging out removes the session from the device first and then tells the server. If the server is unreachable or the app is closed at once, the server is not told, and the session ends there when it runs out.
- There is no real server. A release build points at a placeholder HTTPS address. The local-network exception used in development is removed from release builds by a build step (checked in the plist of an unsigned Release simulator build, not in a signed archive).
- Landscape is enabled but only the lock screen and Reports have been checked in it.
- System prompts, keyboards and alerts keep the device language when the in-app language is changed.
- If the server sends a transaction whose amount or currency cannot be read, the transaction list skips that row without telling the person. Home shows a warning instead when an account balance is unreadable. This is covered by tests, and the mock server never sends such a row.
- Search shows the newest matches only (up to 50 per account), and says so.
- A filter or a sort may first download the whole history.
- Exchange rates are fixed demo values.
- Offline banners and new error banners are not announced to VoiceOver.
- CI: on GitHub, lint, size limits, architecture rules and a secret scan run on pushes to `main` and `ci/**` and on pull requests. A build and test job for GitHub's `xcode-27` runners starts only by hand or on a `ci/**` branch. So a green badge on `main` says nothing about the tests. The Actions tab has the latest result of that job. It runs the package tests, the app unit tests, the journey and transfer UI tests, the documentation and an unsigned Release build. The other UI tests are only run on my Mac. CI does not check dependencies for known vulnerabilities and makes no software bill of materials. The mock API's workflow is written but has never run.
- No TestFlight or App Store build, because there is no paid Apple Developer membership. [docs/release.md](docs/release.md) says what is missing.
- The component snapshots are for the iPhone 18 Pro simulator with iOS 27.2 and English as the only language of the device, and also pass on the iPhone 17e. Other systems were not tried. `DSTextField` and the loading spinners are not in them.
- Ask Moneta understands few ways of asking, on purpose: a word it does not know means "I did not understand" and no figure. In the last measurement (one run in the simulator, on questions I wrote and had already seen before the final design, so not a blind test; `ModelEvaluation`, [ADR 018](docs/adr/018-on-device-model-and-arabic.md)) the rules and the model together answered 6 of 21 money questions, refused the 9 other requests, and gave no wrong answer. Code refused all 9 before the model was asked. Arabic uses the fixed rules only, because Apple's model does not list Arabic. They know Standard Arabic, Egyptian and the most common Gulf words, which nobody from the Gulf has checked.
- Category suggestions were scored on 120 names I invented, not on bank data ([ADR 022](docs/adr/022-category-suggestion.md)).
- Notes, tags, categories, budgets and what receipts say sync with the server ([ADR 026](docs/adr/026-offline-edits-and-sync.md), [ADR 034](docs/adr/034-receipt-sync-without-pictures.md)). Transfers are never queued offline. Logging out drops edits that were not sent. Background refresh is asked for, but it has never been seen running: the simulator cannot schedule it, and it only works while the app is still in memory.
- Budget alerts are worked out on the phone. A payment is noticed when the app is opened, or in a background refresh if iOS allows one, so an alert can be hours late ([ADR 027](docs/adr/027-budget-alerts-on-the-phone.md)). A real push from a server needs a paid Apple account: nothing sends one. On the simulator, a visible push arrives and its tap opens the budget (`xcrun simctl push`). A silent push that starts a sync is written but has never been seen working: `simctl` refuses a payload without visible text.
- Reports: one report per currency, because old rates are not known. Budgets in an older month are compared with the limits of today. Working out a year from a history of 10,000 rows over two years took 34 ms in the simulator in a Debug build; scrolling it costs as much CPU as with 120 rows. Dropped frames were not measured.
- Widgets and shortcuts were run on a simulator only: the widgets on its Home Screen, the three shortcuts in the Shortcuts app in English. They were not spoken to Siri. The Lock Screen widget was drawn by a test and never put on a Lock Screen. On a phone, the folder shared with the widgets needs signing with a team. A widget shows a payment only after the app ran.
- "Hide balances" covers the amounts in the app, widgets and Siri. They stay visible where a transfer is approved and on its result, in fields one fills in, on the picture of a receipt, and in exported files.
- Receipts: the camera was never used, because the simulator has none. The UI tests hand a picture to the real recognition. A refund is left out when its minus or brackets are clear, offered as uncertain when the mark could be a dash, and read as a payment when it has no sign. The list of purchased things is not read. Logging out deletes the pictures for good, and says so first.
- Budgets in another currency than the payment use the fixed demo rates.
- Searching for a word in a note finds only rows that are saved on the phone, because the server searches the bank's words.
- In Ask Moneta and Reports, spending leaves out transfers (Ask Moneta counts them if you ask) and a refund does not lower it. Budgets do count refunds ([ADR 020](docs/adr/020-model-never-computes-money.md)). If one transaction or one account cannot be read, for example because of its currency, Ask Moneta shows no figure for any period it touches (for an account: for every period), and the last-month card disappears without a message.
- A suggestion waits 4 seconds for the model. The first model request took about 4 seconds in the simulator, so the first suggestion may use keywords only.
- MetricKit delivers only on a real phone, so no real report has been seen, only the conversion tested. The feature flags ship inside the app, so they cannot switch a feature off after release.
- The on-device model has only been run in the simulator. Its memory and energy use were not measured.
- Transfers: Face ID is checked on the phone only. The mock server accepts any signed-in request, so the app is the only gate. A real bank would bind the confirmation to a key in the Secure Enclave and check it on the server. The link between what you confirm and what is sent is enforced by the app's types and tests, not by a cryptographic signature.
- Transfers: a transfer without an answer is saved and comes back after a restart ([ADR 036](docs/adr/036-a-sent-transfer-outlives-the-app.md)), but logging out deletes it, and the app does not warn about that.
- Transfers: the transfer routes exist only in the mock API. The mock keeps its data in memory, never prunes old transfers, and has no rate limit on transfers.
- Transfers: the limit (5,000 EUR equivalent), the fee (0.5%, minimum 1.00, only across currencies) and the rates are made up.
- Transfers: no device passcode set means no transfers. This is covered by a UI test with a stand-in, not by a unit test of the real device check.
- Transfers: VoiceOver now hears screen changes and notices (added after review), but it has not been run on a device. The IBAN, amount and email fields are written left to right in Arabic. The accessibility audit covers the transfer screens at the largest text size. Dark mode and landscape were not checked on the transfer screens (the design system components were, in the snapshots).
