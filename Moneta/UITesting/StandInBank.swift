#if DEBUG
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// The bank's data in UI tests, so they do not depend on the mock API running.
    final class StandInBank: HTTPTransport {
        /// With `-standInDownAfterFirstLoad` the bank answers normally until Home asks for the
        /// accounts a second time. From then on it cannot be reached, like a stopped server.
        private let goesDown: Bool
        /// `-standInDelay 3` makes every answer take 3 seconds, so the loading state can be seen.
        private let delay: Duration
        /// `-standInEmpty` is a bank with no accounts and no transactions.
        private let isEmpty: Bool
        /// `-standInDown` is a bank that cannot be reached from the first request.
        private let alwaysDown: Bool
        private let transfers: StandInTransfers
        private let notes: StandInNotes
        private let accountRequests = Mutex(0)
        private let isDown = Mutex(false)

        init(arguments: [String] = ProcessInfo.processInfo.arguments) {
            goesDown = arguments.contains("-standInDownAfterFirstLoad")
            isEmpty = arguments.contains("-standInEmpty")
            alwaysDown = arguments.contains("-standInDown")
            transfers = StandInTransfers(arguments: arguments)
            notes = StandInNotes(arguments: arguments)
            let seconds = arguments.firstIndex(of: "-standInDelay")
                .flatMap { arguments.indices.contains($0 + 1) ? Double(arguments[$0 + 1]) : nil }
            delay = .seconds(seconds ?? 0)
        }

        private var accounts: String {
            """
            {"items":[
            {"id":"acc_main","name":"Main Account","type":"current","currency":"EUR",
            "balance":"\(transfers.mainBalance)"},
            {"id":"acc_travel","name":"Travel Card","type":"travel","currency":"USD","balance":"1294.80"},
            {"id":"acc_savings","name":"Savings","type":"savings","currency":"AED","balance":"21500.00"}
            ]}
            """
        }

        func send(_ request: URLRequest) async throws -> HTTPResponse {
            let path = request.url?.path ?? ""
            if delay > .zero { try await Task.sleep(for: delay) }
            if alwaysDown { throw URLError(.cannotConnectToHost) }
            if goesDown {
                if path == "/accounts", accountRequests.withLock({ $0 += 1; return $0 }) == 2 {
                    isDown.withLock { $0 = true }
                }
                if isDown.withLock({ $0 }) { throw URLError(.cannotConnectToHost) }
            }
            if notes.handles(path) { return try notes.respond(to: request) }
            if transfers.handles(path) { return try transfers.respond(to: request) }
            if path == "/accounts", isEmpty { return HTTPResponse(status: 200, data: Data(#"{"items":[]}"#.utf8)) }
            if path == "/accounts" { return HTTPResponse(status: 200, data: Data(accounts.utf8)) }
            guard path.hasSuffix("/transactions"), let url = request.url else { return HTTPResponse(status: 404) }
            return StandInFeed.page(for: url)
        }
    }
#endif
