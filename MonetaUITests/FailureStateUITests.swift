import XCTest

/// What the person sees when things go wrong. The stand-in server fails on purpose, so these run
/// without the mock API, on any machine.
final class FailureStateUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAWrongPasswordSaysSoKeepsTheEmailAndClearsThePassword() {
        let app = launchStub()
        signIn(app, password: "not-the-password")

        XCTAssertTrue(app.staticTexts["Wrong email or password."].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["Email"].value as? String, "demo@moneta.test")
        XCTAssertFalse(app.buttons["Sign in"].isEnabled, "The password was not cleared")
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        shot("15-wrong-password")

        signIn(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Could not try again")
    }

    @MainActor
    func testASessionTheServerEndedReturnsToSignInWithABanner() {
        let app = launchSignedIn(scenario: "sessionEndsOnRefresh")
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10))

        pullToRefresh(app)

        XCTAssertTrue(app.staticTexts["Your session ended. Sign in again."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        shot("15-session-ended")

        signIn(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Could not sign in again")
    }

    @MainActor
    func testAServerThatIsDownAtLaunchOffersRetryAndRecovers() {
        let app = launchStub(scenario: "serverDownAtLaunch")

        XCTAssertTrue(app.staticTexts["The server is having trouble. Try again later."].waitForExistence(timeout: 20))
        XCTAssertFalse(app.textFields["Email"].exists, "A server error must not sign the person out")
        shot("15-server-down")

        app.buttons["Try again"].tap()
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Retry did not recover")
    }

    @MainActor
    func testARefreshThatFailsSaysSoAndKeepsTheProfile() {
        let app = launchSignedIn(scenario: "serverFailsOnRefresh")
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10))

        pullToRefresh(app)

        XCTAssertTrue(app.staticTexts["The server is having trouble. Try again later."].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Layla Hassan"].exists, "The old profile should stay")
        shot("16-refresh-failed")
    }
}
