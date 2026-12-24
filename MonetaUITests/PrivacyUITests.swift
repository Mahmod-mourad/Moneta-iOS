import XCTest

/// Export and account deletion, against the stand-in server.
@MainActor
final class PrivacyUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func openPrivacy(language: String? = nil, extra: [String] = []) -> XCUIApplication {
        let app = launchSignedIn(extra: extra)
        // Loads the list, so that there are saved rows if the bank goes away later.
        app.tabBars.buttons.element(boundBy: 1).tap()
        sleep(2)
        app.tabBars.buttons.element(boundBy: 3).tap()
        if let language { app.buttons[language].tap() }
        let entry = app.buttons["privacy.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "No Privacy row in Settings")
        reveal(entry, in: app)
        entry.tap()
        return app
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !element.isHittable || element.frame.maxY > app.tabBars.firstMatch.frame.minY {
            app.swipeUp(velocity: .slow)
        }
    }

    private func openDeletion(_ app: XCUIApplication, password: String) {
        let open = app.buttons["privacy.delete.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 10), "No way to delete the account")
        reveal(open, in: app)
        open.tap()
        let field = app.secureTextFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "No password field")
        XCTAssertFalse(app.buttons["privacy.delete.confirm"].isEnabled, "Deleting needs a password")
        field.tap()
        field.typeText(password)
    }

    func testTheExportCanBeShared() {
        let app = openPrivacy()
        shot("11-privacy-en")
        let export = app.buttons["privacy.export"]
        XCTAssertTrue(export.waitForExistence(timeout: 10))
        reveal(export, in: app)
        export.tap()
        let pdf = app.buttons["privacy.share.pdf"]
        XCTAssertTrue(pdf.waitForExistence(timeout: 30), "The export never finished")
        XCTAssertTrue(app.buttons["privacy.share.json"].exists)
        reveal(app.buttons["privacy.share.json"], in: app)
        shot("11-privacy-ready-en")
        // Leaving removes the files, so the way back starts from the beginning.
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["privacy.entry"].tap()
        XCTAssertTrue(app.buttons["privacy.export"].waitForExistence(timeout: 10))
    }

    /// What the screen says when an export is not possible, or is not everything.
    func testAnExportThatIsNotWholeSaysSo() {
        let cases = [
            ("failed", "-standInDown", "The export could not be made."),
            ("incomplete", "-standInUnreadable", "Some accounts or transactions are missing"),
            ("stale", "-standInDownAfterFirstLoad", "The bank could not be reached.")
        ]
        for (name, bank, text) in cases {
            let app = openPrivacy(extra: [bank])
            let export = app.buttons["privacy.export"]
            XCTAssertTrue(export.waitForExistence(timeout: 10))
            reveal(export, in: app)
            export.tap()
            let notice = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
            XCTAssertTrue(notice.waitForExistence(timeout: 30), "\(name): nothing was said")
            XCTAssertEqual(app.buttons["privacy.share.pdf"].exists, name != "failed", name)
            reveal(notice, in: app)
            shot("11-export-\(name)-en")
            app.terminate()
        }
    }

    func testADeletionThatDidNotHappenSaysSo() {
        let cases = [
            ("pending", "deletionWaitsForTransfer", "A transfer is still on its way."),
            ("unconfirmed", "deletionFails", "The bank did not confirm it")
        ]
        for (name, scenario, text) in cases {
            let app = openPrivacy(extra: ["-uiTestingScenario", scenario])
            openDeletion(app, password: "moneta-demo-pass")
            app.buttons["privacy.delete.confirm"].tap()
            let notice = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
            XCTAssertTrue(notice.waitForExistence(timeout: 20), "\(name): nothing was said")
            shot("11-delete-\(name)-en")
            app.terminate()
        }
    }

