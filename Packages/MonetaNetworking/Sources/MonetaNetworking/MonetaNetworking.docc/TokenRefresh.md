# How the session is kept alive

Access tokens are short lived. When one runs out, the client renews it without the caller noticing.

## The flow

1. A request that needs auth goes out with `Authorization: Bearer <access token>`.
2. If the server answers 401, the client asks the ``TokenStore`` for a new token and sends the same
   request once more.
3. If the new token is refused too, the session is ended and the call throws ``APIError/sessionExpired``.
   There is no second refresh, so a bad server cannot make the client loop.

## One refresh, however many callers

Refresh tokens work once. If five requests fail with a 401 together and each one tried to refresh, the
server would reject four of them and the user would be signed out for no reason.

``TokenStore`` is an actor. The first request that needs a refresh starts it. The others find it running
and wait for the same answer. A request that fails after someone else already refreshed notices that its
token is no longer the current one and simply uses the new one.

A refresh that was running when the user signed out or signed in again is ignored. Its answer belongs to
the old session.

## Where the tokens live

The store does not choose. The app passes a ``TokenPersistence`` (the Keychain in the Moneta app, an
in-memory one in the example) and a closure that trades a refresh token for a new ``TokenPair``. That
closure must not use the same store's session, because it is what renews it.

## When the session ends

If the server refuses the refresh token, the store sends ``SessionEvent/expired`` on its `events` stream
and the call throws ``APIError/sessionExpired``. Read `events` from one place, such as the object that
owns the sign-in state, and send the user to the sign-in screen.
