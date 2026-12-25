import XCTest

/// Every message the Insights screens can show, with a stand-in model whose state the test chooses.
@MainActor
final class InsightsStatesUITests: XCTestCase {
    private let everyday = "what did my flat cost me"

    func testAnAnswerReadByTheModelSaysSo() {
        let app = open(["-standInModel", "available", "-standInMonths"])
        ask(app, "what did my flat cost me last month")
        expect(app, "AI-generated", "12-state-ai-answer")
        XCTAssertTrue(app.staticTexts["insights.figure"].exists, "No figure")
    }

    func testWhyTheModelCannotHelp() {
        for (state, text) in [
            ("deviceNotEligible", "cannot run"), ("turnedOff", "Apple Intelligence is turned off"),
            ("notReady", "not ready")
        ] {
            let app = open(["-standInModel", state])
            ask(app, everyday)
            expect(app, text, "12-state-\(state)")
            app.terminate()
        }
    }

    func testArabicTheModelDoesNotReadAndATimeOut() {
        let app = open(["-standInModel", "slow"])
        ask(app, "شقتي كلفتني كام")
        expect(app, "does not support this language", "12-state-language")
        app.terminate()
        let slow = open(["-standInModel", "slow"])
        ask(slow, everyday)
        expect(slow, "too long", "12-state-too-long")
    }

    func testNoFigureWhenTheHistoryCannotGiveOne() {
        let empty = open([])
        ask(empty, "how much did I spend on travel in December")
        expect(empty, "No matching transactions", "12-state-nothing")
        empty.terminate()
        let unreadable = open(["-standInUnreadable"])
        ask(unreadable, "how much did I spend in December")
        expect(unreadable, "there is no total to show", "12-state-incomplete")
        XCTAssertFalse(unreadable.staticTexts["insights.figure"].exists, "A total without a row in it")
        unreadable.terminate()
        let down = open(["-standInDown"])
        ask(down, "how much did I spend in December")
        expect(down, "could not be loaded", "12-state-failed")
    }

    func testAnAnswerFromSavedRowsSaysSo() {
        let app = open(["-standInDownAfterFirstLoad"])
        ask(app, "how much did I spend in December")
        XCTAssertTrue(app.staticTexts["insights.figure"].waitForExistence(timeout: 20), "Nothing was loaded first")
        // The transfer form asks for the balances again, and from then on the bank is down.
        app.tabBars.buttons.element(boundBy: 2).tap()
        sleep(3)
        app.tabBars.buttons.element(boundBy: 0).tap()
        app.buttons["insights.ask"].tap()
        expect(app, "Based on saved", "12-state-saved")
        XCTAssertTrue(app.staticTexts["insights.figure"].exists, "No figure from the saved rows")
    }

    func testASuggestionFromTheModelThatCannotBeSaved() {
        let app = launchSignedIn(extra: ["-standInUncategorized", "-standInModel", "available", "-standInSaveFails"])
        app.tabBars.buttons.element(boundBy: 1).tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Blue Bottle Coffee")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No row")
        row.tap()
        let accept = app.buttons["insights.suggestion.accept"]
        XCTAssertTrue(accept.waitForExistence(timeout: 10), "No suggestion")
        expect(app, "AI-generated", "12-state-ai-suggestion")
        accept.tap()
        expect(app, "could not be saved", "12-state-not-saved")
        XCTAssertTrue(accept.exists, "No way to try again")
    }

    private func open(_ extra: [String]) -> XCUIApplication {
        XCUIDevice.shared.appearance = .light
        let app = launchSignedIn(extra: extra)
        let entry = app.buttons["insights.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "No way to Ask on Home")
        for _ in 0..<5 where !entry.isHittable { app.swipeUp() }
        entry.tap()
        return app
    }

    private func ask(_ app: XCUIApplication, _ question: String) {
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(question + "\n")
    }

    private func expect(_ app: XCUIApplication, _ text: String, _ name: String) {
        let found = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 20), "\(name): nothing says \"\(text)\"")
        shot(name)
    }
}
