import XCTest

final class MonetaUITests: XCTestCase {
    /// The stand-in server in debug builds accepts this account (see `UITestingTransport`).
    private let email = "demo@moneta.test"
    private let password = "moneta-demo-pass"

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    /// Types the demo account into the sign-in screen and taps the button.
    @MainActor
    private func signIn(_ app: XCUIApplication) {
        let emailField = app.textFields["Email"]
        XCTAssertTrue(emailField.waitForExistence(timeout: 10), "No sign-in screen")
        emailField.tap()
        emailField.typeText(email)
        let passwordField = app.secureTextFields["Password"]
        passwordField.tap()
        passwordField.typeText(password)
        app.buttons["Sign in"].tap()
    }

    /// Saves a picture of the screen when `SCREENSHOT_DIR` is set (`TEST_RUNNER_SCREENSHOT_DIR`).
    @MainActor
    private func shot(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
    }

    @MainActor
    private func launchSignedIn() -> XCUIApplication {
        let app = launch()
        signIn(app)
        return app
    }

    @MainActor
    func testSigningInShowsTheProfileOnHome() {
        let app = launchSignedIn()

        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "Did not reach the app after signing in")
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 5), "The profile is not on Home")
    }

    @MainActor
    func testLaunchAndSwitchTabs() {
        let app = launchSignedIn()

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        for name in ["Transactions", "Transfer", "Settings", "Home"] {
            let tab = tabs.buttons[name]
            XCTAssertTrue(tab.exists, "Missing tab \(name)")
            tab.tap()
            XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 5), "No screen for \(name)")
        }
    }

    @MainActor
    func testSwitchingToArabicChangesTheAppWithoutRestart() {
        let app = launchSignedIn()

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons["Settings"].tap()
        app.buttons["العربية"].tap()

        XCTAssertTrue(tabs.buttons["الإعدادات"].waitForExistence(timeout: 5), "Tab bar did not switch to Arabic")
        XCTAssertTrue(tabs.buttons["الرئيسية"].exists)
        shot("13-settings-arabic")
    }

    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        let tab = app.tabBars.firstMatch.buttons["Settings"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "No Settings tab")
        tab.tap()
        XCTAssertTrue(app.staticTexts["Account"].waitForExistence(timeout: 5), "No Account section in Settings")
    }

    @MainActor
    func testLoggingOutReturnsToSignInWithNoBannerAndNoSavedEmail() {
        let app = launchSignedIn()
        openSettings(app)

        app.buttons["Log out"].tap()
        // The confirmation asks first: nothing happens until the person agrees.
        XCTAssertTrue(app.staticTexts["Log out of Moneta?"].waitForExistence(timeout: 5), "No confirmation")
        XCTAssertFalse(app.textFields["Email"].exists, "Logged out before the person agreed")
        let confirm = app.buttons.matching(identifier: "Log out").allElementsBoundByIndex.last
        XCTAssertNotNil(confirm)
        confirm?.tap()

        XCTAssertTrue(app.textFields["Email"].waitForExistence(timeout: 10), "Did not return to sign-in")
        XCTAssertFalse(app.staticTexts["Your session ended. Sign in again."].exists, "A log out is not an expiry")
        XCTAssertEqual(app.textFields["Email"].value as? String, "", "The old email was kept")
    }

    @MainActor
    func testTurningOnTheAppLockSticksAcrossTheScreen() {
        let app = launchSignedIn()
        openSettings(app)

        let lock = app.switches.firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5), "No app lock switch")
        XCTAssertEqual(lock.value as? String, "0")
        lock.tap()
        let on = NSPredicate(format: "value == '1'")
        expectation(for: on, evaluatedWith: lock)
        waitForExpectations(timeout: 5)
        shot("13-settings-lock-on")
    }

    /// Turns the lock on, stays away longer than the timeout, and comes back.
    @MainActor
    func testComingBackAfterThirtySecondsShowsTheLockScreen() {
        let app = launchSignedIn()
        openSettings(app)
        let lock = app.switches.firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
        expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: lock)
        waitForExpectations(timeout: 5)

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 31)
        app.activate()

        XCTAssertTrue(app.staticTexts["Moneta is locked"].waitForExistence(timeout: 10), "Did not lock")
        XCTAssertFalse(app.tabBars.firstMatch.exists, "The app is still there under the lock")
        shot("14-locked")

        app.buttons["Unlock"].tap()
        XCTAssertTrue(app.staticTexts["Account"].waitForExistence(timeout: 5), "Did not come back to Settings")
    }

    @MainActor
    func testAShortTripAwayDoesNotLock() {
        let app = launchSignedIn()
        openSettings(app)
        let lock = app.switches.firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
        expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: lock)
        waitForExpectations(timeout: 5)

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 5)
        app.activate()

        XCTAssertTrue(app.staticTexts["Account"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Moneta is locked"].exists)
    }

    /// The way out for someone who cannot pass the owner check.
    @MainActor
    func testLoggingOutFromTheLockScreenAndSigningInAgainOpensTheApp() {
        let app = launchSignedIn()
        openSettings(app)
        let lock = app.switches.firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
        expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: lock)
        waitForExpectations(timeout: 5)

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 31)
        app.activate()
        XCTAssertTrue(app.staticTexts["Moneta is locked"].waitForExistence(timeout: 10), "Did not lock")
        shot("14-locked-with-logout")

        app.buttons["Log out"].tap()
        XCTAssertTrue(app.staticTexts["Log out of Moneta?"].waitForExistence(timeout: 5), "No confirmation")
        app.buttons.matching(identifier: "Log out").allElementsBoundByIndex.last?.tap()
        XCTAssertTrue(app.textFields["Email"].waitForExistence(timeout: 10), "Did not return to sign-in")

        signIn(app)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "Signing in again did not open the app")
        XCTAssertFalse(app.staticTexts["Moneta is locked"].exists)
    }
}
