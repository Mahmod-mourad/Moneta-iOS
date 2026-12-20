# 003 — Switch language inside the app with the SwiftUI environment

Date: 2026-12-21
Status: Accepted

## Context
The app ships in English and Arabic (right to left), and German later. Apple's supported path is the per-app language in the system Settings app, and it needs a restart of the app. For a demo and for people who read Arabic on an English device, a switch inside the app that applies at once is much better.

## Decision
`SettingsModule` stores the choice (System, English, العربية) and exposes a `locale` and a `layoutDirection`. `RootTabView` applies both with `.environment(...)`. It does **not** force a rebuild with `.id`: a first version did, and it wiped local `@State` (text typed in a field was lost on every switch). Strings are looked up with `Text("key")` in the app and `Text("key", bundle: .module)` in packages, which honour the environment locale. Components take `Text` (not `String`) so the caller's bundle and the chosen locale are kept.

The one exception is the navigation bar title. It is UIKit-owned and kept its old language when the locale changed (seen on screen). So titles are resolved as a `String` from the chosen language's `.lproj` (`Bundle.localizedBundle(for:)`), and a unit test covers it. `String(localized:locale:)` was tried and rejected: the locale only affects formatting, not which translation is picked.

Known limits, shown to the person in Settings: system text (keyboard, alerts, share sheet) keeps the device language. Anything that calls `String(localized:)` or `Locale.current` directly ignores the switch, so the code uses the environment locale or the explicit bundle instead. VoiceOver pronunciation of the language names ("English", "العربية") follows the UI voice; SwiftUI has no verified API to tag a language, so this is left open.

## Alternatives considered
- **Per-app language in system Settings only.** Rejected for the main path: needs a restart and a trip to another app. Kept as the fallback for system text.
- **Writing `AppleLanguages` to `UserDefaults` and restarting.** Rejected: an undocumented mechanism, and it only applies after a relaunch.
- **Swizzling `Bundle.main`.** Rejected: fragile across OS releases and hard to test.

## Consequences
- Easier: instant switch with form state kept; the same code path runs in tests (a UI test taps Arabic and checks the tab bar without a restart).
- Harder: every new string must go through `Text`/`bundle:`; a stray `String(localized:)` silently breaks the switch. Any new UIKit-owned text (alerts, toolbar titles) needs the explicit-bundle route.
- Not verified: behaviour on a real iOS 26 device (only iOS 27 runtimes are installed here), and a device language other than English or Arabic.

## Interview answer (60 seconds)
I drive the locale and layout direction from the SwiftUI environment, so the whole tree re-renders without a restart. The trade-off is that system-owned text still follows the device language, and I say so in the UI. I rejected swizzling the bundle because it breaks across OS versions.
