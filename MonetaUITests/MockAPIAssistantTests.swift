import XCTest

/// The Ask screen and a bank that is not stubbed. With the real backend the words come from a language model, so the
/// tests look for an answer and not for its words. Skipped unless `MOCK_API=1` is set, like `MockAPIFlowTests`.
@MainActor
final class MockAPIAssistantTests: XCTestCase {
    override func setUp() async throws {
        try LiveServer.skipUnlessRunning()
        continueAfterFailure = false
    }

    func testTheBankAnswersAQuestion() {
        let app = openAsk(language: "en", locale: "en_US")
        ask(app, "Compare restaurants in October and November")
        shot("39-live-answer-en")
    }

    func testTheBankAnswersInDarkArabicWithTheLargestText() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let size = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        let app = openAsk(language: "ar", locale: "ar_EG", extra: size)
        ask(app, "ما رأيك في مصروفاتي؟")
        shot("39-live-answer-ar")
    }

    private func openAsk(language: String, locale: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale] + extra
        app.launch()
        let entry = app.buttons["insights.entry"]
        if !entry.waitForExistence(timeout: 8) { signInByPosition(app) }
        XCTAssertTrue(entry.waitForExistence(timeout: 20), "No way to Ask on Home")
        for _ in 0..<6 where !entry.isHittable { app.swipeUp(velocity: .slow) }
        Thread.sleep(forTimeInterval: 1)
        entry.tap()
        return app
    }

    /// The labels are in the language of the app.
    private func signInByPosition(_ app: XCUIApplication) {
        let (email, password) = (app.textFields.firstMatch, app.secureTextFields.firstMatch)
        XCTAssertTrue(email.waitForExistence(timeout: 10), "No sign-in screen")
        email.tap()
        email.typeText("demo@moneta.test")
        password.tap()
        password.typeText("moneta-demo-pass\n")
    }

    private func ask(_ app: XCUIApplication, _ question: String) {
        let field = inputs(app).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "No field")
        field.tap()
        field.typeText(question)
        // On its own, as a person does it. Together with a letter it looks like pasted text to the app.
        Thread.sleep(forTimeInterval: 1)
        field.typeText("\n")
        let send = app.buttons["insights.bank.ask"]
        XCTAssertTrue(send.waitForExistence(timeout: 15), "The bank was not offered")
        for _ in 0..<8 where !send.isHittable { app.swipeUp(velocity: .slow) }
        send.tap()
        XCTAssertTrue(app.staticTexts["insights.bank.words"].waitForExistence(timeout: 120), "No answer")
        XCTAssertFalse(app.staticTexts["insights.bank.problem"].exists, "It says that it went wrong")
    }
}
