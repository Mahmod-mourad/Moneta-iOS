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

Measured on 2026-12-24, iPhone 18 Pro simulator on iOS 27.2, Xcode 27.3, Debug build, line coverage. This run was in a
temporary folder, where `xccov` showed no source files, so the numbers were read with `llvm-cov` from the same coverage data.
The two tools count lines in slightly different ways, so do not compare a small change with an older table.

| Package | all | logic | unit tests |
|---|---|---|---|
| Core | 70.2% | 70.2% | 48 |
| DesignSystem | 49.1% | 49.1% | 21 |
| MonetaNetworking | 98.0% | 98.0% | 147 |
| NetworkingBridge | 100.0% | 100.0% | 4 |
| Observability | 92.2% | 92.2% | 15 |
| Sync | 95.5% | 95.5% | 19 |
| Auth | 45.2% | 75.2% | 202 |
| Accounts | 53.6% | 97.1% | 30 |
| Transactions | 44.4% | 96.8% | 101 |
| Transfers | 51.6% | 98.2% | 93 |
| Settings | 16.4% | 100.0% | 9 |
| Insights | 47.7% | 87.5% | 83 (78 when the coverage was measured) |
| Privacy | 56.6% | 93.9% | 18 |

Together 790. Four of them are measurements that are skipped unless asked for: three in Insights (`TEST_RUNNER_MODEL_EVAL=1`,
`TEST_RUNNER_MODEL_PERF=1`) and one in Transactions (`TEST_RUNNER_HISTORY_PERF=1`). The rest passed.

Not measured: the `Moneta` app target (composition root, 39 unit tests) and the UI test run.

### What the low numbers are

- **Core 70.2%**: `SystemKeychain` (53 lines) and `Connectivity` (17 lines) have no tests inside the package. `SystemKeychain` is tested in the app target (`MonetaTests/SystemKeychainTests`) against the real Keychain, so this number understates it. `Connectivity` wraps the system network monitor and has no test; the UI tests use a stand-in for it.
- **DesignSystem 49.1%**: tokens and components are mostly views. 7 snapshot tests (7 components x 4 variants = 28 pictures,
  ADR 017) check what the components look like. `DSTextField`, `ProgressView` and loading states are not in the snapshots because
  `ImageRenderer` cannot draw them. The row that stacks at large text sizes and the sheet cover are only seen in UI tests.
- **Auth logic 75.2%**: the gap is `LocalAuthenticationAuthenticator` (17 lines, the real `LAContext` call), and `UITestingTransport` and `UITestingDevice` (112 lines of debug-only stand-ins). The real Face ID prompt cannot run in a unit test. Its result mapping is tested.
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

- Landscape is covered only on the lock screen. Dark mode is covered by the component snapshots and, for Ask Moneta, a suggestion and Settings, by `InsightsAppearanceUITests`; other screens were not checked in it. The largest text size is covered by the accessibility audit and by the snapshots.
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
bash scripts/check-size.sh --all           # 250 lines per file (Swift)
bash scripts/check-architecture.sh --all   # layers, money rules, no feature imports another feature
bundle exec fastlane ios test              # app unit tests
bundle exec fastlane ios packages          # every package on the simulator
bundle exec fastlane ios build             # Release build, unsigned
```

Fastlane needs Ruby 3.4 (`brew install ruby`, then put it first on `PATH`) and `bundle install`. The system
Ruby 2.6 is too old. The first version of `check-size.sh` only looked at `.cs` files, so a clean run proved
nothing about Swift. It now defaults to Swift, and a 300-line file was checked to fail it.

The last full run of every package is the table under "Coverage, measured": 790 tests on 2026-12-24. The coverage of Sync, Transactions, Accounts, Observability,
MonetaNetworking and Privacy is from the same day; the other rows are from earlier runs. `scripts/coverage.sh` shows no numbers when the repository is under `/tmp`. Insights is at 87.5% because no
unit test calls Apple's real model.

`SyncUITests` (seven tests: waiting, sent, changed in two places, refused, and the conflict screen in Arabic, German and with the largest
text, with an audit) and `MockAPISyncTests` (one test, needs a mock that was just started) are run by name, not by a lane.
`ObservabilityUITests` (two tests: flags turn features off, and a transfer leaves only a count) is run by name, not by a lane.
`InsightsStatesUITests` shows every message of the Insights screens with a stand-in model that only debug builds have.

For v1.0.0, `fastlane ios packages` (2026-12-22): Core 45, DesignSystem 19, MonetaNetworking 146,
NetworkingBridge 4, Auth 185, Accounts 24, Transactions 44, Transfers 89, Settings 8. That is 564, all passing.
The `ui` lane runs the journey and the transfer tests (21), all passing. The accessibility audit
(`AccessibilityAuditUITests`, three tests) and the lock-screen tests are run by name, not by a lane.

## What the accessibility audit does not check

`AccessibilityAuditUITests` runs Apple's audit on seven screens (Home, Transactions, the transfer form, review, result, Settings
and Privacy) in five runs: English, Arabic and German, and English and German at the largest text size. Some findings are suppressed
because they came from the system (the translucent bars, the search bar, one unnamed item on the result screen),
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
