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
        /// A session and a profile are already saved, and nothing can be reached.
        case offlineAtLaunch
        /// Turning the lock on passes the owner check. Every later check fails.
        case ownerFailsAfterSetup
        /// Turning the lock on passes the owner check. Later the check is not available.
        case ownerUnavailableAfterSetup
        /// Every owner check passes, so a transfer can be confirmed more than once.
        case ownerAlwaysPasses
        /// Every owner check fails.
        case ownerAlwaysFails
        /// The device has no passcode.
        case noPasscode
        /// The app lock setting cannot be read.
        case lockUnreadable
        /// The app lock setting cannot be saved.
        case lockSaveFails
        /// The session cannot be removed from the Keychain, so Log out fails.
        case logoutFails
        /// Deleting the account is refused, because a transfer is on its way.
        case deletionWaitsForTransfer
        /// The server fails when the account should be deleted.
        case deletionFails
    }

    /// A stand-in for the bank's server in UI tests, so they do not depend on the mock API running.
    /// It knows one account. Only compiled into debug builds.
    final class UITestingTransport: HTTPTransport {
        static let email = "demo@moneta.test"
        static let password = "moneta-demo-pass"
        static let person = UserProfile(
            id: "u_1001", email: email, displayName: "Layla Hassan",
            memberSince: Date(timeIntervalSince1970: 1_678_752_000)
        )

        private let scenario: UITestingScenario
        private let profileRequests = Mutex(0)
        /// Answers every path that is not about signing in.
        private let rest: (any HTTPTransport)?

        init(scenario: UITestingScenario = .standard, rest: (any HTTPTransport)? = nil) {
            self.scenario = scenario
            self.rest = rest
        }

        func send(_ request: URLRequest) async throws -> HTTPResponse {
            if scenario == .offlineAtLaunch { throw URLError(.notConnectedToInternet) }
            return switch (request.httpMethod ?? "", request.url?.path ?? "") {
            case ("POST", "/auth/login"): login(request)
            case ("POST", "/auth/refresh"): refresh()
            case ("POST", "/auth/logout"): HTTPResponse(status: 204)
            case ("GET", "/me"): profile(request)
            case ("DELETE", "/me"): deletion(request)
            default: try await rest?.send(request) ?? HTTPResponse(status: 404)
            }
        }

        private func deletion(_ request: URLRequest) -> HTTPResponse {
            let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] }
            guard body?["password"] == Self.password else { return HTTPResponse(status: 403) }
            switch scenario {
            case .deletionWaitsForTransfer:
                return HTTPResponse(status: 409, data: Data(#"{"error":{"code":"transfer_pending"}}"#.utf8))
            case .deletionFails: return HTTPResponse(status: 500)
            default: return HTTPResponse(status: 204)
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
            {"id":"\(Self.person.id)","email":"\(Self.email)","displayName":"\(Self.person.displayName)",
            "memberSince":"2023-03-14"}
            """
            return HTTPResponse(status: 200, data: Data(json.utf8))
        }
    }

    public extension AuthConfiguration {
        /// For UI tests: an in-memory Keychain and a stand-in server that accepts `demo@moneta.test`.
        /// `rest` answers the other features' requests.
        static func uiTesting(
            _ scenario: UITestingScenario = .standard,
            rest: (any HTTPTransport)? = nil,
            lockTimeout: Duration? = nil
        ) -> AuthConfiguration {
            let keychain = UITestingKeychain(scenario: scenario)
            // A failure here only means the UI test finds the sign-in screen and fails there.
            if scenario == .serverDownAtLaunch || scenario == .offlineAtLaunch {
                try? KeychainTokenPersistence(keychain: keychain)
                    .save(TokenPair(accessToken: "ui-access", refreshToken: "ui-refresh"))
            }
            if scenario == .offlineAtLaunch {
                try? KeychainProfileStore(keychain: keychain).save(UITestingTransport.person)
            }
            return AuthConfiguration(
                baseURL: URL(filePath: "/"),
                keychain: keychain,
                transport: UITestingTransport(scenario: scenario, rest: rest),
                deviceOwner: UITestingDeviceOwner(scenario: scenario),
                lockTimeout: lockTimeout ?? AppLockPolicy.timeout
            )
        }
    }
#endif
