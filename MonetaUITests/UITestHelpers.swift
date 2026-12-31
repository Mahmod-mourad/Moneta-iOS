import XCTest

/// Helpers shared by the UI tests that run against the stand-in server in debug builds
/// (see `UITestingTransport`).
@MainActor
extension XCTestCase {
    /// - Parameter scenario: what the stand-in server does, as a `UITestingScenario` raw value.
    func launchStub(
        scenario: String? = nil, extra: [String] = [], environment: [String: String] = [:]
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + extra
        if let scenario { app.launchArguments += ["-uiTestingScenario", scenario] }
        // `scripts/leaks-sample.sh stacks` sets this so `leaks` can name the code that made a block.
        if ProcessInfo.processInfo.environment["LEAKS_STACKS"] != nil {
            app.launchEnvironment["MallocStackLogging"] = "1"
        }
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launch()
        return app
    }

    /// The way a tap on a push does it: the system hands the link to the app that is open. `XCUIApplication.open` starts
    /// the app again on some versions, and the stand-in bank forgets what was sent.
    func openFromOutside(_ link: String, _ app: XCUIApplication) throws {
        XCUIDevice.shared.system.open(try XCTUnwrap(URL(string: link)))
        let question = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Open"]
        if question.waitForExistence(timeout: 3) { question.tap() }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "The app is not in front")
    }

    /// Types the demo account into the sign-in screen and taps the button.
    func signIn(_ app: XCUIApplication, password: String = "moneta-demo-pass") {
        let emailField = app.textFields["Email"]
        XCTAssertTrue(emailField.waitForExistence(timeout: 10), "No sign-in screen")
        // After a failed attempt or an ended session the email is still there.
        if (emailField.value as? String) != "demo@moneta.test" {
            emailField.tap()
            emailField.typeText("demo@moneta.test")
        }
        let passwordField = app.secureTextFields["Password"]
        passwordField.tap()
        passwordField.typeText(password)
        app.buttons["Sign in"].tap()
    }

    /// "Confirm" is busy until the bank has said that it knows this phone.
    func confirmTransfer(_ app: XCUIApplication) {
        let button = app.buttons["transfer.confirm"]
        XCTAssertTrue(button.waitForExistence(timeout: 15), "No review screen")
        let isReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: button)
        XCTAssertEqual(XCTWaiter().wait(for: [isReady], timeout: 15), .completed, "Confirm never became ready")
        button.tap()
    }

    /// The fields of a form, from top to bottom. At the accessibility text sizes some of them grow to more lines, and
    /// XCUITest calls those text views.
    func inputs(_ app: XCUIApplication) -> XCUIElementQuery {
        let types = [XCUIElement.ElementType.textField, .textView].map(\.rawValue)
        return app.descendants(matching: .any).matching(NSPredicate(format: "elementType IN %@", types))
    }

    func launchSignedIn(
        scenario: String? = nil, extra: [String] = [], environment: [String: String] = [:]
    ) -> XCUIApplication {
        let app = launchStub(scenario: scenario, extra: extra, environment: environment)
        signIn(app)
        return app
    }

    /// Attaches a picture of the screen to the test result, and also saves it to a folder when
    /// `SCREENSHOT_DIR` is set (`TEST_RUNNER_SCREENSHOT_DIR`).
    func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        let png = screenshot.pngRepresentation
        try? png.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
    }

    /// By name, because Settings has more than one switch. Scrolls until the switch is clear of the tab bar.
    func appLockSwitch(_ app: XCUIApplication) -> XCUIElement {
        let lock = app.switches["account.lock.toggle"].firstMatch
        guard lock.waitForExistence(timeout: 5) else { return lock }
        let bar = app.tabBars.firstMatch
        for _ in 0..<6 where bar.exists && lock.frame.maxY > bar.frame.minY { app.swipeUp(velocity: .slow) }
        return lock
    }

    /// Slow and held, so the scroll view counts it as a pull and not a flick.
    func pullToRefresh(_ app: XCUIApplication) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 1)
    }
}
