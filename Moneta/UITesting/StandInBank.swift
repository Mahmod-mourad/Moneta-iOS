#if DEBUG
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// The bank's data in UI tests, so they do not depend on the mock API running.
    final class StandInBank: HTTPTransport {
        /// With `-standInDownAfterFirstLoad` the bank answers normally until Home asks for the
        /// accounts a second time. From then on it cannot be reached, like a stopped server.
        private let goesDown: Bool
        private let accountRequests = Mutex(0)
        private let isDown = Mutex(false)

        init(arguments: [String] = ProcessInfo.processInfo.arguments) {
            goesDown = arguments.contains("-standInDownAfterFirstLoad")
        }

        private static let accounts = """
        {"items":[
        {"id":"acc_main","name":"Main Account","type":"current","currency":"EUR","balance":"4820.35"},
        {"id":"acc_travel","name":"Travel Card","type":"travel","currency":"USD","balance":"1294.80"},
        {"id":"acc_savings","name":"Savings","type":"savings","currency":"AED","balance":"21500.00"}
        ]}
        """

        func send(_ request: URLRequest) async throws -> HTTPResponse {
            let path = request.url?.path ?? ""
            if goesDown {
                if path == "/accounts", accountRequests.withLock({ $0 += 1; return $0 }) == 2 {
                    isDown.withLock { $0 = true }
                }
                if isDown.withLock({ $0 }) { throw URLError(.cannotConnectToHost) }
            }
            if path == "/accounts" { return HTTPResponse(status: 200, data: Data(Self.accounts.utf8)) }
            guard path.hasSuffix("/transactions"), let url = request.url else { return HTTPResponse(status: 404) }
            return StandInFeed.page(for: url)
        }
    }
#endif
