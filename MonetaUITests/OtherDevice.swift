import XCTest

/// The same person, signed in somewhere else.
@MainActor
final class OtherDevice {
    struct Row: Decodable { let id, merchant, bookedAt: String }
    struct Written: Decodable { let transactionId, note: String; let tags: [String]; let version: Int }
    private struct Payment: Decodable { let bookedAt, category, amount, currency: String }
    private struct Page: Decodable { let items: [Payment]; let nextCursor: String? }
    private struct Items<Item: Decodable>: Decodable { let items: [Item] }
    private struct Account: Decodable { let id: String }
    private struct Session: Decodable { let accessToken: String }

    private let server: URL
    private var token = ""
    private var signedInAt = ContinuousClock.now

    init(server: URL) async throws {
        self.server = server
        try await signIn()
    }

    private func signIn() async throws {
        token = ""
        signedInAt = .now
        let body = #"{"email":"demo@moneta.test","password":"moneta-demo-pass"}"#
        token = try await decode(Session.self, send("POST", "auth/login", body)).accessToken
    }

    func newestTransaction() async throws -> Row {
        var rows: [Row] = []
        for account in try await decode(Items<Account>.self, send("GET", "accounts")).items {
            rows += try await decode(Items<Row>.self, send("GET", "accounts/\(account.id)/transactions")).items
        }
        return try XCTUnwrap(rows.max { $0.bookedAt < $1.bookedAt })
    }

    /// With every field, so that a test can see that there is no other one.
    func receipts() async throws -> [[String: Any]] {
        let answer = try JSONSerialization.jsonObject(with: try await send("GET", "receipts")) as? [String: Any]
        return try XCTUnwrap(answer?["items"] as? [[String: Any]])
    }

    /// Every payment of last month in one currency, added up without the app's code.
    func spendingLastMonth(currency: String) async throws -> Decimal {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let thisMonth = try XCTUnwrap(calendar.dateInterval(of: .month, for: .now)?.start)
        let last = try XCTUnwrap(calendar.date(byAdding: .month, value: -1, to: thisMonth))
        let format = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        var total = Decimal.zero
        for account in try await decode(Items<Account>.self, send("GET", "accounts")).items {
            for row in try await payments(account.id) where row.currency == currency {
                let (date, amount) = (try format.parse(row.bookedAt), try XCTUnwrap(Decimal(string: row.amount)))
                guard date >= last, date < thisMonth, amount < 0, row.category != "Transfer" else { continue }
                total -= amount
            }
        }
        return total
    }

    private func payments(_ account: String) async throws -> [Payment] {
        var (rows, cursor): ([Payment], String?) = ([], nil)
        repeat {
            let next = cursor.map { [URLQueryItem(name: "cursor", value: $0)] } ?? []
            let page = try await decode(Page.self, send("GET", "accounts/\(account)/transactions", query: next))
            rows += page.items
            cursor = page.nextCursor
        } while cursor != nil
        return rows
    }

    func annotation(_ id: String) async throws -> Written? {
        try await decode(Items<Written>.self, send("GET", "changes")).items.first { $0.transactionId == id }
    }

    func write(_ note: String, on id: String, version: Int) async throws {
        _ = try await send("PATCH", "transactions/\(id)", #"{"note":"\#(note)"}"#, version: version)
    }

    /// A payment from the main account, as if a card was used now.
    func pay(_ amount: String, category: String) async throws {
        try await book("-\(amount)", category: category)
    }

    /// Money that arrives on the main account. The backend books nothing that the account cannot pay.
    func receive(_ amount: String) async throws { try await book(amount, category: "Income") }

    private func book(_ amount: String, category: String) async throws {
        let body = #"{"accountId":"acc_main","category":"\#(category)","amount":"\#(amount)"}"#
        _ = try await send("POST", "debug/transactions", body)
    }

    func stopSaving() async throws {
        let rule = #"{"kind":"500","count":-1,"path":"/transactions/*","method":"PATCH"}"#
        _ = try await send("POST", "debug/faults", rule)
    }

    func saveAgain() async throws { _ = try await send("DELETE", "debug/faults") }

    private func decode<Value: Decodable>(_ type: Value.Type, _ data: Data) throws -> Value {
        try JSONDecoder().decode(type, from: data)
    }

    private func send(
        _ method: String, _ path: String, _ json: String? = nil, version: Int? = nil,
        query: [URLQueryItem] = []
    ) async throws -> Data {
        // A session of the mock lasts two minutes, and on a busy computer a test takes longer.
        if !token.isEmpty, signedInAt.duration(to: .now) > .seconds(60) { try await signIn() }
        var request = URLRequest(url: server.appending(path: path).appending(queryItems: query))
        request.httpMethod = method
        if !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "authorization") }
        if let version { request.setValue("\"\(version)\"", forHTTPHeaderField: "if-match") }
        if let json {
            request.httpBody = Data(json.utf8)
            request.setValue("application/json", forHTTPHeaderField: "content-type")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        XCTAssertTrue((200...299).contains(status), "\(method) \(path) answered \(status)")
        return data
    }
}
