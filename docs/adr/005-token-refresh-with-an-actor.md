# 005 — Refresh the access token through one actor that shares a single refresh

Date: 2026-12-21
Status: Accepted

## Context
The access token lives 2 minutes (set in the mock API on purpose, so refresh happens often). A screen can fire many requests at once, for example accounts and profile on launch. When the token has expired, all of them get a 401 at the same moment.

The mock API (and the standards in `security.md`) use rotating refresh tokens with reuse detection: each refresh token works once, and presenting a used one ends the whole session. This was built and tested in the mock (`test/auth.test.ts`, "reusing a rotated refresh token fails and revokes the whole family"). So if ten failing requests each called refresh, the first would succeed and the other nine would present a used token and log the user out. A naive refresh-on-401 is not just wasteful here, it is a bug that looks like random logouts.

## Decision
One `actor TokenStore` owns the token pair and the only refresh in flight.

- `refreshedAccessToken(replacing stale: String)` is the single entry point. It does three checks in order:
  1. If the stored access token is no longer `stale`, someone already refreshed: return the current one. This also covers a 401 that arrives after the refresh finished, so it never starts a second refresh.
  2. If a refresh task is in flight, await it and share its result.
  3. Otherwise start one refresh task, store the handle before the first `await`, and clear it when done.
- The refresh runs in an **unstructured `Task`**, so one caller being cancelled cannot cancel the work the others are waiting for. A cancelled waiter checks `Task.checkCancellation()` after the refresh resolves and throws `CancellationError`; the others still succeed.
- A request that gets a 401 refreshes and **replays once**. If the replay also returns 401 the result is `.sessionExpired`: tokens are cleared and no further refresh is tried. There is no loop.
- If the refresh itself is rejected by the server (401, 400, 403) the session is over: tokens are cleared from memory and the Keychain, a `.expired` event is emitted, and every waiting request fails with `.sessionExpired`. The app returns to the login screen.
- If the refresh fails because of the network (offline, timeout, 5xx) the session is **kept**. Waiting requests get that error and the next 401 tries again. Bad Wi-Fi must not sign the user out.
- No state read before an `await` is trusted after it (actor re-entrancy). The check in step 1 is what makes the count exactly one.
- The 10-requests-fail-at-once case is a test: ten parallel requests, a refresher that counts its calls and is held until all ten 401s are delivered, then assert one refresh and ten successful replays.

## Alternatives considered
- **A lock, semaphore or serial `DispatchQueue` around refresh.** Rejected: it blocks threads, is not cancellation-aware, and fights Swift 6 strict concurrency, which is on in this project. The actor gives the same mutual exclusion with `await` instead of blocking.
- **Each failing request refreshes on its own.** Rejected: N refresh calls, and with rotation the second one already uses a used token, so the server ends the session.
- **Refresh before expiry from a timer or by reading the expiry.** Rejected: the tokens are opaque, so the client cannot read their expiry; a timer drifts and does not survive the app being suspended; and a 401 path would still be needed for the cases it misses. One code path is easier to prove than two.
- **A shared Combine publisher or an `AsyncStream` for the refresh result.** Rejected: one more concurrency model to carry a single value, with more ways to leak a subscriber, when a shared `Task` already does it.

## Consequences
- Easier: the guarantee "at most one refresh" is a property of one small type and one test, not of every call site. Cancellation and failure behaviour is written down and tested.
- Harder: actor re-entrancy has to be respected on every edit. The stale-token check is subtle, and anyone who removes it re-introduces the double refresh.
- Accepted behaviour: if the server rotates the token but the response is lost (a timeout after the server already acted), the next refresh presents the old token, reuse detection triggers, and the user is signed out. This is the cost of reuse detection and is rare; the alternative is to not detect stolen refresh tokens.
- Not verified: behaviour against a real bank backend. Everything above is proven against the mock API only.
- Not resolved: nothing is refreshed while the app is suspended (background refresh is out of scope; module 6 revisits it for sync).

## Interview answer (60 seconds)
When the token expires, many requests fail with 401 at once, and my refresh tokens rotate, so refreshing ten times would log the user out. I made one actor own the token and the refresh. The first 401 starts a single task, the rest await that same task, and a late 401 notices the token already changed and just replays. I run the refresh in an unstructured task so one cancelled request cannot kill it for the others, and I keep the session if the failure was only the network. There is a test with ten parallel failing requests that asserts exactly one refresh call. The trade-off I accepted is that a lost refresh response signs the user out, because reuse detection cannot tell that case from theft.
