#if DEBUG
    import Core
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// What the stand-in server does in a UI test. Passed as `-uiTestingScenario <name>`.
    public enum UITestingScenario: String, Sendable {
        /// Everything works.
        case standard
        /// The first profile after a sign-in loads. After that the access token is rejected and
        /// so is the refresh, which is how a server ends a session.
        case sessionEndsOnRefresh
        /// The first profile after a sign-in loads. Every later one gets 500.
        case serverFailsOnRefresh
        /// A session is already saved and the server answers the first profile requests with 500,
        /// as many as the retry policy sends. The next one, after "Try again", works.
        case serverDownAtLaunch
    }

    /// A stand-in for the bank's server in UI tests, so they do not depend on the mock API running.
    /// It knows one account. Only compiled into debug builds.
    final class UITestingTransport: HTTPTransport {
        static let email = "demo@moneta.test"
        static let password = "moneta-demo-pass"

        private let scenario: UITestingScenario
        private let profileRequests = Mutex(0)

        init(scenario: UITestingScenario = .standard) {
            self.scenario = scenario
        }

        func send(_ request: URLRequest) async throws -> HTTPResponse {
            switch (request.httpMethod ?? "", request.url?.path ?? "") {
            case ("POST", "/auth/login"): login(request)
            case ("POST", "/auth/refresh"): refresh()
            case ("POST", "/auth/logout"): HTTPResponse(status: 204)
            case ("GET", "/me"): profile(request)
            default: HTTPResponse(status: 404)
            }
        }

        private func refresh() -> HTTPResponse {
            scenario == .sessionEndsOnRefresh ? HTTPResponse(status: 401) : pair()
        }

        private func login(_ request: URLRequest) -> HTTPResponse {
            let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] }
            guard body?["email"] == Self.email, body?["password"] == Self.password else {
                return HTTPResponse(status: 401)
            }
            // The server that was down at launch stays up after it has recovered.
            if scenario != .serverDownAtLaunch { profileRequests.withLock { $0 = 0 } }
            return pair()
        }

        private func pair() -> HTTPResponse {
            let json = #"{"accessToken":"ui-access","refreshToken":"ui-refresh","tokenType":"Bearer","expiresIn":120}"#
            return HTTPResponse(status: 200, data: Data(json.utf8))
        }

        private func profile(_ request: URLRequest) -> HTTPResponse {
            guard request.value(forHTTPHeaderField: "Authorization") != nil else { return HTTPResponse(status: 401) }
            let number = profileRequests.withLock { count in
                count += 1
                return count
            }
            if scenario == .sessionEndsOnRefresh, number > 1 { return HTTPResponse(status: 401) }
            if scenario == .serverFailsOnRefresh, number > 1 { return HTTPResponse(status: 500) }
            if scenario == .serverDownAtLaunch, number <= RetryPolicy().maxAttempts { return HTTPResponse(status: 500) }
            let json = """
            {"id":"u_1001","email":"\(Self.email)","displayName":"Layla Hassan","memberSince":"2023-03-14"}
            """
            return HTTPResponse(status: 200, data: Data(json.utf8))
        }
    }

    /// A device with a scripted owner, so UI tests can turn the lock on and then meet the lock
    /// screen. The first check passes (turning the lock on), the second is cancelled (the prompt
    /// that opens with the lock screen), and every later one passes (the Unlock button).
    final class UITestingDeviceOwner: DeviceOwnerAuthenticating {
        private let checks = Mutex(0)

        func availability() -> DeviceOwnerAvailability { .available(.faceID) }

        func authenticate(reason _: String) async -> DeviceOwnerResult {
            let number = checks.withLock { count in
                count += 1
                return count
            }
            return number == 2 ? .failure(.cancelled) : .success
        }
    }

    public extension AuthConfiguration {
        /// For UI tests: an in-memory Keychain and a stand-in server that accepts `demo@moneta.test`.
        static func uiTesting(_ scenario: UITestingScenario = .standard) -> AuthConfiguration {
            let keychain = InMemoryKeychain()
            if scenario == .serverDownAtLaunch {
                // A failure here only means the UI test finds the sign-in screen and fails there.
                try? KeychainTokenPersistence(keychain: keychain)
                    .save(TokenPair(accessToken: "ui-access", refreshToken: "ui-refresh"))
            }
            return AuthConfiguration(
                baseURL: URL(filePath: "/"),
                keychain: keychain,
                transport: UITestingTransport(scenario: scenario),
                deviceOwner: UITestingDeviceOwner()
            )
        }
    }
#endif
