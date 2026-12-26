import XCTest

/// What the budgets say when the bank cannot be reached or a transaction cannot be read.
@MainActor
final class BudgetProblemsUITests: XCTestCase {
    /// Too little spent would look like good news, so the screen says when something is missing.
    func testMissingAndOldNumbersAreSaid() {
        let missing = openBudgets(["-standInBudgets", "-standInUnreadable", "-notificationsDenied"])
        XCTAssertTrue(element(missing, "Some transactions").waitForExistence(timeout: 10), "It looks complete")
        shot("07-incomplete")
        missing.terminate()
        let old = openBudgets(["-standInBudgets", "-standInDownAfterFirstLoad", "-notificationsDenied"])
        XCTAssertTrue(old.buttons["budget.Rent"].waitForExistence(timeout: 10), "Nothing was loaded first")
        // The transfer form asks for the balances again, and from then on the bank is down.
        old.navigationBars.buttons.element(boundBy: 0).tap()
        old.tabBars.buttons.element(boundBy: 2).tap()
        sleep(3)
        old.tabBars.buttons.element(boundBy: 0).tap()
        old.buttons["budgets.entry"].tap()
        XCTAssertTrue(element(old, "could not be reached").waitForExistence(timeout: 15), "It looks new")
        shot("07-stale")
        old.terminate()
        let down = openBudgets(["-standInBudgets", "-standInDown", "-notificationsDenied"])
        XCTAssertTrue(element(down, "could not be loaded").waitForExistence(timeout: 10), "It says there are none")
        XCTAssertFalse(element(down, "No budgets yet").exists)
        shot("07-down")
    }
}

@MainActor
extension XCTestCase {
    /// Signs in with the stand-in bank and opens the budgets from Home.
    func openBudgets(_ extra: [String] = [], language: String? = nil) -> XCUIApplication {
        let app = launchSignedIn(extra: ["-standInMixed"] + extra)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        if let language {
            app.tabBars.buttons.element(boundBy: 3).tap()
            app.buttons[language].tap()
            app.tabBars.buttons.element(boundBy: 0).tap()
        }
        let entry = app.buttons["budgets.entry"]
        for _ in 0..<8 where !(entry.exists && entry.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "Home does not lead to budgets")
        entry.tap()
        return app
    }
}
