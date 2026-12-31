# Testing

How the tests are organised, what they cover, and what they do not.

## Run everything

| What | Command |
|---|---|
| One package | `cd Packages/Features/Transfers && xcodebuild test -scheme Transfers -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2'` |
| Design system | the same with `-testLanguage en -testRegion US`, because the snapshots are for a device in English (ADR 017) |
| App unit tests | `xcodegen generate && xcodebuild test -project Moneta.xcodeproj -scheme Moneta -destination '<same>' -only-testing:MonetaTests` |
| UI tests | the same with `-only-testing:MonetaUITests` (runs against a stand-in bank built into debug builds, so no server is needed) |
| Mock API | `cd ../Moneta-Mock-API && npm test` |
| Coverage | `scripts/coverage.sh [Package ...]` |

The feature packages are iOS only, so `swift test` does not work for them. Use `xcodebuild`.

## Coverage, measured

`scripts/coverage.sh` runs each package's tests with code coverage on, and reads the result with `xccov`. It prints two numbers:

- **all**: every source file in the package.
- **logic**: only the `Domain`, `Service` and `Data` folders. Core, MonetaNetworking and NetworkingBridge have no such folders, so for them it is every source file.

The logic number is the one that says something. The views in `Presentation` are covered by UI tests, not unit tests, and a unit test run cannot see them, which is why the "all" number is lower.

Measured on 2026-12-25 with `scripts/coverage.sh`, iPhone 18 Pro (the first eight) and iPhone 17e simulators on iOS 27.2,
Xcode 27.3, Debug build, line coverage. An older table was read with `llvm-cov`, which counts lines in a slightly different way, so do not compare small
changes with it.

| Package | all | logic | unit tests |
|---|---|---|---|
| Core | 64.6% | 64.6% | 50 |
| DesignSystem | 49.6% | 49.6% | 22 |
| MonetaNetworking | 98.1% | 98.1% | 148 |
| NetworkingBridge | 100.0% | 100.0% | 4 |
| Observability | 92.2% | 92.2% | 15 |
| Sync | 94.8% | 94.8% | 23 |
| Auth | 47.4% | 75.7% | 211 |
| Accounts | 52.8% | 97.2% | 31 |
| Transactions | 43.8% | 97.0% | 106 |
| Transfers | 51.7% | 98.4% | 96 |
| Settings | 16.4% | 100.0% | 9 |
| Insights | 48.7% | 87.9% | 87 |
| Budgets | 45.4% | 90.9% | 105 |
| Privacy | 56.4% | 98.7% | 21 |
| Reports | 40.6% | 95.7% | 65 |
| Glance | 61.9% | 94.9% | 35 |
| Receipts | 48.8% | 97.8% | 97 |

All packages were measured on the same commit, except Transfers, which was measured again after two tests were added. Together 1125 tests. That was before the review of the same day, which added about 80; the percentages were not measured again. Four of them are measurements that are skipped unless asked for: three in Insights (`TEST_RUNNER_MODEL_EVAL=1`,
`TEST_RUNNER_MODEL_PERF=1`) and one in Transactions (`TEST_RUNNER_HISTORY_PERF=1`).
Also skipped unless asked for: the sample reports (`TEST_RUNNER_REPORT_SAMPLES`), how long a report takes (`TEST_RUNNER_REPORT_PERF=1`), the widget pictures (`TEST_RUNNER_WIDGET_PICTURES`), three memory measurements in Receipts (`TEST_RUNNER_RECEIPT_MEMORY=1`). The rest passed.

Not measured: the `Moneta` app target (composition root, about 90 unit tests) and the UI test run.

### What the low numbers are

- **Core 64.6%**: `SystemKeychain` (53 lines) and `Connectivity` (17 lines) have no tests inside the package. `SystemKeychain` is tested in the app target (`MonetaTests/SystemKeychainTests`) against the real Keychain, so this number understates it. `Connectivity` wraps the system network monitor and has no test; the UI tests use a stand-in for it.
- **DesignSystem 49.6%**: tokens and components are mostly views. 7 snapshot tests (7 components x 4 variants = 28 pictures,
  ADR 017) check what the components look like. `DSTextField`, `ProgressView` and loading states are not in the snapshots because
  `ImageRenderer` cannot draw them. The row that stacks at large text sizes and the sheet cover are only seen in UI tests.
- **Auth logic 75.7%**: the gap is `LocalAuthenticationAuthenticator` (17 lines, the real `LAContext` call), and `UITestingTransport` and `UITestingDevice` (112 lines of debug-only stand-ins). The real Face ID prompt cannot run in a unit test. Its result mapping is tested.
- **Auth, Transactions, Transfers "all"**: the views.

## The tests that guard money

These are the ones to read first.

