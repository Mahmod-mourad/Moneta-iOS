import XCTest

/// The whole journey a person takes, in one test, in English and in Arabic: sign in, see the
/// accounts, find a transaction, send a transfer, confirm it with the device check, and see the
/// new balance on Home. It runs against the stand-in bank built into debug builds.
@MainActor
final class JourneyUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// The tabs are in this order whatever the language, so the Arabic run can use the position.
    private enum Tab: Int { case home, transactions, transfer, settings }

    private func open(_ tab: Tab, in app: XCUIApplication) {
        app.tabBars.buttons.element(boundBy: tab.rawValue).tap()
    }

    private func signInAndSeeTheAccounts() -> XCUIApplication {
        let app = launchSignedIn(extra: ["-uiTestingScenario", "ownerAlwaysPasses", "-standInTransfer", "ok"])
        XCTAssertTrue(element(app, containing: "Main Account").waitForExistence(timeout: 15), "No accounts on Home")
        XCTAssertTrue(element(app, containing: "4,820.35").exists, "Home does not show the starting balance")
        return app
    }

    private func findATransaction(_ app: XCUIApplication) {
        open(.transactions, in: app)
        XCTAssertTrue(element(app, containing: "Blue Bottle").waitForExistence(timeout: 10), "No transactions")
        let field = app.searchFields.firstMatch
        field.tap()
        // The new line is the search key. It closes the keyboard, which covers the tab bar. Tapping
        // the key itself is flaky: right after a simulator boots, its frame can be off screen.
        field.typeText("blue\n")
        XCTAssertTrue(element(app, containing: "Blue Bottle").waitForExistence(timeout: 5), "Search lost the row")
    }

    private func sendATransfer(_ app: XCUIApplication) {
        open(.transfer, in: app)
        let fields = app.textFields
        XCTAssertTrue(fields.element(boundBy: 0).waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["100.00", "Alex Example", "DE89370400440532013000", "Rent"].enumerated() {
            let field = fields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10), "No review screen")
        app.buttons["transfer.confirm"].tap()
        XCTAssertTrue(app.buttons["transfer.new"].waitForExistence(timeout: 25), "No result screen")
    }

    private func seeTheNewBalance(_ app: XCUIApplication) {
        open(.home, in: app)
        XCTAssertTrue(element(app, containing: "4,720.35").waitForExistence(timeout: 15), "Home kept the old balance")
        XCTAssertFalse(element(app, containing: "4,820.35").exists, "Home shows both balances")
    }

    func testTheFullJourneyInEnglish() {
        let app = signInAndSeeTheAccounts()
        findATransaction(app)
        sendATransfer(app)
        XCTAssertTrue(
            element(app, containing: "Transfer completed").waitForExistence(timeout: 20),
            "It never completed"
        )
        seeTheNewBalance(app)
    }

    func testTheFullJourneyInArabic() {
        // Signs in with the English keyboard, then switches the language as a person would.
        let app = signInAndSeeTheAccounts()
        open(.settings, in: app)
        app.buttons["العربية"].tap()
        findATransaction(app)
        sendATransfer(app)
        XCTAssertTrue(element(app, containing: "تم التحويل").waitForExistence(timeout: 20), "It never completed")
        seeTheNewBalance(app)
    }
}
