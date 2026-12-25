# Testing

How the tests are organised, what they cover, and what they do not.

## Run everything

| What | Command |
|---|---|
| One package | `cd Packages/Features/Transfers && xcodebuild test -scheme Transfers -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2'` |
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

Measured on 2026-12-25 with `scripts/coverage.sh`, iPhone 17e simulator on iOS 27.2, Xcode 27.3, Debug
build, line coverage. An older table was read with `llvm-cov`, which counts lines in a slightly different way, so do not compare small
changes with it.

| Package | all | logic | unit tests |
|---|---|---|---|
| Core | 64.6% | 64.6% | 50 |
| DesignSystem | 49.6% | 49.6% | 22 |
| MonetaNetworking | 98.0% | 98.0% | 147 |
| NetworkingBridge | 100.0% | 100.0% | 4 |
| Observability | 92.2% | 92.2% | 15 |
| Sync | 94.6% | 94.6% | 22 |
| Auth | 45.1% | 74.6% | 205 |
| Accounts | 53.7% | 97.2% | 31 |
| Transactions | 43.9% | 96.9% | 105 |
| Transfers | 51.1% | 98.4% | 93 |
| Settings | 16.4% | 100.0% | 9 |
| Insights | 47.8% | 87.4% | 84 |
| Budgets | 44.3% | 90.8% | 101 |
| Privacy | 55.9% | 97.4% | 20 |
| Reports | 40.5% | 95.9% | 64 |
| Glance | 61.9% | 94.9% | 35 |
| Receipts | 47.2% | 97.7% | 85 |

All packages were measured in one run on 2026-12-25, and Insights and Receipts again after their last fixes (one new test). Together 1092. Four of them are measurements that are skipped unless asked for: three in Insights (`TEST_RUNNER_MODEL_EVAL=1`,
`TEST_RUNNER_MODEL_PERF=1`) and one in Transactions (`TEST_RUNNER_HISTORY_PERF=1`).
Also skipped unless asked for: the sample reports (`TEST_RUNNER_REPORT_SAMPLES`), how long a report takes (`TEST_RUNNER_REPORT_PERF=1`), the widget pictures (`TEST_RUNNER_WIDGET_PICTURES`), three memory measurements in Receipts (`TEST_RUNNER_RECEIPT_MEMORY=1`). The rest passed.

Not measured: the `Moneta` app target (composition root, 66 unit tests) and the UI test run.

### What the low numbers are

- **Core 64.6%**: `SystemKeychain` (53 lines) and `Connectivity` (17 lines) have no tests inside the package. `SystemKeychain` is tested in the app target (`MonetaTests/SystemKeychainTests`) against the real Keychain, so this number understates it. `Connectivity` wraps the system network monitor and has no test; the UI tests use a stand-in for it.
- **DesignSystem 49.6%**: tokens and components are mostly views. 7 snapshot tests (7 components x 4 variants = 28 pictures,
  ADR 017) check what the components look like. `DSTextField`, `ProgressView` and loading states are not in the snapshots because
  `ImageRenderer` cannot draw them. The row that stacks at large text sizes and the sheet cover are only seen in UI tests.
- **Auth logic 74.6%**: the gap is `LocalAuthenticationAuthenticator` (17 lines, the real `LAContext` call), and `UITestingTransport` and `UITestingDevice` (112 lines of debug-only stand-ins). The real Face ID prompt cannot run in a unit test. Its result mapping is tested.
- **Auth, Transactions, Transfers "all"**: the views.

## The tests that guard money

These are the ones to read first.

| Risk | Test |
|---|---|
| A transfer without a confirmation | `TransferMachineTests`: 180 state and event pairs against a hand-written table of 27 legal moves; `ConfirmedTransfer` can only be made inside the state machine |
| Face ID result becoming "go ahead" | `DeviceOwnerCheckTests` (Auth) and `OwnerCheckMappingTests` (app): every answer is checked by itself, and only a real success may pass. Checked by breaking the mapping on purpose: both fail |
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
xcodebuild test -scheme DesignSystem -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2'
# record or update (reports an issue on purpose, then run again without it):
TEST_RUNNER_RECORD_SNAPSHOTS=1 xcodebuild test -scheme DesignSystem -destination '...same...'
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

The last full run of every package is the table under "Coverage, measured": 1092 tests on 2026-12-25, 1091 of them in one run and a new one in Insights after it. `scripts/coverage.sh` shows no numbers when the repository is under `/tmp`.
Insights is at 87.4% because no unit test calls Apple's real model.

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
`HiddenAmountsUITests` (four tests) turns "Hide balances" on, walks through Home, budgets, reports, Ask Moneta, transactions and the transfer form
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
(`AccessibilityAuditUITests`, three tests) and the lock-screen tests are run by name, not by a lane.

## What the accessibility audit does not check

`AccessibilityAuditUITests` runs Apple's audit on seven screens (Home, Transactions, the transfer form, review, result, Settings
and Privacy) in five runs: English, Arabic and German, and English and German at the largest text size. Some findings are suppressed
because they came from the system (the translucent bars, the search bar, one unnamed item on the result screen, unnamed text on Home and Privacy when they are scrolled in Arabic),
the largest-text runs skip contrast, and the scrolled passes skip contrast and clipping. The rules work on screen name and audit type,
not on one named element, so a real defect of the same kind on the same screen would be hidden. The
suppressed findings are printed as `AUDIT-SUPPRESSED|...` in the test log. VoiceOver itself was not run.
The last run of the audit (Xcode 27.3, 2026-12-24) printed 166 suppressed findings across the five tests, and zero reported ones.
The normal sizes ran on the iPhone 18 Pro and the largest text on the iPhone 17e. In an earlier run on an iPhone 17e the Arabic test reported the "Clear text" button of the system search
field as too small. That button is Apple's and was left as it is.

A few German captions that the audit calls clipped, and that the pictures show whole, are listed by name in
`isGermanCaptionSeenWhole`. Other clipped German text fails, unless one of the general rules above skips it.

`InsightsAppearanceUITests` (four tests: dark, Arabic, German, largest text) audits Ask Moneta, transaction details with a
suggestion, and Settings in the same way. Its exceptions are listed in the file. It does not audit an answer, an
error message or the filter sheet.
