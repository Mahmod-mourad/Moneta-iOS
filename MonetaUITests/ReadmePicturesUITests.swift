import XCTest

/// The pictures in the README, with the history of the "Moneta Demo" scheme.
@MainActor
final class ReadmePicturesUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
    }

    private func text(_ app: XCUIApplication, _ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func launch(_ transfer: String) -> XCUIApplication {
        launchSignedIn(extra: ["-standInDemo", "-uiTestingScenario", "ownerAlwaysPasses", "-standInTransfer", transfer])
    }

    /// Scrolls until the button is clear of the tab bar.
    private func openFromHome(_ app: XCUIApplication, _ identifier: String) {
        let entry = app.buttons[identifier]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "No \(identifier) on Home")
        let bar = app.tabBars.firstMatch
        for _ in 0 ..< 6 where !entry.isHittable || entry.frame.maxY > bar.frame.minY {
            app.swipeUp()
        }
        // A tap on a list that is still moving only stops it.
        sleep(1)
        entry.tap()
    }

    func testHomeTransactionsAndALostAnswer() {
        let app = launch("unknownForever")
        XCTAssertTrue(text(app, "Main Account").waitForExistence(timeout: 15), "No accounts")
        sleep(2)
        shot("readme-home")
        app.tabBars.buttons["Transactions"].tap()
        let shops = NSPredicate(format: "label CONTAINS 'REWE' OR label CONTAINS 'Lidl' OR label CONTAINS 'BVG'")
        XCTAssertTrue(
            app.descendants(matching: .any).matching(shops).firstMatch.waitForExistence(timeout: 15),
            "Not the history of the demo"
        )
        sleep(1)
        shot("readme-transactions")
        app.tabBars.buttons["Transfer"].tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["85.00", "Omar Saleh", "DE89370400440532013000", "Dinner"].enumerated() {
            let field = app.textFields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10), "No review")
        sleep(1)
        shot("readme-review")
        app.buttons["transfer.confirm"].tap()
        XCTAssertTrue(text(app, "Check status").waitForExistence(timeout: 40), "The outcome is known")
        shot("readme-unknown")
    }

    func testBudgets() {
        let app = launch("ok")
        openFromHome(app, "budgets.entry")
        XCTAssertTrue(app.buttons["budget.Transport"].waitForExistence(timeout: 15), "No budgets")
        sleep(2)
        shot("readme-budgets")
    }

    func testAQuestionAboutSpending() {
        let app = launch("ok")
        openFromHome(app, "insights.entry")
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), "No question field")
        field.tap()
        field.typeText("how much did I spend on groceries last month")
        app.buttons["insights.ask"].tap()
        XCTAssertTrue(app.staticTexts["insights.figure"].waitForExistence(timeout: 30), "No answer")
        sleep(2)
        shot("readme-ask")
    }

    func testAReceiptIsRead() {
        let sample = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "docs/samples/receipt-markt-eur.jpg")
        let app = launchSignedIn(extra: ["-standInDemo"], environment: ["RECEIPT_IMAGE": sample.path])
        app.tabBars.buttons["Transactions"].tap()
        let entry = app.buttons["receipts.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "No way to the receipts")
        entry.tap()
        let add = app.buttons["receipts.add"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let choice = app.buttons["receipts.sample"]
        XCTAssertTrue(choice.waitForExistence(timeout: 10))
        choice.tap()
        XCTAssertTrue(app.buttons["receipts.save"].waitForExistence(timeout: 30), "It was not read")
        sleep(2)
        shot("readme-receipt")
    }

    /// In dark mode as well, so one picture shows both.
    func testAReportInArabic() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = launch("ok")
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.buttons["العربية"].tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        openFromHome(app, "reports.entry")
        sleep(4)
        shot("readme-report-ar")
    }
}
