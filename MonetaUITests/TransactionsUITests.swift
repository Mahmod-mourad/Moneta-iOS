import XCTest

/// The list against the stand-in server, which has 120 transactions.
@MainActor
final class TransactionsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func openTransactions() -> XCUIApplication {
        let app = launchSignedIn()
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(element(app, containing: "Blue Bottle").waitForExistence(timeout: 10), "No rows")
        return app
    }

    func testTheListPagesInAndOpensADetail() {
        let app = openTransactions()
        XCTAssertTrue(element(app, containing: "Dining").exists, "The category name is not translated")
        shot("03-transactions-en-light")
        // Past the first page of 50.
        let later = element(app, containing: "Shop 70")
        for _ in 0..<25 where !later.exists { app.swipeUp(velocity: .fast) }
        XCTAssertTrue(later.exists, "The second page never arrived")
        later.tap()
        XCTAssertTrue(element(app, containing: "tx_70").waitForExistence(timeout: 5), "No details")
        shot("03-transaction-detail-en-light")
    }

    func testAFilterWithNoMatchCanBeCleared() {
        let app = openTransactions()
        app.buttons["Filter and sort"].tap()
        let rent = app.buttons["Rent"]
        for _ in 0..<5 where !rent.isHittable { app.swipeUp() }
        rent.tap()
        shot("03-filter-sheet-en-light")
        app.buttons["Apply"].tap()
        XCTAssertTrue(element(app, containing: "Nothing matches").waitForExistence(timeout: 20))
        shot("03-filter-none-en-light")
        XCTAssertTrue(app.buttons["Filter and sort, on"].exists, "VoiceOver does not say that a filter is on")
        app.buttons["Clear"].tap()
        XCTAssertTrue(element(app, containing: "Blue Bottle").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Filter and sort"].exists)
    }

    func testSearchFindsARowAndSaysWhenNothingMatches() {
        let app = openTransactions()
        let field = app.searchFields.firstMatch
        field.tap()
        field.typeText("blue")
        XCTAssertTrue(element(app, containing: "Blue Bottle").waitForExistence(timeout: 5))
        shot("03-search-en-light")
        field.typeText("zzz")
        XCTAssertTrue(element(app, containing: "No matches").waitForExistence(timeout: 5))
        shot("03-search-none-en-light")
    }
}
