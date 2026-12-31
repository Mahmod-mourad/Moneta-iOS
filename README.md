# Moneta

An iPhone banking app in Swift 6 and SwiftUI: accounts, transactions, transfers with Face ID, budgets, reports, receipts and
widgets, in English, Arabic and German. The bank behind it is a mock, so there is no real money and no real data in it. It is
a portfolio project, and there is no build to install.

[![iOS CI](https://github.com/Mahmod-mourad/Moneta-iOS/actions/workflows/ios.yml/badge.svg)](https://github.com/Mahmod-mourad/Moneta-iOS/actions/workflows/ios.yml)

17 Swift packages, no third-party packages, about 1,400 tests and 36 recorded decisions.

**[Screens](#screens) · [Three problems](#three-problems-worth-a-look) · [System design](docs/system-design.md) ·
[Architecture](docs/architecture.md) · [Decisions](#decisions) · [Run it](#run-it)**

## Screens

| Home | Transactions | Review, then Face ID | The bank did not answer |
|---|---|---|---|
| ![Home](docs/screenshots/readme-home.png) | ![Transactions](docs/screenshots/readme-transactions.png) | ![The review of a transfer](docs/screenshots/readme-review.png) | ![We cannot confirm this transfer yet](docs/screenshots/readme-unknown.png) |

| Budgets | Ask Moneta | A receipt, read on the phone | A report in Arabic, dark |
|---|---|---|---|
| ![Budgets](docs/screenshots/readme-budgets.png) | ![An answer about spending](docs/screenshots/readme-ask.png) | ![A receipt with the values found in it](docs/screenshots/readme-receipt.png) | ![A report in Arabic in dark mode](docs/screenshots/readme-report-ar.png) |

## Three problems worth a look

### The money may be gone, and the answer never came

A transfer is sent and the connection drops. "It failed" could make someone pay twice. "It was sent" could be a lie. So every
confirmed transfer has a key, and the app asks the bank for that key before it sends anything again.

```mermaid
sequenceDiagram
    actor P as Person
    participant A as App
    participant F as File on the phone
    participant B as Bank

    P->>A: Confirm with Face ID
    A->>F: Save the transfer and its key
    A->>B: POST /transfers with the key
    B--xA: No answer
    A->>B: GET /transfers?idempotencyKey=
    alt The bank has it
        B-->>A: The transfer
        A-->>P: Its status
    else The bank never saw the key
        A->>B: POST again, with the same key
        B-->>A: The transfer
        A-->>P: Its status
    else The bank cannot be asked
        A-->>P: "We cannot confirm this transfer yet"
    end
```

The key is saved before the request leaves. So the question is still there when iOS has closed the app in between, and the
next start asks the bank first and sends nothing by itself.

The function that sends only takes a `ConfirmedTransfer`. The state machine makes one when the person confirms, or from the
saved copy of one that was confirmed before. Face ID opens a key in the Secure Enclave, and that key signs the amount, the
IBAN and the idempotency key, so the server can check what was approved. "Check status" may send that same signed transfer
once more, with the same key.

[`SubmitTransferUseCase`](Packages/Features/Transfers/Sources/Transfers/Service/SubmitTransferUseCase.swift) ·
[`TransferMachine`](Packages/Features/Transfers/Sources/Transfers/Domain/TransferMachine.swift) ·
[its tests](Packages/Features/Transfers/Tests/TransfersTests/TransferMachineTests.swift) · decisions
[014](docs/adr/014-transfer-state-machine.md), [016](docs/adr/016-unknown-outcome.md),
[036](docs/adr/036-a-sent-transfer-outlives-the-app.md) and [038](docs/adr/038-the-phone-signs-the-exact-transfer.md)

### Ten requests learn at once that the token is too old

A refresh token works once, and using it a second time ends the session. If each of the ten refreshed by itself, the person
would be signed out. One actor runs the refresh, and the other nine wait for it.

[`TokenStore`](Packages/MonetaNetworking/Sources/MonetaNetworking/TokenStore.swift) ·
[its tests](Packages/MonetaNetworking/Tests/MonetaNetworkingTests/TokenStoreConcurrencyTests.swift) · decision
[005](docs/adr/005-token-refresh-with-an-actor.md)

### The same note is changed on two phones, and one is offline

An edit is saved on the phone before it is sent, so it is still there after the app was killed. When the connection is back,
the app compares three copies, field by field. Tags from both sides stay, and for the category the last change wins. If both
sides changed the note, the person sees both texts and chooses.

[`SyncEngine`](Packages/Sync/Sources/Sync/SyncEngine.swift) ·
[`AnnotationEdit`](Packages/Features/Transactions/Sources/Transactions/Domain/AnnotationEdit.swift) ·
[its tests](Packages/Features/Transactions/Tests/TransactionsTests/AnnotationEditTests.swift) · decision
[026](docs/adr/026-offline-edits-and-sync.md)

## How it fits together

```mermaid
flowchart TB
    bank["<b>Bank API</b><br/>a mock in this project"]
    subgraph phone["iPhone"]
        app["<b>Moneta app</b><br/>SwiftUI, 17 Swift packages"]
        widgets["Widget extension"]
        siri["Siri and Shortcuts"]
        onDevice["Face ID, Vision,<br/>Foundation Models"]
        keychain[("Keychain<br/>tokens, profile")]
        stores[("SwiftData and files<br/>a folder per person")]
        shared[("App Group file<br/>totals only")]
    end
    bank <-->|"HTTP(S)"| app
    app --> onDevice
    app <--> keychain
    app <--> stores
    app --> shared
    widgets --> shared
    siri --> shared
```

Eleven features, each a Swift package with the same layering. Calls go one way. A feature never imports another one: the
app hands it a closure, and [a script](scripts/check-architecture.sh) fails when somebody breaks the rule.

```mermaid
flowchart LR
    View --> VM["View model"] --> UC["Use case"] --> R["Repository"] --> S["SwiftData, Keychain, the bank"]
```

The [system design](docs/system-design.md) has the promises the app makes, where data lives, what it asks of the server, the
flows and what happens when each part fails. The package graph is in [architecture](docs/architecture.md).

## Decisions

Each decision has a page with what was chosen and what was turned down, and most say what it costs. A few of the 36:

| Question | Chosen | Turned down | Page |
|---|---|---|---|
| The answer to a transfer is lost | Ask by key, then send once more with the same key | Calling it failed, or retrying the `POST` blindly | [016](docs/adr/016-unknown-outcome.md) |
| Many requests get a 401 at once | One actor runs one refresh | Every request refreshing, or a lock | [005](docs/adr/005-token-refresh-with-an-actor.md) |
| A note is edited offline | Save first, then merge three copies | Last writer wins for notes, or CRDTs | [026](docs/adr/026-offline-edits-and-sync.md) |
| Who may produce a number | Code only. The on-device model names a category | A model that adds up transactions | [020](docs/adr/020-model-never-computes-money.md) |
| What a widget can see | One small file of totals | Sharing the database, or a session in the widget | [031](docs/adr/031-what-widgets-may-show.md) |
| Where module borders are | One package per feature, checked by a script | Layer folders in one target, or a DI framework | [001](docs/adr/001-feature-first-modularization.md), [002](docs/adr/002-dependency-injection.md) |
| A list of 10,000 rows | A UIKit collection view | Only a SwiftUI `List`. A second measurement found the gap much smaller, and the page says so | [011](docs/adr/011-uikit-transaction-list.md) |

[All decisions](docs/adr/README.md)

## Built with

- **Language:** Swift 6 language mode with strict concurrency. One small Objective-C class checks IBANs.
- **UI:** SwiftUI, one UIKit collection view, Swift Charts.
- **Data:** SwiftData, Keychain, `URLSession` behind [its own client package](Examples/MonetaNetworkingExample).
- **System:** Face ID, WidgetKit, App Intents, Vision, Foundation Models, notifications, background refresh, MetricKit.
- **Tools:** Swift Testing, XCUITest, XcodeGen, SwiftLint, Fastlane, GitHub Actions.
- **Targets:** iOS 26. It was only tried on iOS 27 simulators.

## Run it

You need Xcode 27.2 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen). There is no server to start and no key to
get.

```sh
xcodegen generate
open Moneta.xcodeproj
```

Choose the scheme **Moneta Demo** and an iPhone simulator with iOS 27, and press Run. Sign in with `demo@moneta.test` and
`moneta-demo-pass`. The bank is compiled into debug builds: four months of payments in Berlin, and what you send shows up in
the list. Face ID is answered by a stand-in that always says yes.

The scheme **Moneta** talks to a server on this Mac instead: my mock bank, or the backend that I wrote for it (NestJS, PostgreSQL,
Redis). Neither is published yet. The backend answers the same requests, and
[seven screen tests](docs/testing.md#against-a-real-server) ran against it.

## Tests and checks

About 1,200 tests of the packages, 90 of the app and 140 of the screens, which run against the built-in bank. The rules for
sending money are tested as a table: every state of a transfer against every event. The screen tests close the app while the
bank is silent, take the connection away, and run Apple's accessibility audit in English, Arabic and German, and at the
largest text size in English and German.

CI runs the journey and transfer screen tests. The rest of them ran on my Mac only. Fastlane needs Ruby and `bundle install`
first.

```sh
bundle exec fastlane ios test        # app unit tests
bundle exec fastlane ios packages    # every package
bash scripts/check-architecture.sh --all
```

Line coverage of the logic layers, measured on 2026-12-25: Transfers 98%, Transactions 97%, `MonetaNetworking` 98%, Sync 95%,
and Auth, the lowest of the features, 76%. [docs/testing.md](docs/testing.md) has every package, the gaps, and the tests to
read first: the ones that guard money.

## What is missing

- Nothing has run on a real iPhone, and nobody has listened to it with VoiceOver. [The list of checks](docs/manual-checks.md)
  is written and not done.
- The key that signs transfers was tested on the simulator, which has no Secure Enclave. The mock API ignores the signature. Only
  the backend checks it.
- Logging out while a transfer has no answer deletes its key, and the app does not warn about it.
- Receipts were tested with 12 texts and 5 pictures that I made. How well real ones are read is not known.
- The badge above covers secrets, lint, size and architecture. The build and the tests are a job of their own, which only runs
  by hand or on a `ci/**` branch.

There are more in [docs/limitations.md](docs/limitations.md).

## Read more

[What works](docs/features.md) · [What is claimed, and the test for it](docs/claims.md) · [System design](docs/system-design.md)
· [Performance](docs/performance.md) · [Security](docs/security.md) · [Privacy](docs/privacy.md) ·
[All screens](docs/screenshots.md) · [Changes](CHANGELOG.md)

## License

All rights reserved. You may read the code to judge the work; see [LICENSE](LICENSE).
