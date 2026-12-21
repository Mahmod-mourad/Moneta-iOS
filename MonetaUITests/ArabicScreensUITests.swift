import XCTest

/// The module 3 screens in Arabic, against the stand-in server. Run it with the simulator in dark
/// mode to check that too.
@MainActor
final class ArabicScreensUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func element(_ app: XCUIApplication, containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func testHomeListAndFiltersInArabic() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(ar)", "-AppleLocale", "ar_EG"]
        app.launch()
        let email = app.textFields.firstMatch
        XCTAssertTrue(email.waitForExistence(timeout: 10))
        email.tap()
        email.typeText("demo@moneta.test")
        app.secureTextFields.firstMatch.tap()
        app.secureTextFields.firstMatch.typeText("moneta-demo-pass")
        app.buttons["تسجيل الدخول"].tap()
        XCTAssertTrue(element(app, containing: "إجمالي الرصيد").waitForExistence(timeout: 10))
        shot("03-home-ar")
        app.tabBars.buttons["المعاملات"].tap()
        XCTAssertTrue(element(app, containing: "مطاعم").waitForExistence(timeout: 10))
        shot("03-transactions-ar")
        app.buttons["تصفية وترتيب"].tap()
        XCTAssertTrue(element(app, containing: "كل الحسابات").waitForExistence(timeout: 5))
        shot("03-filter-sheet-ar")
    }
}
