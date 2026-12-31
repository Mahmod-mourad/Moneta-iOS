import XCTest

/// The Ask screen against the stand-in bank. It has 120 Dining rows of 4.50 EUR in December 2026,
/// so the answer is 540.00 and needs older pages to be loaded first.
final class AskUITests: XCTestCase {
    @MainActor
    func testAQuestionAnswersInEnglish() {
        let app = launchSignedIn()
        openAsk(app)
        ask(app, "how much did I spend on restaurants in December", withButton: true)
        XCTAssertFalse(app.keyboards.firstMatch.exists, "The keyboard covers the answer")
        shot("12-ask-en")
    }

    @MainActor
    func testAQuestionAnswersInArabic() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.buttons["العربية"].tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        openAsk(app)
        ask(app, "صرفت كام على المطاعم في ديسمبر")
        shot("12-ask-ar")
    }

    /// The phone cannot read these questions, so the bank's assistant is offered, and nothing is sent before the tap.
    @MainActor
    func testTheBankAnswersWhatThePhoneCannotRead() {
        let app = launchSignedIn()
        openAsk(app)
        for (index, question) in ["Compare restaurants", "Am I over a budget?", "Why?", "Which shops?"].enumerated() {
            type(app, question)
            let send = app.buttons["insights.bank.ask"]
            XCTAssertTrue(send.waitForExistence(timeout: 15), "Not offered: \(question)")
            if index == 0 { shot("39-bank-offer-en") }
            XCTAssertFalse(app.staticTexts["insights.bank.words"].exists, "An answer without a question")
            send.tap()
            XCTAssertTrue(app.staticTexts["insights.bank.words"].waitForExistence(timeout: 15), "No answer")
            let notices = app.descendants(matching: .any).matching(identifier: "insights.notice")
            XCTAssertEqual(notices.count, 0, "It says that it did not understand, above an answer")
            shot("39-bank-answer-\(index)-en")
        }
        type(app, "Are you busy?")
        app.buttons["insights.bank.ask"].tap()
        XCTAssertTrue(app.staticTexts["insights.bank.problem"].waitForExistence(timeout: 15), "No reason")
        XCTAssertTrue(app.buttons["insights.bank.ask"].exists, "No way to ask again")
    }

    @MainActor
    func testTheBankAnswersInArabic() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.buttons["العربية"].tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        openAsk(app)
        type(app, "ما رأيك في مصروفاتي؟")
        shot("39-bank-offer-ar")
        app.buttons["insights.bank.ask"].tap()
        XCTAssertTrue(app.staticTexts["insights.bank.words"].waitForExistence(timeout: 15), "No answer")
        shot("39-bank-answer-ar")
    }

    @MainActor
    private func openAsk(_ app: XCUIApplication) {
        let entry = app.buttons["insights.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "No way to Ask on Home")
        if !entry.isHittable {
            app.swipeUp()
            // A tap on a list that is still moving only stops it.
            Thread.sleep(forTimeInterval: 1)
        }
        entry.tap()
    }

    /// Replaces what the field says, and closes the keyboard.
    @MainActor
    private func type(_ app: XCUIApplication, _ question: String) {
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        while !field.isHittable { app.swipeDown() }
        field.tap()
        let old = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old) + question + "\n")
    }

    @MainActor
    private func ask(_ app: XCUIApplication, _ question: String, withButton: Bool = false) {
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(withButton ? question : question + "\n")
        if withButton { app.buttons["insights.ask"].tap() }
        let figure = app.staticTexts["insights.figure"]
        XCTAssertTrue(figure.waitForExistence(timeout: 15), "No answer")
        XCTAssertTrue(figure.label.contains("540") || figure.label.contains("٥٤٠"), "Wrong total: \(figure.label)")
    }
}
