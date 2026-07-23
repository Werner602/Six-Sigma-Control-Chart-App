import XCTest
@testable import ControlChart

final class RunRuleEvaluatorTests: XCTestCase {

    // MARK: - Rule 1: Any point beyond ±3σ (UCL/LCL)

    func test_rule1_flags_point_above_UCL() {
        let values = [10.0, 12.0, 11.0, 9.0, 100.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let flags = RunRuleEvaluator.evaluate(result: result)

        XCTAssertEqual(flags.count, 1)
        XCTAssertEqual(flags[0].dataPointIndex, 4)
        XCTAssertEqual(flags[0].value, 100.0, accuracy: 0.001)
        XCTAssertTrue(flags[0].rule.contains("Rule 1"))
    }

    func test_rule1_flags_point_below_LCL() {
        let values = [50.0, 52.0, 51.0, 49.0, 20.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let flags = RunRuleEvaluator.evaluate(result: result)

        XCTAssertEqual(flags.count, 1)
        XCTAssertEqual(flags[0].dataPointIndex, 4)
        XCTAssertEqual(flags[0].value, 20.0, accuracy: 0.001)
        XCTAssertTrue(flags[0].rule.contains("Rule 1"))
    }

    func test_rule1_doesNotFlag_points_within_control_limits() {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let flags = RunRuleEvaluator.evaluate(result: result)

        XCTAssertTrue(flags.isEmpty)
    }

    // MARK: - Rule 2: 2 of 3 consecutive points beyond ±2σ on same side

    func test_rule2_flags_2_of_3_points_beyond_2sigma() {
        // CL = 10.0, sigma = 2.0 → +2σ = 14.0, +3σ/UCL = 16.0
        // Values: [8, 9, 10, 15, 14.5, 10]
        // Indices 3 (15.0) and 4 (14.5) are in Zone A+ (> +2σ at 14.0, < UCL at 16.0)
        // Indices 2,3,4: [10, 15, 14.5] → 2 of 3 beyond +2σ → Rule 2
        let result = IMRResult(
            centreLine: 10.0,
            ucl: 16.0,
            lcl: 4.0,
            values: [8.0, 9.0, 10.0, 15.0, 14.5, 10.0],
            movingRanges: [1.0, 1.0, 5.0, 0.5, 4.5],
            meanMovingRange: 2.4,
            mrUCL: 7.84,
            mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule2Flags = flags.filter { $0.rule.contains("Rule 2") }
        XCTAssertGreaterThanOrEqual(rule2Flags.count, 1)
    }

    func test_rule2_doesNotFlag_isolated_point_beyond_2sigma() {
        // Only 1 point beyond +2σ in any 3-point window
        let result = IMRResult(
            centreLine: 10.0,
            ucl: 16.0,
            lcl: 4.0,
            values: [8.0, 15.0, 8.0, 9.0, 10.0],
            movingRanges: [1.0, 7.0, 1.0, 1.0],
            meanMovingRange: 2.5,
            mrUCL: 8.17,
            mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule2Flags = flags.filter { $0.rule.contains("Rule 2") }
        XCTAssertTrue(rule2Flags.isEmpty)
    }

    // MARK: - Rule 3: 4 of 5 consecutive points beyond ±1σ on same side

    func test_rule3_flags_4_of_5_points_beyond_1sigma() {
        // CL = 10.0, sigma = 2.0 → +1σ = 12.0, -1σ = 8.0
        // Values: [9, 9, 11, 11, 11, 13, 12, 8]
        // Indices 2,3,4,5,6 window: [11, 11, 13, 12, 8]
        // 11 < 12 (not beyond +1σ), 11 < 12 (no), 13 > 12 (yes), 12 = 12 (boundary, yes), 8 = 8 (at -1σ)
        // Actually let me be clearer: +1σ = 12.0, values beyond +1σ are strictly > 12.0
        // Let me use: [13, 13, 10, 13, 13, 8] → window indices 0-4: [13, 13, 10, 13, 13]
        // 4 of 5 are > 12.0 (indices 0,1,3,4) → Rule 3 violation
        let result = IMRResult(
            centreLine: 10.0,
            ucl: 16.0,
            lcl: 4.0,
            values: [13.0, 13.0, 10.0, 13.0, 13.0, 8.0],
            movingRanges: [0.0, 3.0, 3.0, 0.0, 5.0],
            meanMovingRange: 2.2,
            mrUCL: 7.19,
            mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule3Flags = flags.filter { $0.rule.contains("Rule 3") }
        XCTAssertGreaterThanOrEqual(rule3Flags.count, 1)
    }

    func test_rule3_doesNotFlag_only_3_of_5_beyond_1sigma() {
        // Only 3 of 5 beyond +1σ → not enough
        let result = IMRResult(
            centreLine: 10.0,
            ucl: 16.0,
            lcl: 4.0,
            values: [13.0, 13.0, 10.0, 10.0, 13.0, 8.0],
            movingRanges: [0.0, 3.0, 0.0, 3.0, 5.0],
            meanMovingRange: 2.2,
            mrUCL: 7.19,
            mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule3Flags = flags.filter { $0.rule.contains("Rule 3") }
        XCTAssertTrue(rule3Flags.isEmpty)
    }

    // MARK: - Rule 4: 8 consecutive points on one side of centre

    func test_rule4_flags_8_points_above_centreLine() {
        // CL = 10.0, all values > 10.0
        let result = IMRResult(
            centreLine: 10.0,
            ucl: 16.0,
            lcl: 4.0,
            values: [11.0, 12.0, 11.0, 12.0, 11.0, 12.0, 11.0, 12.0, 9.0],
            movingRanges: [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 3.0],
            meanMovingRange: 1.25,
            mrUCL: 4.08,
            mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule4Flags = flags.filter { $0.rule.contains("Rule 4") }
        // Indices 0-7: all above CL (10.0), 8 consecutive → Rule 4
        XCTAssertGreaterThanOrEqual(rule4Flags.count, 1)
    }

    func test_rule4_flags_8_points_below_centreLine() {
        // CL = 10.0, all values < 10.0
        let result = IMRResult(
            centreLine: 10.0,
            ucl: 16.0,
            lcl: 4.0,
            values: [9.0, 8.0, 9.0, 8.0, 9.0, 8.0, 9.0, 8.0, 11.0],
            movingRanges: [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 3.0],
            meanMovingRange: 1.25,
            mrUCL: 4.08,
            mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule4Flags = flags.filter { $0.rule.contains("Rule 4") }
        XCTAssertGreaterThanOrEqual(rule4Flags.count, 1)
    }

    func test_rule4_doesNotFlag_7_points_on_same_side() {
        // Only 7 consecutive points above CL → not enough
        let result = IMRResult(
            centreLine: 10.0,
            ucl: 16.0,
            lcl: 4.0,
            values: [11.0, 12.0, 11.0, 12.0, 11.0, 12.0, 11.0, 9.0],
            movingRanges: [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 2.0],
            meanMovingRange: 1.14,
            mrUCL: 3.72,
            mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule4Flags = flags.filter { $0.rule.contains("Rule 4") }
        XCTAssertTrue(rule4Flags.isEmpty)
    }
}
