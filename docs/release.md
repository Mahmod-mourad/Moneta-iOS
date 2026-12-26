# Release

Moneta 1.0.0 is a source release on GitHub (tag `v1.0.0`). There is no installable build, no TestFlight
build and no App Store listing, because the project has no paid Apple Developer Program membership.
This page says what exists, what is missing, and what to do once the missing pieces exist.

## What is ready

- **Newer than the release.** `main` has more than the tag: everything under "Unreleased" in the
  [changelog](../CHANGELOG.md). It still reports 1.0.0 (build 1) until the next release raises the number.
- **Version.** `MARKETING_VERSION` (1.0.0) and `CURRENT_PROJECT_VERSION` (1) in `project.yml` are the only
  place the version is set. `Info.plist` reads both, so the app reports 1.0.0 (build 1).
- **Icon.** `Moneta/Resources/Assets.xcassets/AppIcon.appiconset`, a 1024 px PNG with no alpha channel.
  It is drawn by `scripts/make-icon.swift` from plain shapes, so it can be rebuilt and changed.
- **Launch screen.** A solid color (`LaunchBackground`), the same dark blue as the icon.
- **Privacy manifest.** `Moneta/Resources/PrivacyInfo.xcprivacy`: no tracking, no tracking domains, and one
  required-reason API, UserDefaults with reason `CA92.1` (the app reads and writes only its own settings,
  such as the language).
- **Unsigned Release build.** `fastlane ios build` compiles the Release configuration for the simulator with signing
  off (`skip_archive`). It proves Release compiles. An unsigned `xcodebuild archive` worked once earlier in the module
  but is not part of any lane. Neither can be installed on a device or uploaded.

## What is missing

| Missing | Why it matters |
| --- | --- |
| Paid Apple Developer Program membership | Needed for a distribution certificate, TestFlight and the App Store. |
| App Store Connect app record | Holds the bundle ID, metadata, screenshots and the privacy answers. |
| A real HTTPS server | Release points at `https://api.moneta.invalid`, which never resolves. The mock bank only runs on a Mac. |
| Privacy answers in App Store Connect | Must match the manifest and the real server's behavior. |

`NSAllowsLocalNetworking` in `project.yml` lets Debug talk to the mock over plain HTTP. A build step removes it
from Release builds (and fails the build if it is still there). That was checked on the unsigned Release
simulator build only. A signed device archive has not been built, so check its Info.plist the first time you make one.

## Steps once an account and a server exist

1. Pay for the membership and create an App Store Connect record for `com.moneta.app`. Register
   `com.moneta.app.widgets` and the App Group `group.com.moneta.app` too. Remote push also needs its own entitlement,
   which the project does not have.
2. Point `MONETA_API_BASE_URL` for Release at the real HTTPS server.
3. Raise `CURRENT_PROJECT_VERSION` for every upload (and `MARKETING_VERSION` for a new release).
4. Archive with a distribution certificate, upload, and test through TestFlight.
5. Fill in the privacy answers, add screenshots, submit for review.

## Running it on your own iPhone without a paid account

A free Apple ID gives a Personal Team. Xcode can sign the app for your own device with it. The build expires
after 7 days and has to be installed again. Face ID, the Keychain and the lock screen can then be checked on
real hardware. This is not a way to share the app with anyone else.
