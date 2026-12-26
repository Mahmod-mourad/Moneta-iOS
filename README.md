# Moneta

An iPhone banking app in Swift 6 and SwiftUI: accounts, transactions, transfers with Face ID, budgets, reports, receipts and widgets, in English, Arabic and German. The bank behind it is a mock, so there is no real money and no real data in it. It is a portfolio project, and there is no build to install.

[![iOS CI](https://github.com/Mahmod-mourad/Moneta-iOS/actions/workflows/ios.yml/badge.svg)](https://github.com/Mahmod-mourad/Moneta-iOS/actions/workflows/ios.yml)

| Home | Transactions | The bank did not answer | A report in Arabic |
|---|---|---|---|
| ![Home](docs/screenshots/readme-home.png) | ![Transactions](docs/screenshots/readme-transactions.png) | ![We do not know yet](docs/screenshots/readme-unknown.png) | ![A report in Arabic](docs/screenshots/readme-report-ar.png) |

## Three problems worth a look

### The money may be gone, and the answer never came

A transfer is sent and the connection drops. "It failed" could make someone pay twice. "It was sent" could be a lie. So every confirmed transfer has a key, and the app asks the bank for that key. If the bank has it, that is the answer. If not, the same request goes out once more with the same key. And if nobody answers, the screen says that we do not know yet.

The key is saved before the request leaves. So the question is still there when iOS has closed the app in between, and the next start asks the bank first.

Sending without Face ID is not possible even by mistake: the function that sends only takes a `ConfirmedTransfer`, and nothing outside the state machine can make one.

[`SubmitTransferUseCase`](Packages/Features/Transfers/Sources/Transfers/Service/SubmitTransferUseCase.swift) · [`TransferMachine`](Packages/Features/Transfers/Sources/Transfers/Domain/TransferMachine.swift) · [its tests](Packages/Features/Transfers/Tests/TransfersTests/TransferMachineTests.swift) · decisions [014](docs/adr/014-transfer-state-machine.md), [016](docs/adr/016-unknown-outcome.md) and [036](docs/adr/036-a-sent-transfer-outlives-the-app.md)

### Ten requests learn at once that the token is too old

A refresh token works once, and using it a second time ends the session. If each of the ten refreshed by itself, the person would be signed out. One actor runs the refresh, and the other nine wait for it.

[`TokenStore`](Packages/MonetaNetworking/Sources/MonetaNetworking/TokenStore.swift) · [its tests](Packages/MonetaNetworking/Tests/MonetaNetworkingTests/TokenStoreConcurrencyTests.swift) · decision [005](docs/adr/005-token-refresh-with-an-actor.md)

### The same note is changed on two phones, and one is offline

An edit is saved on the phone before it is sent, so it is still there after the app was killed. When the connection is back, the app compares three copies, field by field. Tags from both sides stay. If both sides changed the note, the person sees both texts and chooses.

[`SyncEngine`](Packages/Sync/Sources/Sync/SyncEngine.swift) · [`AnnotationEdit`](Packages/Features/Transactions/Sources/Transactions/Domain/AnnotationEdit.swift) · [its tests](Packages/Features/Transactions/Tests/TransactionsTests/AnnotationEditTests.swift) · decision [026](docs/adr/026-offline-edits-and-sync.md)

And one about AI: Apple's on-device model helps to read a question, but it can only name a category. It has no way to write a number. Decision [018](docs/adr/018-on-device-model-and-arabic.md).

## Run it

You need Xcode 27.2 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen). There is no server to start and no key to get.

```sh
xcodegen generate
open Moneta.xcodeproj
```

Choose the scheme **Moneta Demo** and an iPhone simulator with iOS 27, and press Run. Sign in with `demo@moneta.test` and `moneta-demo-pass`. The bank is compiled into debug builds: four months of payments in Berlin, and what you send shows up in the list. Face ID is answered by a stand-in that always says yes.

The scheme **Moneta** talks to my mock bank instead, a small Node project that is not published yet.

## How it is built

```mermaid
flowchart LR
    View --> VM["View model"] --> UC["Use case"] --> R["Repository"] --> S["SwiftData, Keychain, the bank"]
```

Eleven features, each a Swift package with these five layers. Calls go one way. A feature never imports another one: the app hands it a closure, and [a script](scripts/check-architecture.sh) fails when somebody breaks the rule. They share little: `Core` for money and the Keychain, `DesignSystem`, `Sync`, and `MonetaNetworking`, which has no dependencies and its own [runnable example](Examples/MonetaNetworkingExample). All packages are in [docs/architecture.md](docs/architecture.md).

## Tests

About 1,200 tests of the packages, 90 of the app and 140 of the screens, which run against the built-in bank. The rules for sending money are tested as a table: every state of a transfer against every event. The screen tests close the app while the bank is silent, take the connection away, and run Apple's accessibility audit in three languages and at the largest text size.

[docs/testing.md](docs/testing.md) has the coverage, the gaps, and the tests to read first: the ones that guard money.

## What is missing

- Nothing has run on a real iPhone, and nobody has listened to it with VoiceOver. [The list of checks](docs/manual-checks.md) is written and not done.
- Face ID is checked on the phone only. A real bank would ask for a signature from the Secure Enclave and check it on the server.
- Logging out while a transfer has no answer deletes its key, and the app does not warn about it.
- Receipts were tested with 12 texts and 5 pictures that I made. How well real ones are read is not known.
- The badge above covers lint, size and architecture. The build and the tests are a job of their own, which only runs by hand or on a `ci/**` branch.

There are more in [docs/limitations.md](docs/limitations.md).

## Read more

[What works](docs/features.md) · [What is claimed, and the test for it](docs/claims.md) · [36 decisions](docs/adr/README.md) · [Performance](docs/performance.md) · [Security](docs/security.md) · [Privacy](docs/privacy.md) · [All screens](docs/screenshots.md) · [Changes](CHANGELOG.md)
