#if DEBUG
    import Core
    import Foundation
    import MonetaNetworking

    /// A stand-in for the bank's server in UI tests, so they do not depend on the mock API running.
    /// It knows one account. Only compiled into debug builds.
    struct UITestingTransport: HTTPTransport {
        static let email = "demo@moneta.test"
        static let password = "moneta-demo-pass"

        func send(_ request: URLRequest) async throws -> HTTPResponse {
            switch (request.httpMethod ?? "", request.url?.path ?? "") {
            case ("POST", "/auth/login"): login(request)
            case ("POST", "/auth/refresh"): pair()
            case ("POST", "/auth/logout"): HTTPResponse(status: 204)
            case ("GET", "/me"): profile(request)
            default: HTTPResponse(status: 404)
            }
        }

        private func login(_ request: URLRequest) -> HTTPResponse {
            let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] }
            guard body?["email"] == Self.email, body?["password"] == Self.password else {
                return HTTPResponse(status: 401)
            }
            return pair()
        }

        private func pair() -> HTTPResponse {
            let json = #"{"accessToken":"ui-access","refreshToken":"ui-refresh","tokenType":"Bearer","expiresIn":120}"#
            return HTTPResponse(status: 200, data: Data(json.utf8))
        }

        private func profile(_ request: URLRequest) -> HTTPResponse {
            guard request.value(forHTTPHeaderField: "Authorization") != nil else { return HTTPResponse(status: 401) }
            let json = """
            {"id":"u_1001","email":"\(Self.email)","displayName":"Layla Hassan","memberSince":"2023-03-14"}
            """
            return HTTPResponse(status: 200, data: Data(json.utf8))
        }
    }

    /// A device that always recognises its owner, so UI tests can turn the app lock on.
    struct UITestingDeviceOwner: DeviceOwnerAuthenticating {
        func availability() -> DeviceOwnerAvailability { .available(.faceID) }
        func authenticate(reason _: String) async -> DeviceOwnerResult { .success }
    }

    public extension AuthConfiguration {
        /// For UI tests: an in-memory Keychain and a stand-in server that accepts `demo@moneta.test`.
        static func uiTesting() -> AuthConfiguration {
            AuthConfiguration(
                baseURL: URL(filePath: "/"),
                keychain: InMemoryKeychain(),
                transport: UITestingTransport(),
                deviceOwner: UITestingDeviceOwner()
            )
        }
    }
#endif
