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
    }
}
