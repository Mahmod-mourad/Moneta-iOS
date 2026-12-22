import XCTest

/// The states of the app lock and Log out that need a device or a Keychain that misbehaves.
/// The stand-ins are in `UITestingDevice.swift`.
final class AccountStateUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testWithoutAPasscodeTheSwitchIsDisabledAndSaysWhy() {
        let app = openAccount("noPasscode")
        let lock = app.switches.firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        XCTAssertFalse(lock.isEnabled)
        expect(app, "Set a passcode on this device first", shot: "20-lock-no-passcode")
    }

    @MainActor
    func testAFailedOwnerCheckKeepsTheLockOff() {
        let app = openAccount("ownerAlwaysFails")
        turnOnLock(app)
        expect(app, "The app lock stays off", shot: "20-lock-check-failed")
        XCTAssertEqual(app.switches.firstMatch.value as? String, "0")
    }

    @MainActor
    func testAnUnreadableSettingShowsNoSwitch() {
        let app = openAccount("lockUnreadable")
        expect(app, "read the app lock setting", shot: "20-lock-unreadable")
        XCTAssertFalse(app.switches.firstMatch.exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Tap to try again'")).firstMatch.exists)
        let messages = app.descendants(matching: .staticText)
            .matching(NSPredicate(format: "label CONTAINS 'read the app lock setting'"))
        XCTAssertEqual(messages.count, 0, "The row already says it, so no second message")
    }

    @MainActor
    func testAChoiceThatCannotBeSavedSaysSo() {
        let app = openAccount("lockSaveFails")
        turnOnLock(app)
        expect(app, "save your choice", shot: "20-lock-save-failed")
    }

    @MainActor
    func testALogoutThatCannotRemoveTheSessionSaysSo() {
        let app = openAccount("logoutFails")
        app.buttons["Log out"].tap()
        let buttons = app.buttons.matching(identifier: "Log out")
        XCTAssertTrue(buttons.element(boundBy: 1).waitForExistence(timeout: 5), "No confirmation")
        buttons.element(boundBy: 1).tap()
        expect(app, "log out on this device", shot: "20-logout-failed")
    }

    @MainActor
    func testTheLockScreenSaysTheCheckFailed() {
        let app = lockAfterLeaving("ownerFailsAfterSetup")
        expect(app, "Try again.", shot: "20-locked-check-failed")
    }

    @MainActor
    func testTheLockScreenSaysUnlockingIsNotAvailable() {
        let app = lockAfterLeaving("ownerUnavailableAfterSetup")
        expect(app, "available right now", shot: "20-locked-unavailable")
    }

    // MARK: Helpers

    @MainActor
    private func openAccount(_ scenario: String, extra: [String] = []) -> XCUIApplication {
        let app = launchSignedIn(scenario: scenario, extra: extra)
        let settings = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.staticTexts["Account"].waitForExistence(timeout: 5))
        return app
    }

    /// Taps the switch itself: a tap in the middle of the row does not always flip it.
    @MainActor
    private func turnOnLock(_ app: XCUIApplication) {
        let lock = app.switches.firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout: 5))
        lock.tap()
    }

    @MainActor
    private func lockAfterLeaving(_ scenario: String) -> XCUIApplication {
        // A debug-only launch argument shortens the 30 seconds, so the test does not wait for them.
        let app = openAccount(scenario, extra: ["-appLockSeconds", "2"])
        turnOnLock(app)
        expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: app.switches.firstMatch)
        waitForExpectations(timeout: 5)
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 3)
        app.activate()
        XCTAssertTrue(app.staticTexts["Moneta is locked"].waitForExistence(timeout: 10), "Did not lock")
        return app
    }

    @MainActor
    private func expect(_ app: XCUIApplication, _ text: String, shot name: String) {
        let message = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5), "No message: \(text)")
        shot(name)
    }
}
