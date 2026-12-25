#if DEBUG
    import Foundation
    import MonetaNetworking
    import Synchronization

    /// Budgets in UI tests, with versions like the mock API.
    final class StandInBudgets: StandInPart {
        /// `-standInRefusesBudgets`: no change is ever accepted.
        private let refuses: Bool
        /// `-standInBudgetsDown`: the list is given once. Then budgets cannot be reached, and everything else can.
        private let goesDown: Bool
        private let wasRead = Mutex(false)
        private let entries: Mutex<[String: [String: any Sendable]]>

        /// `-standInBudgets` starts with three: one fine, one near its limit and one over it, for the rows that
        /// `-standInMixed` gives. `-standInDemo` has limits that fit its shops.
        init(arguments: [String]) {
            refuses = arguments.contains("-standInRefusesBudgets")
            goesDown = arguments.contains("-standInBudgetsDown")
            let limits = if arguments.contains("-standInDemo") {
                [("Groceries", "400.00"), ("Dining", "160.00"), ("Transport", "60.00")]
            } else if arguments.contains("-standInBudgets") {
                [("Groceries", "2250.00"), ("Transport", "900.00"), ("Rent", "2500.00")]
            } else {
                [(String, String)]()
            }
            entries = Mutex(Dictionary(uniqueKeysWithValues: limits.map { ($0, Self.entry($0, $1)) }))
        }

        func handles(_ path: String) -> Bool { path.hasPrefix("/budgets") }

        func respond(to request: URLRequest) throws -> HTTPResponse {
            let isFirst = wasRead.withLock { wasRead in
                defer { wasRead = true }
                return !wasRead
            }
            if goesDown, !isFirst { throw URLError(.cannotConnectToHost) }
            return try entries.withLock { entries in
                guard let category = request.url?.lastPathComponent, request.httpMethod == "PUT" else {
                    return try Self.json(["items": Array(entries.values)])
                }
                if refuses { return HTTPResponse(status: 400) }
                let version = entries[category]?["version"] as? Int ?? 0
                guard request.value(forHTTPHeaderField: "If-Match") == "\"\(version)\"" else {
                    return HTTPResponse(status: 409)
                }
                let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
                let entry: [String: any Sendable] = [
                    "category": category, "limit": body["limit"] as? String ?? NSNull(),
                    "currency": body["currency"] as? String ?? NSNull(), "warnAt": body["warnAt"] as? Int ?? NSNull(),
                    "version": version + 1
                ]
                entries[category] = entry
                return try Self.json(entry)
            }
        }

        private static func entry(_ category: String, _ limit: String) -> [String: any Sendable] {
            ["category": category, "limit": limit, "currency": "EUR", "warnAt": 80, "version": 1]
        }

        private static func json(_ object: [String: Any]) throws -> HTTPResponse {
            HTTPResponse(status: 200, data: try JSONSerialization.data(withJSONObject: object))
        }
    }
#endif
