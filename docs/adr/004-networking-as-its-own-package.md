# 004 — Put the HTTP client in its own package with no dependencies

Date: 2026-12-21
Status: Accepted

## Context
Module 2 adds an HTTP client, retry, token refresh and logging. Every feature from module 3 on (accounts, transactions, transfers, sync) will call the server through it. Two things made the home of this code a real decision:

- It has no business meaning. It knows about requests, status codes and tokens, not about accounts or money.
- The architecture check (`check-architecture.sh`) already treats a package named `MonetaNetworking` as its own kind. Like `Core` and `DesignSystem`, it may never depend on a feature. On top of that it may not import SwiftUI, UIKit or SwiftData. `Core` gets no such import rule, so putting the client there would drop that check, and every package that links `Core` would also link URLSession and token code.

The module prompt says the package "depends only on `Core`". Reading `Core` as it exists today (`AppError`, `AppLogger`, `Money`, date formatting), the networking package needs none of it to do its job.

## Decision
- `Packages/MonetaNetworking` is its own Swift Package, with **no package dependencies, not even `Core`**. It is built like a small SDK: a small public API (`APIClient`, `Endpoint`, `APIError`, `HTTPTransport`, `TokenStore`, `RetryPolicy` and a few value types), a doc comment on every public type, and no import of app or feature types.
- It has its own `APIError`. It does not use `AppError`. Each consumer maps `APIError` to `AppError` in its own Data layer (Auth does this in `APIErrorMapping.swift`).
- The interceptors (retry, auth header, logging) are `internal`. They are an implementation detail of one chain with a fixed order, not an extension point.
- The Keychain wrapper is not part of this package. It lives in `Core`, because storing a secret is not an HTTP concern. The package only sees a small `TokenPersistence` protocol that Auth implements with the Keychain.
- The client and the token store live as long as the `AuthModule`, which `AppEnvironment` creates once. This settles the object-lifetime question that ADR 002 left open for module 2.
- Only the Auth feature builds the client in module 2. Later features receive an authenticated client through Auth's facade, so they never import `MonetaNetworking` to construct one.

## Alternatives considered
- **Keep the client in `Core`.** Rejected: `Core` is linked by `DesignSystem` and every feature, so URLSession and token concepts would reach packages that must never talk to a server. The "no UI, no persistence" import check applies to `MonetaNetworking` by package name, so it would no longer cover this code. It also could not be documented or reused as one unit; module 5 turns its doc comments into DocC.
- **Put it inside the Auth feature.** Rejected: Accounts and Transactions would depend on the Auth feature just to make an HTTP call, which breaks "features talk through facades, never through each other's internals".
- **Depend on `Core` as the prompt says.** Rejected for now: it would pull `AppError` into the SDK and make the package unusable without `Core`. Nothing in `Core` is needed. If a real need appears (for example shared logging), adding the dependency is a one-line change.
- **Alamofire or Moya.** Rejected: a dependency for a thin layer on top of `URLSession` with `async/await`. The retry and refresh behaviour needs to be exact and tested, and it is easier to prove it when we own it. This is also the part of the app a reviewer reads to judge native iOS skill.

## Consequences
- Easier: networking is tested and documented alone. The package-level rule "no UI, no persistence" is enforced by the existing script. A reused or published SDK would need no extraction.
- Harder: one more package and manifest. Auth carries a mapping from `APIError` to `AppError`, and module 3 will need the same mapping. Extract it to a shared place on the third use (rule of three), not before.
- Deviates from the prompt's wording ("depends only on `Core`"). Recorded in `PROGRESS.md` decision log.
- Not resolved: how later features obtain the authenticated client. Module 3 adds one accessor on the Auth facade and decides there.

## Interview answer (60 seconds)
I put networking in its own package because it has no business meaning and every feature needs it. In `Core` it would have leaked URLSession into the Design System, and inside Auth every feature would depend on Auth. I kept it free of dependencies, even on `Core`, so it behaves like an SDK: small public API, own error type, mapped to the app's errors at the edge. I wrote it myself instead of using Alamofire because the retry and token-refresh rules had to be exact and testable. The cost is one more package and one mapping per consumer.
