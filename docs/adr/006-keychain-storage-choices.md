# 006 — Store the session in one Keychain item that is readable after first unlock and never leaves the device

Date: 2026-12-21
Status: Accepted

## Context
The app must keep a login between launches, so it stores an access token and a refresh token. A token must never be in `UserDefaults`. The Keychain has several choices that each change who can read the item and when:

- When the item is readable. Read from the SDK header (`SecItem.h`, iPhoneOS 27.2): `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` means "only once the device has been unlocked after a restart", is "recommended for items that need to be accessible by background applications", and the item "will never migrate to a new device". `WhenUnlockedThisDeviceOnly` is readable only while the device is unlocked.
- On iOS, `kSecAttrAccessible` applies by itself. On macOS the header says it applies only when `kSecUseDataProtectionKeychain` is set. This matters because `Core` also builds for macOS, so `swift test` on the Mac would otherwise use the login keychain.
- Module 6 (sync) will need to refresh the token while the screen is locked. Module 2's silent refresh runs every 2 minutes.

## Decision
- A small wrapper lives in `Core` behind `protocol KeychainStoring` (`data(for:)`, `set(_:for:)`, `remove(_:)`) with a `SystemKeychain` implementation and a typed `KeychainError`. A protocol is justified here because the Keychain is a boundary we do not own and tests need a fake.
- Item class `kSecClassGenericPassword`, with a `service` passed in by the app (`com.moneta.app.session`).
- Accessibility `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. Not synchronizable, so it never goes to iCloud Keychain. `kSecUseDataProtectionKeychain: true` so macOS behaves like iOS.
- **One item for the whole session**: a versioned JSON blob `{"v":1, access, refresh}` under one key. A write is one `SecItemUpdate` call with `SecItemAdd` as the fallback when the item is missing. It is never delete-then-add, so there is no moment with no session and no half-written pair.
- The token type prints as `<redacted>` in any description, so a stray log line cannot leak it.
- The app-lock on/off flag is also stored in the Keychain (same wrapper, own key). It is not in backups, and it is harder to flip with a plist edit than a `UserDefaults` value. See ADR 007.

## Alternatives considered
- **Protect the tokens with `SecAccessControl` and biometrics (`.biometryCurrentSet`).** Rejected: every read would show a Face ID prompt, including the silent refresh every 2 minutes. That is unusable, and it would not work from a background task.
- **`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.** Rejected: it is stricter, but sync in module 6 cannot refresh the token while the device is locked. The extra protection only matters for an attacker who has the device after first unlock but while it is locked, which the device passcode already guards.
- **Two items (access, refresh).** Rejected: a crash or error between the two writes leaves a new access token with an old refresh token, and with rotation that ends the session. One item makes the pair atomic.
- **`UserDefaults`, a file, or SwiftData.** Rejected: not encrypted at the level of the Keychain and included in backups. Not acceptable for a token.
- **A third-party wrapper (KeychainAccess and similar).** Rejected: a dependency, and a supply-chain review, for about 100 lines we can test directly.

## Consequences
- Easier: one place knows how secrets are stored; tests use a fake; the macOS and iOS behaviour match.
- Harder: `SecItem` calls are synchronous and block, so they must not run on the main actor. They run inside `TokenStore` (an actor), off the main thread.
- iOS keeps Keychain items when the app is deleted, so a reinstall used to sign in the last person. Since 2026-12-25 the first start of an install removes them (see below).
- Honest limit: the app lock (ADR 007) is a UI privacy gate, not encryption of the tokens. Someone who can read the unlocked device's app data is not stopped by it.
- Verified on 2026-12-21 (iOS 27.2 simulator): hostless package tests fail on every Keychain call with `errSecMissingEntitlement` (-34018), so the real Keychain tests run in the hosted `MonetaTests` target, where they pass. Package tests on the Mac exercise only the in-memory fake. Both run one shared contract (`KeychainContract`), so the fake cannot drift from the real thing.

## Changed after review (2026-12-25): deleting the app ends the session
Someone who deletes a bank app expects to be signed out, and the next owner of the phone must not find the last one's money. It matters more since the name and the email address are saved here too (ADR 035).

- `FreshInstall` runs before anything reads the Keychain. If the app's own folder is missing, this install was never used: it removes every item of this service, and then makes the folder. If the Keychain cannot be read yet, the folder is not made and the next start tries again.
- **A "has launched" flag in `UserDefaults`.** Rejected, although it is the usual way: before the first unlock after a restart the defaults cannot be read and the flag looks as if it was never set. A background start at that moment would sign the person out. A folder can be seen while the phone is still locked.
- The versions before this one made the same folder at the first sign-in, so an update signs nobody out.

## Interview answer (60 seconds)
Tokens go in the Keychain, never in `UserDefaults`. I store the pair as one item so a write is atomic, because with rotating refresh tokens a half-written pair ends the session. I chose "after first unlock, this device only": the item is not synced or backed up to another device, and sync can still refresh the token while the phone is locked. I did not put Face ID on the token itself because it would prompt on every silent refresh, so the biometric lock is a separate app-level gate and I say clearly that it is not encryption. iOS keeps the item when the app is deleted, so the first start of a new install removes it before anything reads it.
