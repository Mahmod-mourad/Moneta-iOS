import XCTest

/// Budgets with the stand-in server: 30 rows each of groceries (62.35), dining (18.90), transport (7.20) and rent
/// (95.00), all in this month.
@MainActor
final class BudgetsUITests: XCTestCase {
    private func open(_ extra: [String] = [], language: String? = nil) -> XCUIApplication {
        let app = launchSignedIn(extra: ["-standInMixed"] + extra)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        if let language {
            app.tabBars.buttons.element(boundBy: 3).tap()
            app.buttons[language].tap()
            app.tabBars.buttons.element(boundBy: 0).tap()
        }
        let entry = app.buttons["budgets.entry"]
        for _ in 0..<8 where !(entry.exists && entry.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "Home does not lead to budgets")
        entry.tap()
        return app
    }

    func testMakingABudgetShowsWhatIsLeftAndChecksTheLimit() {
        let app = open(["-notificationsDenied"])
        XCTAssertTrue(element(app, "No budgets yet").waitForExistence(timeout: 10))
        shot("07-empty")
        app.buttons["New budget"].firstMatch.tap()
        let save = app.buttons["budget.save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5), "No editor")
        save.tap()
        XCTAssertTrue(element(app, "Enter a limit").waitForExistence(timeout: 5), "An empty limit was taken")
        let limit = app.textFields["budget.limit"]
        limit.tap()
        // Dining is the first category. 567.00 of it is spent.
        limit.typeText("630")
        shot("07-editor")
        audit(app, "new budget")
        save.tap()
        let row = app.buttons["budget.Dining"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The budget is not in the list")
        XCTAssertTrue(row.label.contains("90%"), row.label)
        XCTAssertTrue(row.label.contains("Close to the limit"), row.label)
        XCTAssertTrue(element(app, "Notifications for Moneta are off").exists, "Denied alerts are not explained")
        XCTAssertTrue(app.buttons["budgets.alerts.openSettings"].exists)
        shot("07-denied")
    }

    func testALinkOpensItsBudgetAndItsTransactions() throws {
        let app = open(["-standInBudgets", "-notificationsDenied"])
        XCTAssertTrue(app.buttons["budget.Rent"].waitForExistence(timeout: 10))
        shot("07-list")
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.open(try XCTUnwrap(URL(string: "moneta://budgets/Transport")))
        let transactions = app.buttons["budget.transactions"]
        if !transactions.waitForExistence(timeout: 10) {
            // `open` starts the app again on some versions. Then the link waits behind the sign-in.
            signIn(app)
        }
        XCTAssertTrue(transactions.waitForExistence(timeout: 15), "The link did not open the budget")
        XCTAssertTrue(app.navigationBars["Transport"].exists)
        shot("07-detail")
        transactions.tap()
        XCTAssertTrue(element(app, "Shop 2").waitForExistence(timeout: 10), "No transactions")
        XCTAssertFalse(element(app, "Blue Bottle").exists, "Other categories are shown too")
        shot("07-transactions")
    }

    func testARefusedChangeCanBeUndone() {
        let app = open(["-standInBudgets", "-standInRefusesBudgets", "-notificationsDenied"])
        let row = app.buttons["budget.Transport"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        app.buttons["budget.edit"].tap()
        let limit = app.textFields["budget.limit"]
        XCTAssertTrue(limit.waitForExistence(timeout: 5))
        limit.tap()
        limit.typeText("5")
        app.buttons["budget.save"].firstMatch.tap()
        let undo = app.buttons["Undo my change"]
        XCTAssertTrue(undo.waitForExistence(timeout: 10), "Nothing says that the bank refused it")
        shot("07-refused")
        undo.tap()
        XCTAssertTrue(element(app, "of €900.00").waitForExistence(timeout: 5), "The bank's budget is not back")
    }

    /// The question belongs to UIKit, which does not follow the language of the app by itself (ADR 003).
    func testRemovingABudgetAsksFirst() {
        let app = open(["-standInBudgets", "-notificationsDenied"], language: "Deutsch")
        app.buttons["budget.Transport"].tap()
        app.buttons["budget.edit"].tap()
        let remove = app.buttons["budget.remove"]
        for _ in 0..<4 where !(remove.exists && remove.isHittable) { app.swipeUp(velocity: .slow) }
        remove.tap()
        let question = app.alerts.firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 5), "It was removed without a question")
        shot("07-remove-de")
        XCTAssertTrue(question.buttons["Abbrechen"].exists, question.debugDescription)
        question.buttons["Budget entfernen"].tap()
        XCTAssertTrue(element(app, "Hier gibt es kein Budget").waitForExistence(timeout: 10), "It was not removed")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["budget.Rent"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["budget.Transport"].exists, "The budget is still there")
    }

    func testATitleOnScreenFollowsTheLanguage() {
        let app = open(["-standInBudgets", "-notificationsDenied"])
        XCTAssertTrue(app.navigationBars["Budgets"].waitForExistence(timeout: 10))
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.buttons["العربية"].tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        let title = app.navigationBars["الميزانيات"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), app.navigationBars.debugDescription)
    }

