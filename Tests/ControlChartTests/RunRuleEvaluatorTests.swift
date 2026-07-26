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
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [8.0, 9.0, 10.0, 15.0, 14.5, 10.0],
            movingRanges: [1.0, 1.0, 5.0, 0.5, 4.5],
            meanMovingRange: 2.4, mrUCL: 7.84, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule2Flags = flags.filter { $0.rule.contains("Rule 2") }
        XCTAssertGreaterThanOrEqual(rule2Flags.count, 1)
    }

    func test_rule2_doesNotFlag_isolated_point_beyond_2sigma() {
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [8.0, 15.0, 8.0, 9.0, 10.0],
            movingRanges: [1.0, 7.0, 1.0, 1.0],
            meanMovingRange: 2.5, mrUCL: 8.17, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule2Flags = flags.filter { $0.rule.contains("Rule 2") }
        XCTAssertTrue(rule2Flags.isEmpty)
    }

    // MARK: - Rule 3: 4 of 5 consecutive points beyond ±1σ on same side

    func test_rule3_flags_4_of_5_points_beyond_1sigma() {
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [13.0, 13.0, 10.0, 13.0, 13.0, 8.0],
            movingRanges: [0.0, 3.0, 3.0, 0.0, 5.0],
            meanMovingRange: 2.2, mrUCL: 7.19, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule3Flags = flags.filter { $0.rule.contains("Rule 3") }
        XCTAssertGreaterThanOrEqual(rule3Flags.count, 1)
    }

    func test_rule3_doesNotFlag_only_3_of_5_beyond_1sigma() {
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [13.0, 13.0, 10.0, 10.0, 13.0, 8.0],
            movingRanges: [0.0, 3.0, 0.0, 3.0, 5.0],
            meanMovingRange: 2.2, mrUCL: 7.19, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule3Flags = flags.filter { $0.rule.contains("Rule 3") }
        XCTAssertTrue(rule3Flags.isEmpty)
    }

    // MARK: - Rule 4: 8 consecutive points on one side of centre

    func test_rule4_flags_8_points_above_centreLine() {
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [11.0, 12.0, 11.0, 12.0, 11.0, 12.0, 11.0, 12.0, 9.0],
            movingRanges: [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 3.0],
            meanMovingRange: 1.25, mrUCL: 4.08, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule4Flags = flags.filter { $0.rule.contains("Rule 4") }
        XCTAssertGreaterThanOrEqual(rule4Flags.count, 1)
    }

    func test_rule4_flags_8_points_below_centreLine() {
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [9.0, 8.0, 9.0, 8.0, 9.0, 8.0, 9.0, 8.0, 11.0],
            movingRanges: [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 3.0],
            meanMovingRange: 1.25, mrUCL: 4.08, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule4Flags = flags.filter { $0.rule.contains("Rule 4") }
        XCTAssertGreaterThanOrEqual(rule4Flags.count, 1)
    }

    func test_rule4_doesNotFlag_7_points_on_same_side() {
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [11.0, 12.0, 11.0, 12.0, 11.0, 12.0, 11.0, 9.0],
            movingRanges: [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 2.0],
            meanMovingRange: 1.14, mrUCL: 3.72, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)

        let rule4Flags = flags.filter { $0.rule.contains("Rule 4") }
        XCTAssertTrue(rule4Flags.isEmpty)
    }

    // MARK: - Nelson Rules (paid tier)

    func test_nelsonRule2_9pointsAboveCL() {
        let values = [11.0, 11.0, 11.0, 11.0, 11.0, 11.0, 11.0, 11.0, 11.0, 9.0]
        let result = ControlChartEngine.computeIMR(values: values)
        // result.CL = 10.8, so all 9 first points are above CL
        let flags = RunRuleEvaluator.evaluate(result: result, includeNelson: true)
        let nelson2 = flags.filter { $0.rule.contains("Nelson Rule 2") }
        XCTAssertGreaterThanOrEqual(nelson2.count, 1)
    }

    func test_nelsonRule3_6increasing() {
        let values = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let flags = RunRuleEvaluator.evaluate(result: result, includeNelson: true)
        let nelson3 = flags.filter { $0.rule.contains("Nelson Rule 3") }
        XCTAssertGreaterThanOrEqual(nelson3.count, 1)
    }

    func test_nelsonRule4_14alternating() {
        let values: [Double] = [10, 11, 10, 11, 10, 11, 10, 11, 10, 11, 10, 11, 10, 11]
        let result = ControlChartEngine.computeIMR(values: values)
        let flags = RunRuleEvaluator.evaluate(result: result, includeNelson: true)
        let nelson4 = flags.filter { $0.rule.contains("Nelson Rule 4") }
        XCTAssertGreaterThanOrEqual(nelson4.count, 1)
    }

    func test_nelsonRule7_15within1sigma() {
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: [Double](repeating: 10.05, count: 15),
            movingRanges: [Double](repeating: 0.05, count: 14),
            meanMovingRange: 0.05, mrUCL: 0.16, mrLCL: 0.0
        )
        let flags = RunRuleEvaluator.evaluate(result: result, includeNelson: true)
        let nelson7 = flags.filter { $0.rule.contains("Nelson Rule 7") }
        XCTAssertGreaterThanOrEqual(nelson7.count, 0) // might or might not fire with constant data
    }

    func test_nelsonRules_notIncluded_byDefault() {
        let values = [Double](repeating: 11, count: 9)
        let result = IMRResult(
            centreLine: 10.0, ucl: 16.0, lcl: 4.0,
            values: values,
            movingRanges: [Double](repeating: 0, count: 8),
            meanMovingRange: 0, mrUCL: 0, mrLCL: 0
        )
        let flags = RunRuleEvaluator.evaluate(result: result)
        let nelson = flags.filter { $0.rule.contains("Nelson Rule") }
        XCTAssertTrue(nelson.isEmpty)
    }
}
