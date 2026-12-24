import XCTest

/// Notes against the real mock API, with the real network, Keychain and files. Skipped unless `MOCK_API=1` is set, see
/// `MockAPIFlowTests`. Needs a mock that was just started, because it expects a transaction nobody wrote on.
@MainActor
final class MockAPISyncTests: XCTestCase {
    private let server = URL(string: "http://localhost:3000")!

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
        continueAfterFailure = false
    }

    /// The bank cannot save, the app is closed and opened again, the bank comes back. Then the same note is changed on
    /// another device while the app is closed with an edit it has not sent.
    func testANoteSurvivesARelaunchAndAConflictAsksThePerson() async throws {
        let device = try await OtherDevice(server: server)
        let newest = try await device.newestTransaction()
        try await device.stopSaving()
        var app = launch()
        signIn(app)
        openTransaction(app, named: newest.merchant)
        writeNote(app, note: "Written without the bank", tag: "work", picture: "06-live-editor")
        XCTAssertTrue(element(app, "Waiting to be sent").waitForExistence(timeout: 10), "It does not say that it waits")

        app.terminate()
        app = launch()
        openTransaction(app, named: newest.merchant)
        XCTAssertTrue(element(app, "Written without the bank").waitForExistence(timeout: 10), "Lost by closing the app")
        XCTAssertTrue(element(app, "Waiting to be sent").exists)
        let before = try await device.annotation(newest.id)
        XCTAssertNil(before, "The bank should have nothing yet")
        shot("06-live-after-relaunch")

        try await device.saveAgain()
        XCTAssertTrue(element(app, "Waiting to be sent").waitForNonExistence(timeout: 90), "The queue was not sent")
        let sent = try await device.annotation(newest.id)
        XCTAssertEqual(sent?.note, "Written without the bank")
        XCTAssertEqual(sent?.tags, ["work"])
        XCTAssertEqual(sent?.version, 1, "Sent more than once")

        try await device.stopSaving()
        writeNote(app, note: "Phone. ", tag: nil, picture: "06-live-editor-2")
        XCTAssertTrue(element(app, "Waiting to be sent").waitForExistence(timeout: 10))
        app.terminate()
        try await device.saveAgain()
        try await device.write("From the other device", on: newest.id, version: 1)
        app = launch()
        openTransaction(app, named: newest.merchant)
        XCTAssertTrue(element(app, "Changed in two places").waitForExistence(timeout: 20), "Nobody was asked")
        XCTAssertTrue(element(app, "From the other device").exists)
        shot("06-live-conflict")
        app.buttons["Keep this phone's version"].tap()
        XCTAssertTrue(element(app, "Changed in two places").waitForNonExistence(timeout: 20))
        XCTAssertTrue(element(app, "Waiting to be sent").waitForNonExistence(timeout: 30))
        let kept = try await device.annotation(newest.id)
        XCTAssertEqual(kept?.version, 3)
        XCTAssertTrue(kept?.note.contains("Phone. ") == true, "The bank has \(kept?.note ?? "nothing")")
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }
}

/// The same person, signed in somewhere else.
@MainActor
private struct OtherDevice {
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
