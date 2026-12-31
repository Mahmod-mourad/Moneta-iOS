#if DEBUG
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// One part of the bank, for the paths it handles.
    protocol StandInPart: Sendable {
        func handles(_ path: String) -> Bool
        func respond(to request: URLRequest) throws -> HTTPResponse
    }

    /// The bank's data in UI tests, so they do not depend on the mock API running.
    final class StandInBank: HTTPTransport {
        /// With `-standInDownAfterFirstLoad` the bank answers normally until everything was asked for once and the
        /// accounts are asked for again. From then on it cannot be reached, like a stopped server.
        private let goesDown: Bool
        /// `-standInDelay 3` makes every answer take 3 seconds, so the loading state can be seen.
        private let delay: Duration
        /// `-standInEmpty` is a bank with no accounts and no transactions.
        private let isEmpty: Bool
        /// `-standInDown` is a bank that cannot be reached from the first request.
        private let alwaysDown: Bool
        private let transfers: StandInTransfers
        /// `-standInDemo` has a history that looks like a real one.
        private let demo: StandInDemo?
        /// Notes, budgets and receipts answer for themselves.
        private let parts: [any StandInPart]
        private let answered = Mutex<Set<String>>([])
        private let isDown = Mutex(false)

        init(arguments: [String] = ProcessInfo.processInfo.arguments) {
            goesDown = arguments.contains("-standInDownAfterFirstLoad")
            isEmpty = arguments.contains("-standInEmpty")
            alwaysDown = arguments.contains("-standInDown")
            transfers = StandInTransfers(arguments: arguments)
            demo = StandInDemo(arguments: arguments)
            parts = [
                StandInNotes(arguments: arguments), StandInBudgets(arguments: arguments),
                StandInReceipts(arguments: arguments), StandInSigningKeys(arguments: arguments), StandInAssistant()
            ]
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
                let once = answered.withLock { answered in
                    defer { answered.insert(path) }
                    return answered
                }
                // The widgets ask for the accounts too, sometimes before the budgets were loaded.
                let needed: Set = ["/accounts", "/accounts/acc_main/transactions", "/budgets"]
                if path == "/accounts", once.isSuperset(of: needed) {
                    isDown.withLock { $0 = true }
                }
                if isDown.withLock({ $0 }) { throw URLError(.cannotConnectToHost) }
            }
            if let part = parts.first(where: { $0.handles(path) }) { return try part.respond(to: request) }
            if transfers.handles(path) { return try transfers.respond(to: request) }
            if path == "/accounts", isEmpty { return HTTPResponse(status: 200, data: Data(#"{"items":[]}"#.utf8)) }
            if path == "/accounts" { return HTTPResponse(status: 200, data: Data(accounts.utf8)) }
            guard path.hasSuffix("/transactions"), let url = request.url else { return HTTPResponse(status: 404) }
            return demo?.page(for: url, sent: transfers.sent) ?? StandInFeed.page(for: url)
        }
    }
#endif
