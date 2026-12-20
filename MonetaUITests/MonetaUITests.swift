import XCTest

final class MonetaUITests: XCTestCase {
    @MainActor
    func testLaunchAndSwitchTabs() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        for name in ["Transactions", "Transfer", "Settings", "Home"] {
            let tab = tabs.buttons[name]
            XCTAssertTrue(tab.exists, "Missing tab \(name)")
            tab.tap()
            XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 5), "No screen for \(name)")
        }
    }

    @MainActor
    func testSwitchingToArabicChangesTheAppWithoutRestart() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        tabs.buttons["Settings"].tap()
        app.buttons["العربية"].tap()

        XCTAssertTrue(tabs.buttons["الإعدادات"].waitForExistence(timeout: 5), "Tab bar did not switch to Arabic")
        XCTAssertTrue(tabs.buttons["الرئيسية"].exists)
    }
}
