import XCTest

/// Walks the main screens on made-up data, and keeps a picture of each for review.
@MainActor final class ScreenTests: XCTestCase {
    private var app: XCUIApplication!
    private var look = ""

    override func setUp() async throws { continueAfterFailure = true }
    override func tearDown() async throws { XCUIDevice.shared.appearance = .light }

    func testWelcome() {
        app = XCUIApplication()
        app.launchArguments = ["-testWelcome"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Your health, made clear"].waitForExistence(timeout: 30))
        keep("Welcome")
        tap(app.buttons["Get started"])
        XCTAssertTrue(app.staticTexts["Allow access to Apple Health"].waitForExistence(timeout: 10))
        keep("Access")
        tap(app.buttons["Use an export file instead"])
        XCTAssertTrue(app.buttons["Choose export.xml"].waitForExistence(timeout: 10))
        keep("Import")
    }

    func testLight() { walk("Light") }
    func testDark() { XCUIDevice.shared.appearance = .dark; walk("Dark") }
    func testLargestText() { start("Large text", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]); firstTab(); if openMetric() {
            keep("Detail")
            let label = app.staticTexts["Sample data. None of this is yours."].firstMatch
            XCTAssertGreaterThanOrEqual(label.frame.minX, 0, "The screen is wider than the phone")
            guidance(); back()
        }; browse() }

    /// Apple's own check for clipped text, contrast, small targets and missing labels. What it finds is listed, not failed, so it can be reviewed.
    func testAccessibilityAudit() throws {
        start("Audit")
        var found: [String] = []
        func audit(_ screen: String) throws {
            try app.performAccessibilityAudit { issue in
                found.append("\(screen): \(issue.compactDescription) | \(issue.element?.label ?? "no element")")
                return true
            }
        }
        try audit("First tab")
        if openMetric() { try audit("Detail"); back() }
        openBrowse()
        try audit("Browse")
        tap(app.buttons["Settings"])
        try audit("Settings")
        let note = XCTAttachment(string: found.joined(separator: "\n"))
        note.name = "Accessibility audit"
        note.lifetime = .keepAlways
        add(note)
    }

    func testLaunchSpeed() {
        measure(metrics: [XCTApplicationLaunchMetric()]) { let app = XCUIApplication(); app.launchArguments = ["-sample"]; app.launch() }
    }

    // MARK: Steps

    private func start(_ name: String, _ more: [String] = []) {
        look = name
        app = XCUIApplication()
        app.launchArguments = ["-sample"] + more
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Browse"].waitForExistence(timeout: 60), "The tabs did not appear")
        // Four made-up years are read on the first launch.
        let sample = app.staticTexts["Sample data. None of this is yours."].firstMatch
        XCTAssertTrue(sample.waitForExistence(timeout: 60), "Sample data is not labelled")
        _ = app.progressIndicators.firstMatch.waitForNonExistence(timeout: 90)
    }

    private func walk(_ name: String) {
        start(name, name == "Dark" ? ["-testDark"] : [])
        firstTab()
        if openMetric() {
            keep("Detail")
            for period in ["Day", "1 year"] { tap(app.buttons[period].firstMatch); keep("Detail, \(period.lowercased())") }
            app.swipeUp(); keep("Detail, trends")
            app.swipeUp(); keep("Detail, meaning")
            guidance()
            back()
        }
        tap(app.tabBars.buttons["Heart"])
        tap(app.buttons["metric-card.allDayHRV"].firstMatch)
        XCTAssertTrue(app.navigationBars["All-day HRV"].waitForExistence(timeout: 10))
        keep("All-day HRV")
        tap(app.buttons["Overnight HRV"].firstMatch)
        XCTAssertTrue(app.navigationBars["Overnight HRV"].waitForExistence(timeout: 10))
        back()
        tap(app.tabBars.buttons["Health Age"])
        XCTAssertTrue(app.navigationBars["Health Age"].waitForExistence(timeout: 10))
        let tabs = app.tabBars.buttons.allElementsBoundByIndex.map { $0.label }
        for tab in tabs where tab != "Browse" { app.tabBars.buttons[tab].tap(); keep("Tab, \(tab)"); app.swipeUp(); keep("Tab, \(tab), lower") }
        browse()
        tap(app.buttons["browse.healthAge"]); keep("Health Age"); back()
        open("Sleep score"); keep("Sleep score"); back()
        open("Readiness"); keep("Readiness"); back()
        tap(app.buttons["Settings"]); keep("Settings"); app.swipeUp(); keep("Settings, lower")
        open("Weekly report"); keep("Weekly report"); back()
        open("Backup and restore"); keep("Backup"); back()
    }

    /// Every guideline for a metric, and the long explanation.
    private func guidance() {
        open("What raises or lowers it"); app.swipeUp(); keep("Detail, what changes it")
        open("Read it all on one page"); keep("About"); app.swipeUp(); keep("About, changes"); app.swipeUp(); app.swipeUp(); keep("About, guidelines")
        back()
        for _ in 0..<24 where !app.buttons["guidelines"].isHittable { app.swipeDown() }
        tap(app.buttons["guidelines"]); keep("Guidelines"); app.swipeUp(); keep("Guidelines, more")
        open("All sources"); keep("Sources")
        tap(app.buttons["sources.Sleep"]); keep("Sources, sleep"); back(); back()
        tap(app.buttons["Done"])
    }

    private func firstTab() { app.tabBars.buttons["Today"].tap(); keep("First tab"); app.swipeUp(); keep("First tab, lower"); app.swipeDown(); app.swipeDown() }
    private func openBrowse() { app.tabBars.buttons["Browse"].tap() }
    private func browse() { openBrowse(); keep("Browse") }

    private func openMetric() -> Bool {
        app.tabBars.buttons["Today"].tap()
        let card = app.buttons["metric-card.sleep"].firstMatch
        guard card.waitForExistence(timeout: 15) else { XCTFail("No sleep card on the first tab"); return false }
        card.tap()
        let opened = app.buttons["Options"].waitForExistence(timeout: 10)
        XCTAssertTrue(opened, "The sleep screen did not open")
        return opened
    }
    private func open(_ name: String) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        for _ in 0..<14 where !row.isHittable { app.swipeUp() }
        tap(row)
    }
    private func tap(_ element: XCUIElement) { XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing: \(element)"); if element.exists { element.tap() } }
    private func back() { app.navigationBars.buttons.firstMatch.tap() }

    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = look.isEmpty ? name : "\(look), \(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