    func testAWrongPasswordDeletesNothing() {
        let app = openPrivacy()
        openDeletion(app, password: "not-my-password")
        app.buttons["privacy.delete.confirm"].tap()
        let notice = app.staticTexts["The password is wrong. Nothing was deleted."]
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        shot("11-delete-wrong-en")
        app.buttons["Keep my account"].tap()
        XCTAssertTrue(app.buttons["privacy.delete.open"].waitForExistence(timeout: 5), "Still signed in")
    }

    func testDeletingTheAccountEndsAtACleanSignIn() {
        let app = openPrivacy()
        openDeletion(app, password: "moneta-demo-pass")
        shot("11-delete-en")
        app.buttons["privacy.delete.confirm"].tap()
        let email = app.textFields["Email"]
        XCTAssertTrue(email.waitForExistence(timeout: 15), "No sign-in screen")
        XCTAssertNotEqual(email.value as? String, "demo@moneta.test")
        shot("11-delete-done-en")
    }

    func testPrivacyInArabicAndGerman() {
        let languages = [
            ("ar", "العربية", "تجهيز التصدير", "حذف نهائي"),
            ("de", "Deutsch", "Export vorbereiten", "Endgültig löschen")
        ]
        for (name, language, export, delete) in languages {
            let app = openPrivacy(language: language)
            XCTAssertTrue(app.buttons["privacy.export"].waitForExistence(timeout: 10))
            XCTAssertEqual(app.buttons["privacy.export"].label, export)
            shot("11-privacy-\(name)")
            openDeletion(app, password: "x")
            XCTAssertEqual(app.buttons["privacy.delete.confirm"].label, delete)
            shot("11-delete-\(name)")
            app.terminate()
        }
    }
}

/// Takes a picture of what the app switcher shows of an open sheet, for a person to look at. It checks nothing by
/// itself: the switcher shows an image, and its text cannot be read by a test.
@MainActor
final class AppSwitcherUITests: XCTestCase {
    func testPictureOfAnOpenSheetInTheAppSwitcher() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 1).tap()
        let filter = app.buttons["Filter and sort"]
        XCTAssertTrue(filter.waitForExistence(timeout: 10), "No filter button")
        filter.tap()
        XCTAssertTrue(app.staticTexts["All accounts"].firstMatch.waitForExistence(timeout: 5), "No filter sheet")
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let bottom = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.999))
        let middle = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        bottom.press(forDuration: 0.05, thenDragTo: middle, withVelocity: .slow, thenHoldForDuration: 1.5)
        sleep(1)
        shot("11-app-switcher-sheet")
    }
}

/// The same against the real mock API, with the real Keychain and network. Skipped unless `MOCK_API=1` is set, see
/// `MockAPIFlowTests`. The demo person is gone afterwards: restart the mock.
@MainActor
final class MockAPIDeletionTests: XCTestCase {
    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
        continueAfterFailure = false
    }

    func testExportThenDeleteThenTheSignInIsRefused() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        signIn(app)
        XCTAssertTrue(app.staticTexts["Layla Hassan"].waitForExistence(timeout: 15), "Did not reach Home")
        app.tabBars.buttons["Settings"].tap()
        for _ in 0..<5 where !app.buttons["privacy.entry"].isHittable { app.swipeUp() }
        app.buttons["privacy.entry"].tap()
        app.buttons["privacy.export"].tap()
        XCTAssertTrue(app.buttons["privacy.share.json"].waitForExistence(timeout: 60), "No export")
        shot("11-live-export")
        for _ in 0..<5 where !app.buttons["privacy.delete.open"].isHittable { app.swipeUp() }
        app.buttons["privacy.delete.open"].tap()
        app.secureTextFields.firstMatch.tap()
        app.secureTextFields.firstMatch.typeText("moneta-demo-pass")
        app.buttons["privacy.delete.confirm"].tap()
        XCTAssertTrue(app.textFields["Email"].waitForExistence(timeout: 15), "No sign-in screen")
        signIn(app)
        XCTAssertTrue(app.staticTexts["Wrong email or password."].waitForExistence(timeout: 10), "Not deleted")
        shot("11-live-refused")
    }
}
