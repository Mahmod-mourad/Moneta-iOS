import XCTest

/// Runs the real app against the real mock API (`Moneta-Mock-API`, `npm start`). Nothing here is
/// stubbed: the Keychain, the network and the token refresh are the ones the app ships with.
///
/// These tests are skipped unless the mock is running and `MOCK_API=1` is set:
///
///     TEST_RUNNER_MOCK_API=1 TEST_RUNNER_SCREENSHOT_DIR=/some/folder xcodebuild test ... \
///         -only-testing:MonetaUITests/MockAPIFlowTests
///
/// Run them one at a time, after `xcrun simctl uninstall booted com.moneta.app`, so the saved session of
/// one test does not leak into the next.
final class MockAPIFlowTests: XCTestCase {
    private let server = URL(string: "http://localhost:3000")!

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
    private func signInToHome() -> XCUIApplication {
        let app = launch()
        signIn(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Did not reach Home")
        return app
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

    /// A payment made now can only arrive with a token that works, so the session was really renewed.
    @MainActor
    private func expectANewPaymentAfterPulling(_ app: XCUIApplication) async throws {
        let payment = #"{"accountId":"acc_main","category":"Dining","amount":"-7.77"}"#
        try await debug("POST", "/debug/transactions", json: payment)
        pullToRefresh(app)
        app.tabBars.buttons["Transactions"].tap()
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '7.77'")).firstMatch
        if !row.waitForExistence(timeout: 5) { pullToRefresh(app) }
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Nothing new arrived after the token had expired")
        app.tabBars.buttons["Home"].tap()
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
        // The forced-expiry test below covers the same refresh in seconds. This one waits for the
        // real clock, so it only runs when asked: TEST_RUNNER_SLOW_TESTS=1.
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SLOW_TESTS"] == "1", "Set SLOW_TESTS=1")
        let app = signInToHome()
        try await Task.sleep(for: .seconds(125))
        try await expectANewPaymentAfterPulling(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].exists, "The profile is gone after the refresh")
        XCTAssertFalse(app.textFields["Email"].exists, "The app sent the user to sign-in")
        shot("04-after-two-minutes")
    }

    @MainActor
    func testForcedExpiredAccessTokenRefreshesSilently() async throws {
        let app = signInToHome()
        try await debug("POST", "/debug/expire-access")
        try await expectANewPaymentAfterPulling(app)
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

    /// The profile was saved the last time, so the app opens while the server cannot say who this is (ADR 035).
    @MainActor
    func testServerErrorAtLaunchDoesNotKeepThePersonOut() async throws {
        let first = signInToHome()
        first.terminate()
        try await debug("POST", "/debug/faults", json: #"{"kind":"500","count":-1,"path":"/me"}"#)
        let app = launch()
        XCTAssertTrue(app.staticTexts["Main Account"].waitForExistence(timeout: 10), "The app did not open")
        XCTAssertTrue(app.staticTexts["Layla Hassan"].exists)
        shot("06-server-error")
        try await debug("DELETE", "/debug/faults")
    }

    /// The server answers after 30 seconds at the earliest. The accounts have to be there long before.
    @MainActor
    func testASlowServerAtLaunchDoesNotKeepThePersonWaiting() async throws {
        let first = signInToHome()
        first.terminate()
        try await debug("POST", "/debug/faults", json: #"{"kind":"timeout","count":-1}"#)
        let app = launch()
        XCTAssertTrue(app.staticTexts["Main Account"].waitForExistence(timeout: 10), "Waits for the server")
        shot("07-timeout")
        try await debug("DELETE", "/debug/faults")
    }

    /// Only signs in. The shell stops the mock after this, then runs the offline test.
    @MainActor
    func testSignInOnly() {
        let app = signInToHome()
        XCTAssertTrue(app.staticTexts["Main Account"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(app.collectionViews.cells.firstMatch.waitForExistence(timeout: 10), "Nothing to save for later")
    }

    /// Needs the start above, and the mock stopped.
    @MainActor
    func testOfflineAtLaunchShowsTheSavedData() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["Main Account"].waitForExistence(timeout: 10), "The saved accounts are not shown")
        // The phone itself is online, only the bank is gone.
        XCTAssertTrue(app.staticTexts["Can't reach Moneta. Showing saved data."].waitForExistence(timeout: 30))
        shot("08-offline")
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(app.collectionViews.cells.firstMatch.waitForExistence(timeout: 10), "No saved transactions")
        shot("08-offline-transactions")
    }

    // MARK: App lock with the simulator's Face ID

    /// The same signal the simulator's Features > Face ID menu sends.
    private func face(matches: Bool) {
        let name = "com.apple.BiometricKit_Sim.pearl.\(matches ? "match" : "nomatch")"
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true
        )
    }

    /// A face shown before the system asks for one is lost, and a busy simulator asks late. So it is shown again until
    /// the result is there.
    @MainActor
    private func answerPrompt(matches: Bool, until result: XCUIElement) {
        for _ in 0 ..< 5 {
            Thread.sleep(forTimeInterval: 2)
            shot("14-prompt-\(matches ? "match" : "nomatch")")
            face(matches: matches)
            if result.waitForExistence(timeout: 3) { return }
        }
    }

    /// Needs Face ID enrolled first:
    /// `xcrun simctl spawn booted notifyutil -s com.apple.BiometricKit.enrollmentChanged 1` and then `-p`.
    @MainActor
    func testAppLockWithFaceID() {
        let app = signInToHome()
        app.tabBars.firstMatch.buttons["Settings"].tap()
        let lock = appLockSwitch(app)
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
        let isOn = NSPredicate(format: "identifier == 'account.lock.toggle' AND value == '1'")
        answerPrompt(matches: true, until: app.switches.matching(isOn).firstMatch)
        XCTAssertEqual(lock.value as? String, "1", "Face ID did not turn the lock on")

        // The lock needs 30 seconds, counted from when iOS tells the app that it left. That took 3 seconds once.
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 40)
        app.activate()
        let cancel = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Cancel"].firstMatch
        answerPrompt(matches: false, until: cancel)
        shot("14-after-nomatch")
        XCTAssertTrue(cancel.waitForExistence(timeout: 5), "No system dialog after a wrong face")
        cancel.tap()
        XCTAssertTrue(app.staticTexts["Moneta is locked"].waitForExistence(timeout: 10), "A wrong face opened the app")
        shot("14-locked-screen")

        app.buttons["Unlock"].tap()
        answerPrompt(matches: true, until: app.staticTexts["Account"])
        XCTAssertTrue(app.staticTexts["Account"].waitForExistence(timeout: 10), "The right face did not open the app")

        app.terminate()
        app.launch()
        answerPrompt(matches: true, until: app.staticTexts["Layla Hassan"])
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 10), "Cold launch did not unlock")
    }
}
