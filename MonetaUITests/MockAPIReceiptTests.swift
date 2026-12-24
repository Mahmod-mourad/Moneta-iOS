import XCTest

/// A receipt from the picture to the real mock API and back. Skipped unless `MOCK_API=1` is set. Needs a mock that was
/// just started.
@MainActor
final class MockAPIReceiptTests: XCTestCase {
    private let server = URL(string: "http://localhost:3000")!
    private static let sample = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "docs/samples/receipt-cafe-usd.jpg")

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
        continueAfterFailure = false
    }

    func testWhatAReceiptSaysIsSyncedAndThePictureStays() async throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["RECEIPT_IMAGE"] = Self.sample.path
        app.launch()
        signIn(app)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Not signed in")
        openReceipts(app)
        app.buttons["receipts.add"].firstMatch.tap()
        app.buttons["receipts.sample"].tap()
        let save = app.buttons["receipts.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 30), "It was not read")
        save.tap()
        XCTAssertTrue(app.buttons["receipts.row"].waitForExistence(timeout: 10))

        let receipts = try await items { $0.count == 1 }
        let receipt = try XCTUnwrap(receipts.first)
        XCTAssertEqual(receipt["merchant"] as? String, "NORTHWIND COFFEE")
        XCTAssertEqual(receipt["total"] as? String, "10.66")
        XCTAssertEqual(receipt["currency"] as? String, "USD")
        XCTAssertEqual(Set(receipt.keys), ["id", "transactionId", "merchant", "total", "currency", "date", "addedAt"])

        // The same receipt after a relaunch, still with its picture, and not twice.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "The session is gone")
        openReceipts(app)
        XCTAssertTrue(app.buttons["receipts.row"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: "receipts.row").count, 1)
        app.buttons["receipts.row"].tap()
        XCTAssertTrue(app.buttons["receipts.picture"].waitForExistence(timeout: 10), "The picture is gone")
        for _ in 0..<5 where !app.buttons["receipts.delete"].isHittable { app.swipeUp() }
        app.buttons["receipts.delete"].tap()
        app.alerts.buttons["Delete the receipt"].tap()
        _ = try await items(until: \.isEmpty)
    }

    private func openReceipts(_ app: XCUIApplication) {
        app.tabBars.buttons.element(boundBy: 1).tap()
        let entry = app.buttons["receipts.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15))
        entry.tap()
    }

    /// Asks the server as another device, until it has what is expected or 20 seconds are over.
    private func items(until isDone: ([[String: Any]]) -> Bool) async throws -> [[String: Any]] {
        let device = try await OtherDevice(server: server)
        for _ in 0..<20 {
            let items = try await device.receipts()
            if isDone(items) { return items }
            try await Task.sleep(for: .seconds(1))
        }
        XCTFail("The server does not have what was expected")
        return []
    }
}
