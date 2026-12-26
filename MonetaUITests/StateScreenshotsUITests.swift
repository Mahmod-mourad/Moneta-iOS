import XCTest

/// The states a person meets before or without data: loading, empty, first load failed, offline.
/// The stand-in server and a stand-in connectivity signal produce them (see `Moneta/UITesting`).
@MainActor
final class StateScreenshotsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + extra
        app.launch()
        signIn(app)
        return app
    }

    private func text(_ app: XCUIApplication, _ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    func testLoadingWhileTheBankIsSlow() {
        let app = launch(["-standInDelay", "6"])
        XCTAssertTrue(text(app, "Loading").waitForExistence(timeout: 5), "No loading state on Home")
        shot("03-home-loading-en-light")
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(text(app, "Loading").waitForExistence(timeout: 5), "No loading state on Transactions")
        shot("03-transactions-loading-en-light")
    }

    func testEmptyWhenThereAreNoAccounts() {
        let app = launch(["-standInEmpty"])
        XCTAssertTrue(text(app, "No accounts").waitForExistence(timeout: 10), "No empty state on Home")
        shot("03-home-empty-en-light")
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(text(app, "No transactions yet").waitForExistence(timeout: 10), "No empty state in the list")
        XCTAssertFalse(text(app, "Blue Bottle").exists)
        shot("03-transactions-empty-en-light")
    }

    func testFirstLoadThatFailsOffersRetry() {
        let app = launch(["-standInDown"])
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout: 20), "No retry on Home")
        shot("03-home-error-en-light")
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout: 20), "No retry on Transactions")
        shot("03-transactions-error-en-light")
    }

    func testOfflineBannerOverSavedData() {
        let app = launch(["-standInOfflineAfter", "8"])
        XCTAssertTrue(text(app, "Main Account").waitForExistence(timeout: 10))
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(text(app, "Blue Bottle").waitForExistence(timeout: 10))
        XCTAssertTrue(text(app, "You're offline").waitForExistence(timeout: 20), "No offline banner on Transactions")
        shot("03-transactions-offline-en-light")
        app.tabBars.buttons["Home"].tap()
        XCTAssertTrue(text(app, "You're offline").waitForExistence(timeout: 5), "No offline banner on Home")
        XCTAssertTrue(text(app, "Main Account").exists)
        shot("03-home-offline-en-light")
    }
}