| Risk | Test |
|---|---|
| A transfer without a confirmation | `TransferMachineTests`: 200 state and event pairs against a hand-written table of 31 legal moves; `ConfirmedTransfer` can only be made inside the state machine |
| Something else is sent than what was approved | `SigningPayloadTests` (the bytes, with an example that the backend tests too), `TransferApprovalFlowTests` (the signature is for the key that is sent, and a second send carries the same one) |
| A failed Face ID becoming "go ahead" | `SignerProblemTests` and `TransferFlowViewModelTests`: every answer is checked by itself, and none of them sends |
| Sending twice because the app was closed before the answer | `SentTransferTests`, `RestoredTransferTests`; `TransferRestartUITests` closes the app while the bank is silent |
| Sending twice after a lost answer | `SubmitTransferUseCaseTests`, `TransferFlowOutcomeTests`; the mock's `lost_response` switch |
| Ten requests with one expired token | `MonetaNetworking` token store tests: exactly one refresh, repeated for 25 rounds |
| Money arithmetic | `MoneyArithmeticTests`, `TransferRulesTests` (zero, negative, decimals, large values) |

## Known gaps

- Landscape is covered only on the lock screen and in Reports. Dark mode is covered by the component snapshots, by `InsightsAppearanceUITests` (Ask Moneta, a suggestion, Settings) and by the dark mode tests of Budgets, Reports and Receipts. Home, the transaction list and the transfer screens were not checked in it. The largest text size is covered by the accessibility audit and by the snapshots.
- No test checks that a screenshot matches its state. A human looked at each one.
- `AppSwitcherUITests` only takes a picture. Whether an open sheet is covered there is checked by a person.
- UI tests wait on real time in places (app lock tests sleep 3 to 5 seconds, and one test against the real mock 31) and share simulator state.
- Nothing has run on a real device or on iOS 26.

## Documentation and the example

`MonetaNetworking` has a DocC catalog (a landing page and three articles: getting started, token refresh,
errors). Build it with no warnings expected:

```sh
cd Packages/MonetaNetworking
xcodebuild docbuild -scheme MonetaNetworking -destination 'generic/platform=macOS'
```

`cd Examples/MonetaNetworkingExample && swift run` runs the client against a stub server. It signs in with an expired
token, shows the client renewing it and replaying the request, then shows a 404 as `APIError.notFound`.
It is not a test: it prints and does not assert. The behavior it shows is covered by `AuthHandlerTests`
and `TokenStoreConcurrencyTests`.

## Snapshots

```sh
cd Packages/DesignSystem
xcodebuild test -scheme DesignSystem -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2' -testLanguage en -testRegion US
# record or update (reports an issue on purpose, then run again without it):
TEST_RUNNER_RECORD_SNAPSHOTS=1 xcodebuild test -scheme DesignSystem -destination '...same...' -testLanguage en -testRegion US
```

References are in `Packages/DesignSystem/Tests/DesignSystemTests/__Snapshots__`. They only match on the
simulator above. After re-recording, open every changed picture before committing.

## Checks and lanes

```sh
swiftlint lint --strict --quiet            # style, function length, complexity
bash scripts/check-size.sh --all           # 250 lines of code per file, 400 for tests; blank lines and comments do not count
bash scripts/check-architecture.sh --all   # layers, money rules, no feature imports another feature
bundle exec fastlane ios test              # app unit tests
bundle exec fastlane ios packages          # every package on the simulator
bundle exec fastlane ios build             # Release build, unsigned
```

Fastlane needs Ruby 3.4 (`brew install ruby`, then put it first on `PATH`) and `bundle install`. The system
Ruby 2.6 is too old. The first version of `check-size.sh` only looked at `.cs` files, so a clean run proved
nothing about Swift. It now defaults to Swift, and a 300-line file was checked to fail it.

The last full run of every package was on 2026-12-25, about 1,200 tests, all passing. The coverage above was measured before it, with 1125. `scripts/coverage.sh` shows no numbers when the repository is under `/tmp`.
Insights is at 87.9% because no unit test calls Apple's real model.

