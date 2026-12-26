# ``MonetaNetworking``

A small HTTP client for a JSON API with a signed-in session. It is built on `URLSession` and has no
other dependencies.

## Overview

The client does four things so the features that use it do not have to:

- It adds the access token to requests that need one, and renews the token once when several requests
  fail with a 401 at the same time.
- It retries only requests that are safe to repeat. A `POST` is sent again only once and only after a 401, which means
  that the server did not act on it.
- It turns every failure into one of a few ``APIError`` cases that a caller can act on, and never puts
  the server's message or the request into the error.
- It stops when the calling task is cancelled.

It knows nothing about accounts, transfers or any other feature. The app passes in the base URL, where
tokens are stored, and how to renew them.

## Topics

### Start here

- <doc:GettingStarted>

### Sessions

- <doc:TokenRefresh>
- ``TokenStore``
- ``TokenPair``
- ``TokenPersistence``
- ``SessionEvent``
- ``SessionMark``

### Failures

- <doc:Errors>
- ``APIError``
- ``RetryPolicy``

### Sending requests

- ``APIClient``
- ``APIClientConfiguration``
- ``Endpoint``
- ``HTTPMethod``
- ``EmptyResponse``

### Replacing the network in tests

- ``HTTPTransport``
- ``HTTPResponse``
- ``URLSessionTransport``
