# ADR 018: On-device model for English, rules for Arabic

Date: 2026-12-23. Status: accepted.

## Context

Module 12 turns a spending question into a structured query and suggests a category. Checked on
2026-12-23 with Xcode 27.3 (iOS 27.3 SDK), on macOS 27.2.1 and the iOS 27.2 simulator:

- `SystemLanguageModel.default.availability` is `available` on both.
- `supportedLanguages` does not contain Arabic, and `supportsLocale(ar_EG)` is `false`.
- Unavailable reasons in the SDK: `deviceNotEligible`, `appleIntelligenceNotEnabled`, `modelNotReady`.
- Structured output with `@Generable` works in the simulator. The very first request failed once with a
  `SensitiveContentAnalysisML` asset error and did not fail again in 12 later requests.
- Those 12 requests (6 questions, twice; half in Arabic) all gave the expected category and period,
  about 1 to 5 seconds each. This is a smoke test, not an accuracy figure.

Not verified: a real device, memory and energy cost, context limits in practice, iOS 26.

## Decision

The model is used only for languages it reports as supported. Arabic questions, and any question when the
model is unavailable or fails, go to a deterministic on-device rules parser. Both produce the same
`SpendingQuery`, which is validated and then run by `Decimal` code. The model never produces a number.

## Rejected

- **Send Arabic to the model anyway.** It worked in the smoke test, but Apple does not list the language,
  so it could change with any OS update and we could not say it is supported.
- **Send Arabic to the server provider.** That would make Arabic depend on data leaving the device, which
  is opt-in and off by default.

## Consequences

Arabic understands fewer ways of asking than English. The screen shows the interpreted filters, so a wrong
reading is visible. The README must say this.
