# Toolchain

Checked on 2026-12-20 on the development Mac.

## Versions (verified on this machine)

| Item | Version | How checked |
|------|---------|-------------|
| Xcode | 27.2 (build 27B52) | `xcodebuild -version` |
| Swift | 6.4.2 (swiftlang-6.4.2.1.9) | `swift --version` |
| iOS SDK | 27.2 | `xcrun --show-sdk-version --sdk iphoneos` |
| Simulator runtimes | iOS 27.0, iOS 27.2 | `xcrun simctl list runtimes` |
| XcodeGen | 2.49.1 | `xcodegen --version` |
| SwiftLint | 0.65.1 | `swiftlint --version` |
| SwiftFormat | 0.64.8 | `swiftformat --version` |
| xcbeautify | 3.2.1 | `xcbeautify --version` |

Deployment target for the app is iOS 26.0 (latest major minus one). Only iOS 27 simulator
runtimes are installed, so the app is tested on iOS 27 only. Behavior on a real iOS 26
device is **unverified**.

## What the release notes say

Sources: Apple's Xcode 27.2 and 27.1 release notes (developer.apple.com, read 2026-12-20).

- Xcode 27.2 ships Swift 6.4 and the 27.2 SDKs. It needs macOS Tahoe 26.6 or later.
- Xcode 27.2 adds an opt-in JSON project format (`.xcproj`). We do not use it. XcodeGen
  generates a normal `.xcodeproj` from `project.yml`.
- Simulator: cloning a device running runtime 27.2 can fail because of file permissions
  (known issue). We do not clone simulators.
- Simulator: first launch after install can take several minutes (27.1 known issue).
- XCTest UI automation: a `.rotateDigitalCrown` fix. Not relevant to an iPhone app.
- Previews: files with CRLF line endings failed in previews. Fixed in 27.2.
- Known issue: Mac Catalyst fails with iOS 27.1 APIs. Not relevant, the app is iPhone only.

The two pages contain **no** items about Swift concurrency, SwiftUI, SwiftData or Swift
Testing.

## Things that matter for this project

Concurrency, SwiftUI, SwiftData and testing: nothing verified in the release notes.
From secondary sources only (unverified against Apple's own notes):

- Swift 6.4 lets `defer` bodies contain async calls (SE-0493) and adds a `@diagnose`
  attribute. Unverified, we do not rely on either.
- Swift Testing and XCTest interoperate better in Swift 6.4 (XCTest assertion failures
  show up as Swift Testing issues). Unverified.
- Xcode 27 has a Swift Concurrency instrument. Unverified, check in the module that needs it.

Rule for later modules: verify any new SwiftUI, SwiftData or concurrency API against the
installed SDK before using it. Do not trust memory or older skills.

## Simulator

- Simulator used: iPhone 18 Pro, iOS 27.2 runtime (`xcrun simctl list devices available`).
- Xcode 27.2 and 27.3 have no standalone `Simulator.app` on this machine (`open -a Simulator` fails). The simulator window is the Device Hub app that Xcode opens when you press Run.
- Xcode 27.3 (build 27C47) was installed on 2026-12-22. The tests were rerun on it and pass. Opening the project in it rewrote three string catalogs (`*.xcstrings`: formatting, plus new `CFBundleName` and `CFBundleDisplayName` entries); that rewrite was discarded and building with `xcodebuild` does not repeat it.
  `DeviceHub.app` lives in `Xcode.app/Contents/Applications/`. This matches the Device Hub
  note in the ios-simulator skill. `xcrun simctl` still works for boot, install, launch and screenshots.

## Commands that work

```bash
xcodegen generate
DEST='platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2'
xcodebuild -project Moneta.xcodeproj -scheme Moneta -destination "$DEST" build

# App unit tests and UI tests (the UI tests use the built-in stand-in server)
xcodebuild test -project Moneta.xcodeproj -scheme Moneta -destination "$DEST"

# Packages
(cd Packages/Core && swift test)
(cd Packages/MonetaNetworking && swift test)
(cd Packages/Features/Auth && xcodebuild test -scheme Auth -destination "$DEST")
(cd Packages/Features/Settings && xcodebuild test -scheme Settings -destination "$DEST")
(cd Packages/DesignSystem && xcodebuild test -scheme DesignSystem -destination "$DEST")
```

### Against the real mock API

Start `Moneta-Mock-API` with `npm start`. Run one scenario at a time, each after
`xcrun simctl uninstall booted com.moneta.app`. The first start of a new install removes the saved session.
The offline scenario needs `testSignInOnly` first and then the mock stopped.

```bash
TEST_RUNNER_MOCK_API=1 xcodebuild test -project Moneta.xcodeproj -scheme Moneta -destination "$DEST" \
  -only-testing:MonetaUITests/MockAPIFlowTests/testSignInAndRestoreAfterRelaunch
```

### Face ID in the simulator

There is no `Simulator.app` menu here. Enrol with:

```bash
xcrun simctl spawn booted notifyutil -s com.apple.BiometricKit.enrollmentChanged 1
xcrun simctl spawn booted notifyutil -p com.apple.BiometricKit.enrollmentChanged
```

A face is shown with `notifyutil -p com.apple.BiometricKit_Sim.pearl.match` (or `nomatch`).

## Findings about the Keychain and dates

- A hostless package test cannot use the real Keychain (`errSecMissingEntitlement`, -34018). Those tests live in `MonetaTests`.
- On iOS 27.2 every ISO 8601 parser accepts fractional seconds, and `Date.ISO8601FormatStyle` accepts impossible dates such as 2023-02-30.
