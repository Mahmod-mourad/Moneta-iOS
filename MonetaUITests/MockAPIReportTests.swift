import XCTest

/// The reports of last month next to a sum made here from the mock's own rows. Skipped unless `MOCK_API=1` is set.
@MainActor
final class MockAPIReportTests: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
    }

    func testLastMonthMatchesTheBank() async throws {
        let device = try await OtherDevice(server: try XCTUnwrap(URL(string: "http://localhost:3000")))
        var expected: [String: Decimal] = [:]
        for currency in ["EUR", "USD", "AED"] {
            expected[currency] = try await device.spendingLastMonth(currency: currency)
        }
        print("REPORT-CHECK|spending by hand|\(expected)")
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        signIn(app)
        let entry = app.buttons["reports.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 20))
        for _ in 0..<8 where !entry.isHittable { app.swipeUp(velocity: .slow) }
        entry.tap()
        XCTAssertTrue(app.buttons["reports.previous"].waitForExistence(timeout: 10))
        app.buttons["reports.previous"].tap()
        for (currency, total) in expected {
            let button = app.segmentedControls["reports.currency"].buttons[currency]
            XCTAssertTrue(button.waitForExistence(timeout: 20), "There is no \(currency)")
            button.tap()
            let shown = total.formatted(.currency(code: currency).locale(Locale(identifier: "en_US")))
            // The app puts a fixed space after AED, or none, so only the digits are compared.
            let digits = shown.filter { $0.isNumber || ",.".contains($0) }
            XCTAssertTrue(element(app, digits).waitForExistence(timeout: 5), "\(shown) is not on the screen")
        }
        shot("08-live-last-month")
    }
}
