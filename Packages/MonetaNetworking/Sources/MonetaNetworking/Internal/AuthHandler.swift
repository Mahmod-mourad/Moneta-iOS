import Foundation

/// Adds the access token to requests that need a session. On a 401 it gets a fresh token and
/// sends the request once more.
struct AuthHandler: RequestHandler {
    let next: any RequestHandler
    let store: TokenStore

    func handle(_ request: URLRequest, context: RequestContext) async throws -> HTTPResponse {
        guard context.requiresAuth else { return try await next.handle(request, context: context) }
        guard let (token, session) = try await store.currentAccess(), session == context.session else {
            throw APIError.sessionExpired
        }
        let answer = try await next.handle(signed(request, with: token), context: context)
        guard answer.status == 401 else { return answer }

        let fresh = try await store.refreshedAccessToken(replacing: token, in: session)
        let replay = try await next.handle(signed(request, with: fresh), context: context)
        guard replay.status != 401 else {
            // A brand new token was refused too, so refreshing again would not help. No loop.
            await store.invalidate(ifAccessToken: fresh)
            throw APIError.sessionExpired
        }
        return replay
    }

    private func signed(_ request: URLRequest, with token: String) -> URLRequest {
        var signed = request
        signed.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return signed
    }
}