    func testAlertChoicesStay() {
        let app = open(["-standInBudgets", "-notificationsDenied"])
        app.buttons["budgets.alerts"].tap()
        let quiet = app.switches["budgets.quiet"].firstMatch
        XCTAssertTrue(quiet.waitForExistence(timeout: 5))
        quiet.switches.firstMatch.tap()
        XCTAssertTrue(element(app, "Until").waitForExistence(timeout: 5), "No times to choose")
        shot("07-alert-settings")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["budgets.alerts"].tap()
        XCTAssertTrue(element(app, "Until").waitForExistence(timeout: 5), "The choice was forgotten")
    }

    func testBudgetsWithoutTheBankSayThatTheyWait() {
        let app = open(["-standInBudgetsDown", "-notificationsDenied"])
        app.buttons["New budget"].firstMatch.tap()
        let limit = app.textFields["budget.limit"]
        XCTAssertTrue(limit.waitForExistence(timeout: 5))
        limit.tap()
        limit.typeText("100")
        app.buttons["budget.save"].firstMatch.tap()
        let row = app.buttons["budget.Dining"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(row.label.contains("Waiting to be sent"), row.label)
        XCTAssertTrue(row.label.contains("over the limit"), row.label)
        shot("07-waiting")
    }

    func testInArabic() { look("ar", language: "العربية") }
    func testInGerman() { look("de", language: "Deutsch") }
    func testInDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        look("dark")
    }

    func testWithTheLargestText() {
        look("large", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    private func look(_ name: String, language: String? = nil, extra: [String] = []) {
        continueAfterFailure = true
        let app = open(["-standInBudgets", "-notificationsDenied"] + extra, language: language)
        let row = app.buttons["budget.Transport"]
        XCTAssertTrue(app.buttons["budgets.alerts.openSettings"].waitForExistence(timeout: 10))
        shot("07-list-\(name)")
        audit(app, "list \(name)")
        app.swipeUp()
        shot("07-list-\(name)-2")
        for _ in 0..<12 where !(row.exists && row.isHittable) { app.swipeUp(velocity: .slow) }
        row.tap()
        sleep(1)
        shot("07-detail-\(name)")
        audit(app, "detail \(name)")
        let edit = app.buttons["budget.edit"]
        for _ in 0..<6 where !(edit.exists && edit.isHittable) { app.swipeUp(velocity: .slow) }
        edit.tap()
        XCTAssertTrue(app.textFields["budget.limit"].waitForExistence(timeout: 5))
        shot("07-editor-\(name)")
        audit(app, "editor \(name)")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["budgets.alerts"].tap()
        sleep(1)
        shot("07-alerts-\(name)")
        audit(app, "alerts \(name)")
    }

    /// As in `SyncUITests`: the audit says that text does not grow, and the picture with the largest text shows that it
    /// does. It calls two German sentences clipped that the pictures show whole.
    private func isSeenInThePictures(_ issue: XCUIAccessibilityAuditIssue, _ label: String) -> Bool {
        issue.auditType == .dynamicType || issue.element == nil
            || (issue.auditType == .textClipped
                && ["Mitteilungen für Moneta sind aus", "Jeder Hinweis kommt"].contains { label.hasPrefix($0) })
    }

    /// Contrast and clipping are not counted for what is half under a bar, see `AccessibilityAuditUITests`.
    private func audit(_ app: XCUIApplication, _ name: String) {
        let bars = [app.tabBars.firstMatch.frame, app.navigationBars.firstMatch.frame]
            .map { $0.insetBy(dx: 0, dy: -30) }
        do {
            try app.performAccessibilityAudit { issue in
                let label = issue.element?.label ?? "?"
                let frame = issue.element?.frame ?? .zero
                let covered = bars.contains { $0.intersects(frame) } || issue.element?.isHittable == false
                let ignored = covered && (issue.auditType == .contrast || issue.auditType == .textClipped)
                    || self.isSeenInThePictures(issue, label)
                print("AUDIT\(ignored ? "-SUPPRESSED" : "")|budgets \(name)|\(issue.compactDescription)|\(label)")
                if !ignored { XCTFail("\(name): \(issue.compactDescription): \(label)") }
                return true
            }
        } catch {
            XCTFail("The audit could not run: \(error)")
        }
    }
}
