import XCTest

/// The money has left, and the app is closed before the mock bank says so. Skipped unless `MOCK_API=1` is set, like
/// `MockAPIFlowTests`. Needs Face ID enrolled in the simulator, because the check is the real one here.
@MainActor
final class MockAPITransferTests: XCTestCase {
    private let server = LiveServer.url

    override func setUp() async throws {
        try LiveServer.skipUnlessRunning()
        continueAfterFailure = false
    }

    private func text(_ app: XCUIApplication, _ content: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", content)).firstMatch
    }

    private func transfersAtTheBank() async throws -> Int {
        let (data, _) = try await URLSession.shared.data(from: server.appending(path: "debug/transfers"))
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try XCTUnwrap(body["items"] as? [Any]).count
    }

    private func holdTheNextAnswer(milliseconds: Int) async throws {
        var request = URLRequest(url: server.appending(path: "debug/transfers/next"))
        request.httpMethod = "POST"
        request.httpBody = Data(#"{"outcome":"lost_response","holdMs":\#(milliseconds)}"#.utf8)
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        let (_, response) = try await URLSession.shared.data(for: request)
        XCTAssertTrue((200 ... 299).contains((response as? HTTPURLResponse)?.statusCode ?? 0))
    }

    /// The bank asks for the password once for each new installation.
    private func allowThisPhoneIfAsked(_ app: XCUIApplication) {
        let (submit, confirm) = (app.buttons["transfer.approval.submit"], app.buttons["transfer.confirm"])
        let isReady = NSPredicate { _, _ in submit.exists || (confirm.exists && confirm.isEnabled) }
        let review = XCTNSPredicateExpectation(predicate: isReady, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [review], timeout: 20), .completed, "No review screen")
        guard submit.exists else { return }
        app.secureTextFields["Password"].tap()
        app.secureTextFields["Password"].typeText("moneta-demo-pass")
        submit.tap()
    }

    private func showMatchingFace() {
        // A new install asks first whether Moneta may use Face ID.
        let permission = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons
            .matching(NSPredicate(format: "label IN {'OK', 'Allow'}")).firstMatch
        if permission.waitForExistence(timeout: 3) { permission.tap() }
        Thread.sleep(forTimeInterval: 2)
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName("com.apple.BiometricKit_Sim.pearl.match" as CFString), nil, nil, true
        )
    }

    func testTheAppIsClosedWhileTheMoneyIsOnItsWay() async throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        if app.textFields["Email"].waitForExistence(timeout: 5) { signIn(app) }
        XCTAssertTrue(text(app, "Main Account").waitForExistence(timeout: 15), "Did not reach Home")
        let before = try await transfersAtTheBank()
        try await holdTheNextAnswer(milliseconds: 14000)

        app.tabBars.buttons["Transfer"].tap()
        XCTAssertTrue(app.textFields.element(boundBy: 0).waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["12.34", "Alex Example", "DE89370400440532013000", "Closed"].enumerated() {
            let field = app.textFields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        allowThisPhoneIfAsked(app)
        confirmTransfer(app)
        showMatchingFace()
        XCTAssertTrue(text(app, "Sending your transfer").waitForExistence(timeout: 10), "Nothing was sent")
        app.terminate()

        app.launch()
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 2).waitForExistence(timeout: 15))
        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(text(app, "Transfer completed").waitForExistence(timeout: 40), "The app did not find it")
        XCTAssertTrue(text(app, "Alex Example").exists)
        shot("16-restart-found-live")
        let after = try await transfersAtTheBank()
        XCTAssertEqual(after, before + 1, "The money left more than once, or not at all")
    }
}