`SyncUITests` (eleven tests: waiting, sent, changed in two places, refused, and the conflict screen and a version that changes again in
Arabic, German and with the largest text; the audit runs on the first conflict screen only) and `MockAPISyncTests` (one test, needs a mock that was just started) are run by name, not by a lane.
`BudgetsUITests` (eleven tests: create, edit, remove, links, refused, alert choices, three languages, dark mode, largest text; five of them run
Apple's accessibility audit) and `BudgetProblemsUITests` (a transaction that cannot be read, saved numbers, never loaded) use the stand-in
bank. `MockAPIBudgetTests` needs the real mock on port 3000 and `TEST_RUNNER_MOCK_API=1`: a payment passes the limit, the notification
comes, the app is closed, and opening the notification opens the budget. The test uses the Open button behind a swipe, because a tap that a
test makes in that list does nothing in the simulator. `AlertHistoryTests` plays 300 made-up months of 25 random amounts, some with missing
transactions, and checks after each step that nothing is told twice and nothing false stays. Closing has tests of its own, and
`WaitingAlertTests` changes the settings and the budgets while an alert waits, with a connection, with saved rows and without either.
`ReportsUITests` (9 tests: periods, currencies, choosing in a chart, sharing, a missing transaction, sideways, three languages, dark mode and
largest text, with Apple's accessibility audit) use the stand-in bank. `MockAPIReportTests` needs the real mock and adds up one month by itself.
`SampleReportTests` writes the PDFs in `docs/samples` when `TEST_RUNNER_REPORT_SAMPLES` names a folder.
`HiddenAmountsUITests` (five tests) turns "Hide balances" on, walks through Home, budgets, reports, Ask Moneta, transactions and the transfer form
in English and partly in Arabic, opens a receipt, and fails if any label has a currency sign or code (EUR, USD, AED, SAR, EGP) beside a digit. It also checks that the review of a transfer still shows the amount.
`WidgetUITests` puts both widgets on the real Home Screen of the simulator, hides the balances, and checks that both say so. `ShortcutsUITests` runs the
three shortcuts in Apple's Shortcuts app. Both leave the app and change the simulator, so they are skipped unless `TEST_RUNNER_WIDGETS=1` is
set, and the app has to be uninstalled first. `WidgetPictureTests` draws the widgets in three languages and at the largest text size.
`ReceiptsUITests` (13 tests) hands a drawn receipt to the real recognition and checks what is kept, in three languages, in dark mode and with
the largest text, with Apple's accessibility audit. `MockAPIReceiptTests` needs the real mock (`TEST_RUNNER_MOCK_API=1`): a receipt is synced, and
the server has no picture. `MemoryTests` measures the memory while large pictures are made smaller and only runs with
`TEST_RUNNER_RECEIPT_MEMORY=1`.
`ObservabilityUITests` (two tests: flags turn features off, and a transfer leaves only a count) is run by name, not by a lane.
`InsightsStatesUITests` shows every message of the Insights screens with a stand-in model that only debug builds have.

For v1.0.0, `fastlane ios packages` (2026-12-22): Core 45, DesignSystem 19, MonetaNetworking 146,
NetworkingBridge 4, Auth 185, Accounts 24, Transactions 44, Transfers 89, Settings 8. That is 564, all passing.
The `ui` lane runs the journey and the transfer tests (21), all passing. The accessibility audit
(`AccessibilityAuditUITests`, three tests then) and the lock-screen tests are run by name, not by a lane.

## What the accessibility audit does not check

Every UI test that runs Apple's audit does it through `MonetaUITests/ScreenAudit.swift`, so there is one set of rules.
`AccessibilityAuditUITests` (five tests: English, Arabic, German, and English and German at the largest text size) looks at Home,
Transactions, the transfer form, review, result, Settings and Privacy as they open, and once more after one swipe.
`InsightsAppearanceUITests` (dark, Arabic, German, largest text) looks at Ask Moneta, transaction details with a suggestion, and
Settings. The conflict screen, Budgets, Reports and Receipts are looked at in their own tests.

What is not reported, and why:

- Contrast is checked first and alone. Together with the other checks it reads colours beside the words, because those checks change the text size and move the page.
- Contrast and clipping of something partly under a bar or outside the window. The bars are translucent, so the audit reads the blur.
- Contrast of a disabled control.
- "Text does not grow" on lists and forms at the normal size, where the audit says it of rows that do grow. The largest-text tests check it,
  and excuse only the buttons in the bar of a sheet, whose size iOS limits.
- Captions that the audit calls clipped and that the pictures show whole. They are listed by their text, so another clipped text fails.
- On Transactions, findings without a name about text size and clipping, and the size of the "Clear text" button: they belong to the system's search field. In the form of a receipt at the normal size,
  clipping without a name: the largest size has none. A real finding without a name in those two places would be hidden.
- Text that the audit sees in the picture but not in the app is looked up in the picture (`TextsInPicture`). In Arabic it is only printed, as
  `AUDIT-UNNAMED|...`, because the recognition of text reads Arabic wrong. The numbers on the axes of the charts are silent on purpose.

Suppressed findings are printed as `AUDIT-SUPPRESSED|...` in the test log.

Never audited: sign-in, the launch error, the lock screen, the filter sheet, the sheet that deletes the account, the note editor, an answer of
Ask Moneta, the other results of a transfer, the PDF preview, the sheets of a receipt, empty and offline states, the diagnostics screen and
the widgets. Arabic at the largest size is not audited on the main screens. VoiceOver itself was not run.

## Against a real server

The `MockAPI…` tests use the real network, Keychain and Face ID check of the simulator. They run against the mock bank on port 3000, or
against the backend. For the backend, start `Moneta-Backend` with `GATEWAY_PORT=3100` and fresh data, and run one test at a time after
`xcrun simctl uninstall booted com.moneta.app`:

```sh
TEST_RUNNER_MOCK_API=1 TEST_RUNNER_SERVER_URL=http://localhost:3100 xcodebuild test -project Moneta.xcodeproj -scheme Moneta \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' MONETA_API_BASE_URL=http://localhost:3100 \
  -only-testing:MonetaUITests/MockAPITransferTests
```

On 2026-12-31 these passed against the backend: sign in and open again, a token that ran out, a session that ended, a signed transfer
with the app closed before the answer, a receipt, a budget alert from a real payment, and last month's report next to a sum made by hand.

Three tests are skipped there, because only the mock can be told to fail. The backend has its own tests for that, which kill its services.
Face ID needs a quiet Mac: under a heavy load the simulator gives up after five seconds, and the app says that nothing was sent.
