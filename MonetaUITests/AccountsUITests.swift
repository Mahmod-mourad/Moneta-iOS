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
}
