import XCTest

/// Runs the real app against the real mock API (`Moneta-Mock-API`, `npm start`). Nothing here is
/// stubbed: the Keychain, the network and the token refresh are the ones the app ships with.
///
/// These tests are skipped unless the mock is running and `MOCK_API=1` is set:
///
///     TEST_RUNNER_MOCK_API=1 TEST_RUNNER_SCREENSHOT_DIR=/some/folder xcodebuild test ... \
///         -only-testing:MonetaUITests/MockAPIFlowTests
///
/// Run them one at a time, after `xcrun simctl keychain booted reset`, so the saved session of
/// one test does not leak into the next.
final class MockAPIFlowTests: XCTestCase {
    private let server = URL(string: "http://localhost:3000")!
    private var screenshotFolder: String? { ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] }

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
        continueAfterFailure = false
    }

    // MARK: Helpers

    @MainActor
    private func launch(language: String = "en", locale: String = "en_US") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        return app
    }

    @MainActor
    private func signIn(_ app: XCUIApplication, password: String = "moneta-demo-pass") {
        let email = app.textFields["Email"]
        XCTAssertTrue(email.waitForExistence(timeout: 10), "No sign-in screen")
        // After a failed attempt the app keeps the email and clears only the password.
        if (email.value as? String) != "demo@moneta.test" {
            email.tap()
            email.typeText("demo@moneta.test")
        }
        let field = app.secureTextFields["Password"]
        field.tap()
        field.typeText(password)
        app.buttons["Sign in"].tap()
    }

    @MainActor
    private func signInToHome() -> XCUIApplication {
        let app = launch()
        signIn(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Did not reach Home")
        return app
    }

    @MainActor
    private func pullToRefresh(_ app: XCUIApplication) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 1)
    }

    /// Calls one of the mock's `/debug` endpoints.
    @MainActor
    private func debug(_ method: String, _ path: String, json: String? = nil) async throws {
        var request = URLRequest(url: server.appending(path: path))
        request.httpMethod = method
        if let json {
            request.httpBody = Data(json.utf8)
            request.setValue("application/json", forHTTPHeaderField: "content-type")
        }
        let (_, response) = try await URLSession.shared.data(for: request)
        XCTAssertTrue(
            (response as? HTTPURLResponse).map { (200 ... 299).contains($0.statusCode) } ?? false,
            "\(method) \(path)"
        )
    }

    @MainActor
    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let folder = screenshotFolder else { return }
        try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: folder).appending(path: "\(name).png"))
    }

    // MARK: Scenarios

    /// Wrong password, then the right one, then a relaunch that must restore the session from the Keychain.
    /// The app keeps its own language choice, so run these on a fresh install (`simctl uninstall`).
    @MainActor
    func testSignInAndRestoreAfterRelaunch() {
        let app = launch()
        signIn(app, password: "not-the-password")
        XCTAssertTrue(app.staticTexts["Wrong email or password."].waitForExistence(timeout: 10))
        shot("01-wrong-password")

        signIn(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10))
        shot("02-home-signed-in")

        app.terminate()
        let again = launch()
        XCTAssertTrue(again.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Session was not restored")
        XCTAssertFalse(again.textFields["Email"].exists)
    }

    /// Waits past the 2-minute access token life, then asks for the profile. The refresh must be silent.
    @MainActor
    func testTokenRefreshesSilentlyAfterTwoMinutes() async throws {
        let app = signInToHome()
        try await Task.sleep(for: .seconds(125))
        pullToRefresh(app)
        try await Task.sleep(for: .seconds(3))
        XCTAssertTrue(app.staticTexts["Layla Hassan"].exists, "The profile is gone after the refresh")
        XCTAssertFalse(app.textFields["Email"].exists, "The app sent the user to sign-in")
        shot("04-after-two-minutes")
    }

    @MainActor
    func testForcedExpiredAccessTokenRefreshesSilently() async throws {
        let app = signInToHome()
        try await debug("POST", "/debug/expire-access")
        pullToRefresh(app)
        try await Task.sleep(for: .seconds(3))
        XCTAssertTrue(app.staticTexts["Layla Hassan"].exists)
        XCTAssertFalse(app.textFields["Email"].exists)
    }

    @MainActor
    func testEndedSessionReturnsToSignInWithABanner() async throws {
        let app = signInToHome()
        try await debug("POST", "/debug/revoke-refresh")
        try await debug("POST", "/debug/expire-access")
        pullToRefresh(app)
        XCTAssertTrue(app.staticTexts["Your session ended. Sign in again."].waitForExistence(timeout: 15))
        XCTAssertTrue(app.textFields["Email"].exists)
        shot("05-session-ended")

        signIn(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Could not sign in again")
    }

    @MainActor
    func testServerErrorAtLaunchShowsRetryAndRecovers() async throws {
        let first = signInToHome()
        first.terminate()
        try await debug("POST", "/debug/faults", json: #"{"kind":"500","count":-1,"path":"/me"}"#)
        let app = launch()
        XCTAssertTrue(app.staticTexts["The server is having trouble. Try again later."].waitForExistence(timeout: 20))
        shot("06-server-error")

        try await debug("DELETE", "/debug/faults")
        app.buttons["Try again"].tap()
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Retry did not recover")
    }

    @MainActor
    func testTimeoutAtLaunchShowsRetryAndRecovers() async throws {
        let first = signInToHome()
        first.terminate()
        try await debug("POST", "/debug/faults", json: #"{"kind":"timeout","count":-1,"path":"/me"}"#)
        let app = launch()
        XCTAssertTrue(app.staticTexts["The server took too long to answer. Try again."].waitForExistence(timeout: 60))
        shot("07-timeout")

        try await debug("DELETE", "/debug/faults")
        app.buttons["Try again"].tap()
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 15), "Retry did not recover")
    }

    /// Only signs in. The shell stops the mock after this, then runs the offline test.
    @MainActor
    func testSignInOnly() {
        _ = signInToHome()
    }

    /// Needs a saved session and the mock stopped.
    @MainActor
    func testOfflineAtLaunchShowsRetry() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["No connection. Check your internet and try again."]
            .waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Try again"].exists)
        shot("08-offline")
    }

    // MARK: App lock with the simulator's Face ID

    /// The same signal the simulator's Features > Face ID menu sends.
    private func face(matches: Bool) {
        let name = "com.apple.BiometricKit_Sim.pearl.\(matches ? "match" : "nomatch")"
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true
        )
    }

    /// Lets the system prompt come up, then shows it a face.
    @MainActor
    private func answerPrompt(matches: Bool) {
        Thread.sleep(forTimeInterval: 2)
        shot("14-prompt-\(matches ? "match" : "nomatch")")
        face(matches: matches)
        Thread.sleep(forTimeInterval: 2)
    }

    /// Needs Face ID enrolled first:
    /// `xcrun simctl spawn booted notifyutil -s com.apple.BiometricKit.enrollmentChanged 1` and then `-p`.
    @MainActor
    func testAppLockWithFaceID() {
        let app = signInToHome()
        app.tabBars.firstMatch.buttons["Settings"].tap()
        let lock = app.switches.firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
        answerPrompt(matches: true)
        XCTAssertEqual(lock.value as? String, "1", "Face ID did not turn the lock on")

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 31)
        app.activate()
        answerPrompt(matches: false)
        shot("14-after-nomatch")
        let cancel = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "No system dialog after a wrong face")
        cancel.tap()
        XCTAssertTrue(app.staticTexts["Moneta is locked"].waitForExistence(timeout: 10), "A wrong face opened the app")
        shot("14-locked-screen")

        app.buttons["Unlock"].tap()
        answerPrompt(matches: true)
        XCTAssertTrue(app.staticTexts["Account"].waitForExistence(timeout: 10), "The right face did not open the app")

        app.terminate()
        app.launch()
        answerPrompt(matches: true)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Cold launch did not unlock")
    }
}
