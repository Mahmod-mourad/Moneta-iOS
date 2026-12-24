import XCTest

/// The same person, signed in somewhere else.
@MainActor
struct OtherDevice {
    struct Row: Decodable { let id, merchant, bookedAt: String }
    struct Written: Decodable { let transactionId, note: String; let tags: [String]; let version: Int }
    private struct Items<Item: Decodable>: Decodable { let items: [Item] }
    private struct Account: Decodable { let id: String }
    private struct Session: Decodable { let accessToken: String }

    private let server: URL
    private var token = ""

    init(server: URL) async throws {
        self.server = server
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

    func annotation(_ id: String) async throws -> Written? {
        try await decode(Items<Written>.self, send("GET", "changes")).items.first { $0.transactionId == id }
    }

    func write(_ note: String, on id: String, version: Int) async throws {
        _ = try await send("PATCH", "transactions/\(id)", #"{"note":"\#(note)"}"#, version: version)
    }

    /// A payment from the main account, as if a card was used now.
    func pay(_ amount: String, category: String) async throws {
        let body = #"{"accountId":"acc_main","category":"\#(category)","amount":"-\#(amount)"}"#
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
        _ method: String, _ path: String, _ json: String? = nil, version: Int? = nil
    ) async throws -> Data {
        var request = URLRequest(url: server.appending(path: path))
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
