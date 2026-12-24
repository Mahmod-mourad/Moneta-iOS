import XCTest

/// Opening a transaction and writing on it, for the tests of notes with the stand-in and with the mock API.
@MainActor
extension XCTestCase {
    func openTransaction(_ app: XCUIApplication, named name: String = "Blue Bottle") {
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        app.tabBars.buttons.element(boundBy: 1).tap()
        let row = element(app, name)
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No row")
        row.tap()
    }

    func writeNote(_ app: XCUIApplication, note: String, tag: String?, picture: String = "06-editor") {
        let edit = app.buttons["transaction.note.edit"]
        for _ in 0..<6 where !(edit.exists && edit.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "No way to add a note")
        edit.tap()
        let field = app.descendants(matching: .any)["transaction.note.text"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "No editor")
        field.tap()
        field.typeText(note)
        if let tag {
            let tagField = app.textFields["transaction.note.newTag"]
            tagField.tap()
            tagField.typeText(tag)
        }
        shot(picture)
        app.buttons["transaction.note.save"].firstMatch.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "The editor did not close")
    }

    func element(_ app: XCUIApplication, _ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }
}
