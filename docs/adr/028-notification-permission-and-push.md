# ADR 028: When to ask for notifications, and what is ready for push

Date: 2026-12-24. Status: accepted.

## Context

iOS shows the question about notifications once. After "Don't Allow" only the Settings app can change it. An app that asks at launch asks
before the person knows what for.

## Decision

- **The app asks only after a tap on "Turn on alerts"**, on a card that appears next to the budgets, also before there is one. The card says what
  they get.
- **After a no, the card says that alerts are off and opens the app's page in Settings.** Budgets work the same without alerts. When the
  person comes back, the state is read again.
- **Without permission nothing is remembered as given**, so what is true at that moment is told once permission is there.
- **A tap opens `moneta://budgets/<Category>`.** The same links work from other apps, so they are checked strictly: only known
  categories, nothing else in the address, and a link only opens a screen. Behind the sign-in or the lock it waits.
- **Push from a server is ready on the client only.** The app registers, and a push with a `link` opens it. That
  was tried with `docs/push/budget.apns` and `xcrun simctl push`. The device token goes nowhere, because the mock sends no pushes.
- **A push of the bank about a transfer opens that transfer** (added 2026-12-31): `moneta://transfers/<id>`, the link that the
  backend sends when a transfer ends. The app takes nothing from the push but the id, and asks the bank with the person's own
  session. A transfer of somebody else is "not found". The screen can only look, and it sits above the form, so nothing that
  was typed is lost.
- **A silent push should start a sync. That is written, not proven.** `simctl` refuses a payload that has only `content-available`
  (UNErrorDomain 1401). With a visible text added, the push arrived but no request reached the mock. The sync that it calls is the same
  one as in the background refresh.

## Rejected

- **Asking at launch or after sign-in.** More people say no, and no is final.
- **Provisional permission** (quiet delivery without a question). An alert about money that is only in the list is easily missed, and the
  person never chose it.
- **Putting the budget into the push.** A push passes through Apple. It says only that something changed.
- **A signed APNs key in the mock.** Without the paid account it could not be tested, and an untested key path is worse than none.

## Consequences

- Real remote push is a known limitation until there is a paid account, and so is the check of the silent one.
- The app asks iOS for a device token at each launch. Without the entitlement that fails, which is logged and has no effect.
