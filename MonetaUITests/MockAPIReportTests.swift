import XCTest

/// The reports of last month next to a sum made here from the mock's own rows. Skipped unless `MOCK_API=1` is set.
@MainActor
final class MockAPIReportTests: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
    }

    func testLastMonthMatchesTheBank() async throws {
        let device = try await OtherDevice(server: try XCTUnwrap(URL(string: "http://localhost:3000")))
        let expected = try await device.spendingLastMonth(currency: "EUR")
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
        let shown = expected.formatted(.currency(code: "EUR").locale(Locale(identifier: "en_US")))
        XCTAssertTrue(element(app, shown).waitForExistence(timeout: 20), "\(shown) is not on the screen")
        shot("08-live-last-month")
    }
}
