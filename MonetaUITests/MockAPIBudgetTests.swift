import XCTest

/// A budget alert from start to end against the real mock API, with the phone's real notifications. Skipped unless
/// `MOCK_API=1` is set. Needs a mock that was just started and the app freshly installed, because the system asks for
/// the permission only once.
@MainActor
final class MockAPIBudgetTests: XCTestCase {
    private let server = URL(string: "http://localhost:3000")!
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
        continueAfterFailure = false
    }

    func testAPaymentPastEightyPercentNotifiesAndTheTapOpensTheBudget() async throws {
        let device = try await OtherDevice(server: server)
        let app = launch()
        signIn(app)
        makeTravelBudget(app)
        let turnOn = app.buttons["budgets.alerts.turnOn"]
        XCTAssertTrue(turnOn.waitForExistence(timeout: 10), "Alerts are not offered")
        shot("07-live-offer")
        turnOn.tap()
        let allow = springboard.buttons["Allow"]
        XCTAssertTrue(allow.waitForExistence(timeout: 10), "The system did not ask")
        shot("07-live-permission")
        allow.tap()
        XCTAssertTrue(turnOn.waitForNonExistence(timeout: 10), "Still offered")

        try await device.pay("8100.00", category: "Travel")
        pullToRefresh(app)
        let alert = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Budget: Travel'")).firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 20), "No notification")
        shot("07-live-notification")

        // A cold start from the list of notifications.
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        sleep(6)
        let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.001))
        top.press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "It is not in the list of notifications")
        shot("07-live-notification-list")
        alert.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.buttons["budget.transactions"].waitForExistence(timeout: 20), "The budget did not open")
        XCTAssertTrue(app.navigationBars["Travel"].exists)
        shot("07-live-cold-start")

        // Opening the app again, with the same transactions, tells nothing twice.
        XCTAssertFalse(alert.waitForExistence(timeout: 8), "The same alert came twice")
    }

    private func makeTravelBudget(_ app: XCUIApplication) {
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Not signed in")
        let entry = app.buttons["budgets.entry"]
        for _ in 0..<8 where !(entry.exists && entry.isHittable) { app.swipeUp(velocity: .slow) }
        entry.tap()
        app.buttons["New budget"].firstMatch.tap()
        let limit = app.textFields["budget.limit"]
        XCTAssertTrue(limit.waitForExistence(timeout: 5))
        limit.tap()
        limit.typeText("10000")
        app.descendants(matching: .any)["budget.category"].firstMatch.tap()
        let travel = app.buttons["Travel"].firstMatch
        XCTAssertTrue(travel.waitForExistence(timeout: 5), "No categories")
        travel.tap()
        XCTAssertTrue(limit.waitForExistence(timeout: 5))
        app.buttons["budget.save"].firstMatch.tap()
        XCTAssertTrue(app.buttons["budget.Travel"].waitForExistence(timeout: 10), "The budget was not made")
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }
}
