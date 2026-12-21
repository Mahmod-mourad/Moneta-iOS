# 012 — The IBAN checksum is written in Objective-C

Date: 2026-12-21
Status: Accepted

## Context
Module 4 needs to check an IBAN before a transfer. Swift can do this in about 30 lines. Many banking codebases still mix Objective-C and Swift, and this app wants one small, honest proof that the two can work together.

## Decision
- A `CoreObjC` target inside the `Core` package with one class, `MNTIBANValidator`: shape, length 15 to 34, then mod-97. Nullability annotations and `NS_SWIFT_NAME` on everything Swift sees.
- `Core` imports it with `internal import` and exposes a Swift type, `IBAN`, with typed throws. No other module can reach the Objective-C class.
- The architecture check covers `.h` and `.m` files, because SwiftLint and the Swift scans do not see them.

## Alternatives considered
- **Pure Swift.** The better choice on engineering grounds alone: one language, one toolchain, no header. Rejected only because the goal here is to prove interop.

## Consequences
- Easier: there is real code to talk about for interop (header, nullability, Swift names, SwiftPM C-family target).
- Harder: two languages in `Core`; SwiftLint does not lint the Objective-C file.
- Limits: it does not check per-country lengths or whether the account exists. This is one small class, not broad Objective-C experience.

## Interview answer (60 seconds)
I would write this in Swift on a normal project. I wrote it in Objective-C to show how I expose it cleanly: annotated header, a Swift-friendly name, and a Swift wrapper so the rest of the app never sees it. The number is too long for an integer, so the remainder is carried in small steps.
