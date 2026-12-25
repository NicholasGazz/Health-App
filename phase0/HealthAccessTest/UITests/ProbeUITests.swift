import XCTest

@MainActor final class ProbeUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = true
    }

    /// With the entitlement: the sheet appears, and a reading comes back.
    func testEntitledAppShowsSheetAndSample() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertEqual(verdict(app).label, "Ready to test")
        keep("1 Before request")

        app.buttons["request"].tap()
        let turnOnAll = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH[c] 'Turn On All'")).firstMatch
        XCTAssertTrue(turnOnAll.waitForExistence(timeout: 30), "Permission sheet did not appear")
        keep("2 Permission sheet")
        turnOnAll.tap()
        app.buttons["Allow"].firstMatch.tap()

        expectVerdict("Health access works", in: app)
        keep("3 Works")
    }

    /// Without the entitlement: the app explains the failure and does not crash.
    func testStrippedAppReportsBlocked() {
        let app = XCUIApplication(bundleIdentifier: "com.healthaccesstest.probe.stripped")
        app.launch()
        XCTAssertEqual(verdict(app).label, "Health access is blocked")

        app.buttons["request"].tap()
        let error = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Permission sheet. Failed'")).firstMatch
        XCTAssertTrue(error.waitForExistence(timeout: 30))
        XCTAssertEqual(verdict(app).label, "Health access is blocked")
        keep("4 Blocked")
    }

    private func verdict(_ app: XCUIApplication) -> XCUIElement {
        let element = app.staticTexts["verdict"]
        XCTAssertTrue(element.waitForExistence(timeout: 30))
        return element
    }

    private func expectVerdict(_ text: String, in app: XCUIApplication) {
        let match = app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 30), "Expected \(text), found \(verdict(app).label)")
    }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
