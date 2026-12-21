import XCTest

/// Home against the stand-in server.
@MainActor
final class AccountsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testHomeShowsTheAccountsAndTheTotal() {
        let app = launchSignedIn()
        // Each card is read as one element, so the name is found inside its label.
        let main = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Main Account'")).firstMatch
        XCTAssertTrue(main.waitForExistence(timeout: 10), "No account card")
        let demoRates = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'demo rates'")).firstMatch
        XCTAssertTrue(demoRates.exists, "The total does not say its rates are demo rates")
        shot("03-home-en-light")
    }

    /// The server stops answering after the first load. What was saved stays, with a notice.
    func testSavedDataStaysWhenTheServerCannotBeReached() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-standInDownAfterFirstLoad"
        ]
        app.launch()
        signIn(app)
        let any = { (text: String) in
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        }
        XCTAssertTrue(any("Main Account").waitForExistence(timeout: 10))
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(any("Blue Bottle").waitForExistence(timeout: 10))
        app.tabBars.buttons["Home"].tap()
        pullToRefresh(app)
        XCTAssertTrue(any("Can't reach Moneta").waitForExistence(timeout: 20), "No notice on Home")
        XCTAssertTrue(any("Main Account").exists, "The saved accounts disappeared")
        shot("03-home-unreachable-en-light")
        app.tabBars.buttons["Transactions"].tap()
        pullToRefresh(app)
        XCTAssertTrue(any("Couldn't refresh").waitForExistence(timeout: 20), "No notice on Transactions")
        XCTAssertTrue(any("Blue Bottle").exists, "The saved transactions disappeared")
        shot("03-transactions-unreachable-en-light")
    }
}
