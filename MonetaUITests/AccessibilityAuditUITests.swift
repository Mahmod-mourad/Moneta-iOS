import XCTest

/// Runs Apple's accessibility audit on the main screens, in English, Arabic and German, and in English and German with
/// the largest text size: contrast, hit areas, clipped text, missing labels and Dynamic Type. `ScreenAudit` has the
/// rules. Each screen is looked at as it opens and once more after one swipe.
@MainActor
final class AccessibilityAuditUITests: XCTestCase {
    private enum Tab: Int { case home, transactions, transfer, settings }

    override func setUp() {
        continueAfterFailure = true
    }

    /// The system's search bar and the button in it: they stay with one row in the list, and have no name.
    private static let searchBar = [
        ScreenAudit.Excuse(.dynamicType, nil), ScreenAudit.Excuse(.textClipped, nil),
        // Apple's button in the search field, too small on the iPhone 17e.
        ScreenAudit.Excuse(.hitRegion, "Clear text")
    ]

    private func audit(_ app: XCUIApplication, _ screen: String) {
        let slug = screen.lowercased().filter { $0.isLetter || $0.isNumber || $0 == " " }
        shot("audit-" + slug.replacingOccurrences(of: " ", with: "-"))
        ScreenAudit(
            app: app, screen: screen, excuses: screen.hasPrefix("Transactions") ? Self.searchBar : [],
            isArabic: screen.contains("(Arabic)"),
            // "Updated 33 seconds ago" is a second older when the picture is read.
            silentWords: { screen.hasPrefix("Home") && Int($0) != nil && $0.count < 3 }
        ).run()
        // Long screens: look at the part below the fold too.
        if app.scrollViews.firstMatch.exists, !screen.contains("scrolled") {
            app.swipeUp()
            // While the page still moves, the picture and the elements do not fit together.
            sleep(2)
            let range = screen.range(of: "(")
            audit(app, screen.replacingOccurrences(of: "(", with: "scrolled (", range: range))
            app.swipeDown()
        }
    }

    private func open(_ tab: Tab, in app: XCUIApplication) {
        app.tabBars.buttons.element(boundBy: tab.rawValue).tap()
    }

    private func launch(largestText: Bool) -> XCUIApplication {
        let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        let extra = largestText ? large : []
        return launchSignedIn(extra: ["-uiTestingScenario", "ownerAlwaysPasses", "-standInTransfer", "ok"] + extra)
    }

    /// Visits Home, Transactions, the transfer form, its review and its result, then Settings.
    private func auditEveryScreen(_ app: XCUIApplication, _ label: String) {
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "No tab bar")
        // The language is chosen in Settings, so the app may be there.
        open(.home, in: app)
        sleep(2)
        audit(app, "Home (\(label))")
        open(.transactions, in: app)
        sleep(2)
        audit(app, "Transactions (\(label))")
        // One row only, so nothing scrolls under the tab bar.
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("blue\n")
        sleep(2)
        audit(app, "Transactions one row (\(label))")
        open(.transfer, in: app)
        XCTAssertTrue(inputs(app).firstMatch.waitForExistence(timeout: 10), "No transfer form")
        audit(app, "Transfer form (\(label))")
        for (index, value) in ["100.00", "Alex Example", "DE89370400440532013000", "Rent"].enumerated() {
            let field = inputs(app).element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10), "No review screen")
        audit(app, "Transfer review (\(label))")
        app.buttons["transfer.confirm"].tap()
        XCTAssertTrue(app.buttons["transfer.new"].waitForExistence(timeout: 25), "No result screen")
        // The result moves from "being processed" to "completed" on its own. Audit it after that
        // change and its animation, because contrast measured mid-transition is noise.
        let completed = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Transfer completed' OR label CONTAINS 'تم التحويل' "
                + "OR label CONTAINS 'Überweisung abgeschlossen'"))
            .firstMatch
        XCTAssertTrue(completed.waitForExistence(timeout: 25), "The transfer never completed")
        sleep(2)
        audit(app, "Transfer result (\(label))")
        open(.settings, in: app)
        sleep(1)
        audit(app, "Settings (\(label))")
        auditPrivacy(app, label)
    }

    private func auditPrivacy(_ app: XCUIApplication, _ label: String) {
        let privacy = app.buttons["privacy.entry"]
        for _ in 0..<20 where !privacy.isHittable || privacy.frame.maxY > app.tabBars.firstMatch.frame.minY {
            app.swipeUp()
        }
        privacy.tap()
        XCTAssertTrue(app.buttons["privacy.export"].waitForExistence(timeout: 10), "No Privacy screen")
        audit(app, "Privacy (\(label))")
    }

    func testEveryScreenInEnglish() {
        auditEveryScreen(launch(largestText: false), "English")
    }

    func testEveryScreenWithTheLargestText() {
        auditEveryScreen(launch(largestText: true), "largest text")
    }

    func testEveryScreenInArabic() {
        let app = launch(largestText: false)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "No tab bar")
        open(.settings, in: app)
        app.buttons["العربية"].tap()
        auditEveryScreen(app, "Arabic")
    }

    func testEveryScreenInGerman() {
        let app = launch(largestText: false)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "No tab bar")
        open(.settings, in: app)
        app.buttons["Deutsch"].tap()
        auditEveryScreen(app, "German")
    }

    /// The hardest case for the layout: the longest words at the largest size.
    func testEveryScreenInGermanWithTheLargestText() {
        let app = launch(largestText: true)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "No tab bar")
        open(.settings, in: app)
        app.buttons["Deutsch"].tap()
        auditEveryScreen(app, "German, largest text")
    }
}
