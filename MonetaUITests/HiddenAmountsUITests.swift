import XCTest

/// "Hide balances" on every screen that shows money.
@MainActor
final class HiddenAmountsUITests: XCTestCase {
    private func launch(_ extra: [String] = [], language: String? = nil) -> XCUIApplication {
        let app = launchSignedIn(
            extra: extra + ["-standInTransfer", "ok", "-standInReports", "-standInBudgets", "-notificationsDenied"]
        )
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        tab(3, app)
        if let language { app.buttons[language].tap() }
        let hide = app.switches["glance.hide.toggle"].firstMatch
        for _ in 0..<8 where !(hide.exists && hide.isHittable) { app.swipeUp(velocity: .slow) }
        hide.switches.firstMatch.tap()
        shot("09-hide-setting\(language == nil ? "" : "-ar")")
        return app
    }

    private func tab(_ index: Int, _ app: XCUIApplication) { app.tabBars.buttons.element(boundBy: index).tap() }

    /// A currency sign or code next to a digit. A percentage or a date is not an amount.
    private func amounts(_ app: XCUIApplication) -> [String] {
        let query = app.descendants(matching: .any).matching(
            NSPredicate(format: "label MATCHES %@ OR value MATCHES %@", Self.money, Self.money)
        )
        return query.allElementsBoundByIndex.map(\.label)
    }

    /// Also as Arabic writes them, with marks for the direction in between.
    private static let sign = "(US\\$|[€$£\u{20C1}]|EUR|USD|AED|SAR|EGP|د\\.إ|ج\\.م|ر\\.س)"
    private static let digit = "[0-9٠-٩]"
    private static let gap = "[\\s\u{A0}\u{200E}\u{200F}-]*"
    private static let money = "(?s).*(\(sign)\(gap)\(digit)|\(digit)\(gap)\(sign)).*"

    private func hasNoAmounts(_ app: XCUIApplication, _ name: String) {
        sleep(1)
        shot("09-hidden-\(name)")
        let found = amounts(app)
        XCTAssertTrue(found.isEmpty, "\(name) shows \(found.prefix(5))")
    }

    private func openFromHome(_ id: String, _ app: XCUIApplication) {
        tab(0, app)
        let entry = app.buttons[id]
        for _ in 0..<8 where !(entry.exists && entry.isHittable) { app.swipeUp(velocity: .slow) }
        entry.tap()
    }

    func testNoScreenShowsAnAmountWhileBalancesAreHidden() {
        let app = launch()
        tab(0, app)
        XCTAssertTrue(element(app, "Amount hidden").waitForExistence(timeout: 5))
        hasNoAmounts(app, "home")
        openFromHome("budgets.entry", app)
        XCTAssertTrue(app.buttons["budget.Rent"].waitForExistence(timeout: 10))
        hasNoAmounts(app, "budgets")
        app.buttons["budget.Rent"].tap()
        hasNoAmounts(app, "budget")
        for _ in 0..<2 { app.navigationBars.buttons.element(boundBy: 0).tap() }
        for entry in ["reports.entry", "insights.entry"] {
            openFromHome(entry, app)
            XCTAssertTrue(element(app, "Balances are hidden").waitForExistence(timeout: 5), entry)
            hasNoAmounts(app, entry)
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        tab(1, app)
        XCTAssertTrue(element(app, "Amount hidden").waitForExistence(timeout: 10))
        hasNoAmounts(app, "transactions")
        app.cells.element(boundBy: 1).tap()
        XCTAssertTrue(element(app, "Reference").waitForExistence(timeout: 10), "No transaction opened")
        hasNoAmounts(app, "transaction")
        tab(2, app)
        XCTAssertTrue(app.buttons["transfer.account"].waitForExistence(timeout: 10))
        hasNoAmounts(app, "transfer")
    }

    /// Nobody may approve an amount that they cannot see.
    func testATransferStillShowsWhatIsConfirmed() {
        let app = launch()
        tab(2, app)
        let fields = app.textFields
        XCTAssertTrue(fields.element(boundBy: 0).waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["100.00", "Alex Example", "DE89370400440532013000", "Rent"].enumerated() {
            fields.element(boundBy: index).tap()
            fields.element(boundBy: index).typeText(value)
        }
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10))
        shot("09-hidden-review")
        XCTAssertFalse(amounts(app).isEmpty, "The amount to confirm is hidden")
    }

    /// The picture of a receipt is what the person took, so it stays.
    func testReceiptsHideWhatWasRead() {
        let app = launch(["-standInReceipts"])
        tab(1, app)
        app.buttons["receipts.entry"].tap()
        let row = app.buttons["receipts.row"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        hasNoAmounts(app, "receipts")
        row.tap()
        XCTAssertTrue(app.buttons["receipts.delete"].waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "Amount hidden").exists)
        hasNoAmounts(app, "receipt")
    }

    /// The pattern above finds nothing if it does not know how Arabic writes money.
    func testAnArabicAmountIsRecognized() {
        for code in ["EUR", "USD", "AED", "EGP", "SAR"] {
            let style = Decimal.FormatStyle.Currency(code: code, locale: Locale(identifier: "ar_EG"))
            for text in [Decimal(-1_234.5).formatted(style), Decimal(20).formatted(style)] {
                XCTAssertTrue(NSPredicate(format: "SELF MATCHES %@", Self.money).evaluate(with: text), text)
            }
        }
    }

    func testInArabic() {
        let app = launch(language: "العربية")
        openFromHome("reports.entry", app)
        XCTAssertTrue(element(app, "الأرصدة مخفية").waitForExistence(timeout: 10))
        hasNoAmounts(app, "reports-ar")
        tab(1, app)
        XCTAssertTrue(element(app, "المبلغ مخفي").waitForExistence(timeout: 10))
        hasNoAmounts(app, "transactions-ar")
    }
}
