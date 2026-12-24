import MonetaNetworking

/// The server calls this feature makes. Sign-in, refresh and sign-out do not use a session, so
/// they are marked `requiresAuth: false`: the token store is never involved in them.
enum AuthEndpoints {
    static func login(_ credentials: Credentials) -> Endpoint<TokenPair> {
        .post(
            "/auth/login",
            body: LoginBody(email: credentials.email, password: credentials.password),
            requiresAuth: false
        )
    }

    static func refresh(_ refreshToken: String) -> Endpoint<TokenPair> {
        .post("/auth/refresh", body: RefreshBody(refreshToken: refreshToken), requiresAuth: false)
    }

    static func logout(refreshToken: String) -> Endpoint<EmptyResponse> {
        .post("/auth/logout", body: RefreshBody(refreshToken: refreshToken), requiresAuth: false)
    }

    static func deleteAccount(password: String) -> Endpoint<EmptyResponse> {
        var endpoint = Endpoint<EmptyResponse>.delete("/me")
        endpoint.body = PasswordBody(password: password)
        return endpoint
    }

    static func me() -> Endpoint<UserDTO> {
        .get("/me")
    }
}

/// Bodies that hold secrets print as `<redacted>`, so a stray log line cannot leak them.
private struct LoginBody: Encodable, Sendable, CustomStringConvertible {
    let email: String
    let password: String
    var description: String { "LoginBody(<redacted>)" }
}

private struct PasswordBody: Encodable, Sendable, CustomStringConvertible {
    let password: String
    var description: String { "PasswordBody(<redacted>)" }
}

private struct RefreshBody: Encodable, Sendable, CustomStringConvertible {
    let refreshToken: String
    var description: String { "RefreshBody(<redacted>)" }
}
