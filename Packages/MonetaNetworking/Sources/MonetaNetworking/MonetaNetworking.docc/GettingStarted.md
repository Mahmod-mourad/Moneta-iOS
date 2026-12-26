# Getting started

Send a request and read the answer.

## Make a client

An ``APIClient`` needs only the server's address.

```swift
let configuration = APIClientConfiguration(baseURL: URL(string: "https://api.example.com")!)
let client = APIClient(configuration: configuration)
```

## Describe a request

An ``Endpoint`` says what to send and what type comes back. The type must be `Decodable` and `Sendable`.

```swift
struct Profile: Decodable, Sendable { let id: String; let name: String }

let profile = try await client.send(Endpoint<Profile>.get("/me", requiresAuth: false))
```

A `POST` takes an `Encodable` body. Keys are sorted and dates are written as ISO 8601.

```swift
struct Note: Encodable, Sendable { let text: String }

let saved = try await client.send(Endpoint<EmptyResponse>.post("/notes", body: Note(text: "Hello")))
```

Use ``EmptyResponse`` when the server answers with no body.

## Add a session

Pass a ``TokenStore`` and requests that need auth carry the access token. See <doc:TokenRefresh>.

## Handle failures

`send` throws ``APIError`` or `CancellationError` and nothing else. See <doc:Errors>.

## Test without a network

Pass your own ``HTTPTransport``. It receives the finished `URLRequest` and returns an ``HTTPResponse``.
The `Examples/MonetaNetworkingExample` package in the repository does this. It starts with an expired token and shows the refresh, with no server.
