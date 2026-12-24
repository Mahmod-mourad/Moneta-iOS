# 007 — Keep the biometric app lock inside the Auth feature, with a passcode fallback

Date: 2026-12-21
Status: Accepted

## Context
The module needs a lock that appears when the app has been in the background too long, opens with Face ID or Touch ID, falls back to the passcode, and can be switched on in Settings. Several things pull in different directions:

- The lock only makes sense for a signed-in user, so it depends on the session state.
- Settings is its own feature. Features may only talk to each other through facades (ADR 001).
- Read from `LAContext.h` (iPhoneOS 27.2 SDK): `LAPolicyDeviceOwnerAuthentication` (iOS 9+) uses biometrics and lets the user enter the device passcode; `LAPolicyDeviceOwnerAuthenticationWithBiometrics` does not offer a passcode, and biometrics lock after 5 failed attempts.
- `scenePhase` also becomes `.inactive` while the Face ID sheet or Control Center is showing, not only when the app really leaves the screen.

## Decision
- The lock lives in the Auth package. `SessionGateView` already switches on the session state, so it also owns the lock overlay and reads `scenePhase`. The app target only calls `auth.makeGate { RootTabView(...) }` and never forwards scene changes.
- Use `LAPolicyDeviceOwnerAuthentication`, so a failed or unavailable biometric still has the passcode. If the device has no passcode, the toggle is disabled with an explanation.
- **Lock only on `.background`.** `.inactive` never locks (it fires during the Face ID sheet and would cause a re-lock loop). The time spent in the background is measured with `ContinuousClock`, which is monotonic, so changing the device clock cannot skip the lock. The pure rule is `AppLockPolicy.shouldLock(enabled:elapsedInBackground:)` with a fixed timeout of 30 seconds, and a cold launch with a session starts locked.
- Show a privacy cover on `.inactive` and `.background` for any signed-in user, whether or not the lock is on, so the app-switcher snapshot never shows balances. The lock is off by default, and hiding the snapshot costs the person nothing.
- A fresh `LAContext` is created for every call, inside a nonisolated async function. `LAContext` is not `Sendable`, and reusing one across attempts gives stale results.
- Settings gets a generic `@ViewBuilder` slot (`SettingsModule.makeView(accountSection:)`). The app fills it with `auth.makeAccountSection()`, which holds the toggle and "Log out". Settings never imports Auth.
- The lock is enforced only when the device can check its owner. With no passcode nothing could unlock the app and nothing protects the phone either, so the app does not lock and an unlock attempt succeeds. If the lock setting cannot be read from the Keychain, the app assumes the lock is on: an error inside a security check must not open the app (fail closed).
- Turning the lock **off** asks for no check, because the person is already inside the app. Turning it **on** requires one successful check first, so a user cannot switch on a lock they cannot open. The flag is stored in the Keychain (ADR 006).

## Alternatives considered
- **A separate `Features/AppLock` package.** Rejected: it needs the session state, so the app root would have to combine two state machines (session and lock), which is business logic in the composition root. Auth's gate already switches on the state in one place.
- **Settings owns the "lock enabled" flag.** Rejected: the rule "enable only after a successful check, and only when a passcode exists" would be split across two features. Settings would also have to know about LocalAuthentication.
- **`LAPolicyDeviceOwnerAuthenticationWithBiometrics` only.** Rejected: no passcode path, so a worn-out sensor or a biometric lockout leaves the user stuck outside their own app.
- **Lock on `.inactive`.** Rejected: re-locks while the Face ID sheet is on screen. It would also lock on every notification pull-down.
- **Wall-clock time (`Date`).** Rejected: moving the device clock backward keeps the app unlocked forever.
- **User-selectable timeout (Immediately, 1 min, 5 min).** Rejected for now: it is not in the module's scope and adds a setting, a picker and more states to test. The fixed value is one constant to change later.

## Consequences
- Easier: login, restore, expiry, lock and the privacy cover are one deep module behind one call. The app never sees tokens or session states. The lock rule is a pure function with boundary tests (29 s no lock, 30 s lock).
- Harder: Auth grows. Keep `SessionGateView` and the lock view model small, and split at a seam before a file passes 250 lines.
- Manual check in module 2: to see the lock, leave the app in the background for more than 30 seconds.
- Honest limit: this is a privacy gate on the screen, not encryption of data. The tokens stay readable by the app after first unlock (ADR 006).
- Verified on the iOS 27.2 simulator: Face ID can be enrolled and matched with the `com.apple.BiometricKit` Darwin notifications (`MockAPIFlowTests.testAppLockWithFaceID`). Lock after 31 s in the background, a rejected face staying locked, unlock with a matching face, and a locked cold launch all behaved as described. The app-switcher snapshot showed only the cover. Not tried on a real device or on iOS 26, and the passcode fallback screen itself was not driven.
- While locked, the gate shows the lock screen instead of the app, not on top of it, so VoiceOver cannot read balances underneath and an open sheet goes away with the app. It still slides out for a moment while the lock screen is there, so with the app lock on a sheet
  keeps its cover for 0.7 seconds after the app comes back. The UI test only shows that the sheet is gone, not that moment. Navigation state survives because the router owns it; transient view state such as scroll position is lost.
- The lock screen also offers Log out, so someone whose check cannot run (biometrics unavailable) is not stuck: the lock setting survives a reinstall in the Keychain. Logging out needs no check, because getting back in needs the password.
- Not resolved: the Face ID prompt text follows the device language, not the in-app language (it is system UI; see ADR 003's limits).

## Interview answer (60 seconds)
I built the app lock inside the Auth feature because the lock only exists for a signed-in session, and the gate that already switches on the session is the natural place for it. I use device-owner authentication so there is always a passcode fallback, I lock only when the app really goes to the background, and I time it with a monotonic clock so changing the phone's clock does not help. Settings stays independent: it exposes a slot and the app puts Auth's toggle in it. I'm explicit that this protects the screen, not the stored tokens.
