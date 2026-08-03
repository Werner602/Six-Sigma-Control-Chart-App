import XCTest
@testable import ControlChart

final class ChartCalculationSettingsTests: XCTestCase {

    let values = [10.0, 12.0, 11.0, 9.0, 10.0, 8.0, 7.0, 6.0, 5.0, 4.0]

    func test_allPoints_usesFullDataset() {
        let full = ControlChartEngine.computeIMR(values: values, settings: .init(mode: .all))
        let plain = ControlChartEngine.computeIMR(values: values)
        XCTAssertEqual(full.centreLine, plain.centreLine)
        XCTAssertEqual(full.ucl, plain.ucl)
        XCTAssertEqual(full.lcl, plain.lcl)
        XCTAssertEqual(full.values.count, values.count)
    }

    func test_lastN_usesOnlyRecentPointsForLimits() {
        let settings = ChartCalculationSettings(mode: .lastN, windowSize: 4)
        let result = ControlChartEngine.computeIMR(values: values, settings: settings)

        // Limits from last 4 points (7.0, 6.0, 5.0, 4.0): mean = 5.5
        XCTAssertEqual(result.centreLine, 5.5, accuracy: 0.0001)
        // Plot still shows ALL values
        XCTAssertEqual(result.values.count, values.count)
        // MR chart shows all moving ranges
        XCTAssertEqual(result.movingRanges.count, values.count - 1)
    }

    func test_lastN_clampsWindowToAvailablePoints() {
        let settings = ChartCalculationSettings(mode: .lastN, windowSize: 999)
        let result = ControlChartEngine.computeIMR(values: values, settings: settings)
        let all = ControlChartEngine.computeIMR(values: values)
        XCTAssertEqual(result.centreLine, all.centreLine)
    }

    func test_fromPoint_recalculatesFromChangePoint() {
        // Process change after index 4: limits from 8.0, 7.0, 6.0, 5.0, 4.0
        let settings = ChartCalculationSettings(mode: .fromPoint, windowSize: 5)
        let result = ControlChartEngine.computeIMR(values: values, settings: settings)

        let windowValues = Array(values.dropFirst(5))
        let expectedMean = windowValues.reduce(0, +) / Double(windowValues.count)
        XCTAssertEqual(result.centreLine, expectedMean, accuracy: 0.0001)
        XCTAssertEqual(result.values.count, values.count)
    }

    func test_frozenUsesLockedLimits_forAllPoints() {
        let settings = ChartCalculationSettings(
            mode: .frozen,
            lockedCL: 100,
            lockedUCL: 120,
            lockedLCL: 80
        )
        let result = ControlChartEngine.computeIMR(values: values, settings: settings)

        XCTAssertEqual(result.centreLine, 100)
        XCTAssertEqual(result.ucl, 120)
        XCTAssertEqual(result.lcl, 80)
        // All points plotted against frozen limits
        XCTAssertEqual(result.values.count, values.count)
    }

    func test_settingsJSONRoundTrip() {
        let settings = ChartCalculationSettings(
            mode: .fromPoint,
            windowSize: 7,
            lockedCL: 5.5,
            lockedUCL: 9.9,
            lockedLCL: 1.1
        )
        let json = settings.toJSONString()
        let restored = ChartCalculationSettings.fromJSONString(json)
        XCTAssertEqual(restored, settings)
    }

    func test_emptySettingsJSON_defaultsToAll() {
        let restored = ChartCalculationSettings.fromJSONString("{}")
        XCTAssertEqual(restored, ChartCalculationSettings())
        XCTAssertEqual(restored.mode, .all)
    }
}
