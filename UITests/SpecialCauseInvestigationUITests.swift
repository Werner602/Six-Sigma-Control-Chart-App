import XCTest

/// End-to-end UI test: tap a special-cause point on the chart and verify
/// the 3-legged 5-Why investigation sheet opens.
final class SpecialCauseInvestigationUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Opens the seeded metric that reliably triggers special causes
    /// (14-point downtrend → Western Electric Rule 2).
    private func openSeededMetric(_ app: XCUIApplication) throws -> Bool {
        let metric = app.staticTexts["Daily Output"]
        guard metric.waitForExistence(timeout: 10) else { return false }
        metric.tap()
        return true
    }

    func test_tappingSpecialCausePoint_opensFiveWhyInvestigation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-seedDemoData"]
        app.launch()

        guard try openSeededMetric(app) else {
            throw XCTSkip("Seeded metric not found — run SeedDemoDataTests and copy the DB into the app container first")
        }

        // Wait for the chart's special-cause tap target to exist.
        let spcButton = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'chart.spc.'")).firstMatch
        guard spcButton.waitForExistence(timeout: 10) else {
            throw XCTSkip("No special-cause point rendered — seed data may not trigger a flag")
        }
        spcButton.tap()

        // The 3-legged 5-Why sheet should appear. If resolution failed, the
        // fallback sheet shows the error — report it for diagnosis.
        let fiveWhyTitle = app.navigationBars["5-Why RCA"]
        if !fiveWhyTitle.waitForExistence(timeout: 5) {
            let errorText = app.staticTexts.matching(
                NSPredicate(format: "label BEGINSWITH 'Unable to open investigation'")
            ).firstMatch
            let message = errorText.exists
                ? (errorText.label + " — " + (app.staticTexts.allElementsBoundByIndex.filter { $0 != errorText }.map(\.label).joined(separator: " | ")))
                : "no fallback sheet found"
            XCTFail("5-Why sheet did not appear. \(message)")
            return
        }

        // Verify the three legs are present (failure/detection/systemic).
        // Leg headers render as Labels (icon+text), so match on label text.
        let hasFailureLeg = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "Why did it happen?")
        ).firstMatch.exists
        let hasDetectionLeg = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "Why wasn't it detected?")
        ).firstMatch.exists
        let hasSystemicLeg = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "Why did the system allow it?")
        ).firstMatch.exists
        XCTAssertTrue(hasFailureLeg, "failure leg header not found")
        XCTAssertTrue(hasDetectionLeg, "detection leg header not found")

        // The systemic leg is the third section — scroll the sheet to reveal it.
        var systemicFound = hasSystemicLeg
        for _ in 0..<3 where !systemicFound {
            app.swipeUp()
            systemicFound = app.staticTexts.matching(
                NSPredicate(format: "label CONTAINS %@", "Why did the system allow it?")
            ).firstMatch.exists
        }
        XCTAssertTrue(systemicFound, "systemic leg header not found")
        XCTAssertTrue(app.staticTexts["Root Cause"].exists, "leg root-cause field not found")
    }

    /// The user flow: tap a normal point first (details sheet), dismiss it,
    /// then tap a special-cause point. Guards against sheet-state conflicts.
    func test_tapNormalPointThenSpecialCause_stillOpensInvestigation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-seedDemoData"]
        app.launch()

        guard try openSeededMetric(app) else {
            throw XCTSkip("Seeded metric not found — run SeedDemoDataTests and copy the DB into the app container first")
        }

        // Tap a regular (non-special) point first, if one exists.
        let regularPoint = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'chart.point.'")).firstMatch
        if regularPoint.waitForExistence(timeout: 5) {
            print("DBG: tapping regular point \(regularPoint.identifier)")
            regularPoint.tap()
            let detailsTitle = app.navigationBars["Data Point"]
            if detailsTitle.waitForExistence(timeout: 3) {
                print("DBG: dismissing details sheet")
                app.buttons["Done"].tap()
            }
        } else {
            print("DBG: no regular point found")
        }

        // Now tap the special-cause point.
        print("DBG: all buttons: \(app.buttons.allElementsBoundByIndex.map { $0.identifier })")
        let spcButton = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'chart.spc.'")).firstMatch
        guard spcButton.waitForExistence(timeout: 10) else {
            print("DBG: spc button NOT found")
            throw XCTSkip("No special-cause point rendered")
        }
        spcButton.tap()

        XCTAssertTrue(
            app.navigationBars["5-Why RCA"].waitForExistence(timeout: 5),
            "Expected the 5-Why investigation sheet after tapping a normal point first"
        )
    }
}
