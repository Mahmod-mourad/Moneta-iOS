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
        // Signed in again: a token lasts two minutes, and this test can take longer.
        let kept = try await OtherDevice(server: server).annotation(newest.id)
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
