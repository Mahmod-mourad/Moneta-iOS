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

    /// The session and the profile were saved the last time, so nobody has to wait for the server (ADR 035).
    @MainActor
    func testWithoutAConnectionTheAppStillOpens() {
        let app = launchStub(scenario: "offlineAtLaunch")

        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "The app did not open")
        XCTAssertTrue(app.staticTexts["Couldn't load your accounts"].waitForExistence(timeout: 20))
        shot("15-offline-at-launch")

        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Log out"].waitForExistence(timeout: 5))
    }

    /// The app was updated from a version that did not save the profile, so it has to ask first.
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

    /// Retrying may never work, so the launch error screen needs another way out.
    @MainActor
    func testLoggingOutFromTheLaunchErrorReturnsToSignIn() {
        let app = launchStub(scenario: "serverDownAtLaunch")
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout: 20))
        shot("17-retry-with-logout")

        app.buttons["Log out"].tap()
        XCTAssertTrue(app.staticTexts["Log out of Moneta?"].waitForExistence(timeout: 5), "No confirmation")
        app.buttons.matching(identifier: "Log out").allElementsBoundByIndex.last?.tap()

        XCTAssertTrue(app.textFields["Email"].waitForExistence(timeout: 10), "Did not return to sign-in")
        XCTAssertFalse(app.staticTexts["Your session ended. Sign in again."].exists)
    }

    @MainActor
    func testAnEmailThatIsNotOneIsRejectedUnderTheField() {
        let app = launchStub()
        let email = app.textFields["Email"]
        XCTAssertTrue(email.waitForExistence(timeout: 10))
        email.tap()
        email.typeText("not-an-email")
        app.secureTextFields["Password"].tap()
        app.secureTextFields["Password"].typeText("x")
        app.buttons["Sign in"].tap()

        XCTAssertTrue(app.staticTexts["Enter a valid email address."].waitForExistence(timeout: 5))
        shot("18-invalid-email")
    }
}
