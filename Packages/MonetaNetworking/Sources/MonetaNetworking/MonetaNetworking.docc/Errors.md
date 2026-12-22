# Errors

Every call throws ``APIError`` or `CancellationError`. Nothing else escapes.

## What each case means for the caller

| Case | Usual response |
| --- | --- |
| ``APIError/validation(status:code:)`` | Show the input problem. `code` is the server's short code, such as `insufficient_funds`, never its message. |
| ``APIError/conflict(code:)`` | The state changed. Reload, then let the user decide. |
| ``APIError/sessionExpired`` | Send the user to sign in. |
| ``APIError/unauthorized`` | Wrong credentials on a call that has no session, such as sign-in. |
| ``APIError/rateLimited(retryAfter:)`` | Wait for the hint, or tell the user to try later. |
| ``APIError/timeout``, ``APIError/offline``, ``APIError/transport(code:)`` | Tell the user the network failed. For a `POST` the result is unknown: check before sending again. |
| ``APIError/server(status:)`` | Say it is the server's fault and offer to try again. |
| ``APIError/decoding`` | The server answered, but not in the shape the app expects. A bug to fix, not to retry. |

## Why a timeout on a POST is different

A `GET` that times out can be repeated safely, so ``RetryPolicy`` repeats it. A `POST` that times out may
or may not have reached the server. The client does not retry it. The feature decides what to do. The
Transfers feature sends an idempotency key, asks the server whether that key was used, and only then
sends again.

## Safe to log

An ``APIError`` carries a status and a short code. It never carries the server's message, the URL, the
headers or the body, so it cannot leak a token or personal data into a log.
