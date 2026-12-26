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
