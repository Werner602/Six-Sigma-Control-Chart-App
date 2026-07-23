import XCTest
@testable import ControlChart

final class ControlChartEngineTests: XCTestCase {

    let sampleData = [10.0, 12.0, 11.0, 9.0, 10.0]

    func test_centreLine_equals_mean_of_data_points() {
        let result = ControlChartEngine.computeIMR(values: sampleData)
        XCTAssertEqual(result.centreLine, 10.4, accuracy: 0.001)
    }

    func test_movingRanges_are_absolute_differences_between_consecutive_values() {
        let result = ControlChartEngine.computeIMR(values: sampleData)
        XCTAssertEqual(result.movingRanges, [2.0, 1.0, 2.0, 1.0])
    }

    func test_meanMovingRange_is_average_of_consecutive_differences() {
        let result = ControlChartEngine.computeIMR(values: sampleData)
        // MRs: [2, 1, 2, 1], mean = 1.5
        XCTAssertEqual(result.meanMovingRange, 1.5, accuracy: 0.001)
    }

    func test_ucl_equals_centreLine_plus_E2_times_meanMR() {
        // E2 = 2.660 for individuals chart
        // CL = 10.4, meanMR = 1.5
        // UCL = 10.4 + 2.660 * 1.5 = 14.390
        let result = ControlChartEngine.computeIMR(values: sampleData)
        XCTAssertEqual(result.ucl, 14.390, accuracy: 0.001)
    }

    func test_lcl_equals_centreLine_minus_E2_times_meanMR() {
        // LCL = 10.4 - 2.660 * 1.5 = 6.410
        let result = ControlChartEngine.computeIMR(values: sampleData)
        XCTAssertEqual(result.lcl, 6.410, accuracy: 0.001)
    }

    func test_lcl_is_capped_at_zero_when_computed_lcl_is_negative() {
        let values = [1.0, 2.0, 1.5, 2.5, 1.0]  // mean = 1.6
        let result = ControlChartEngine.computeIMR(values: values)
        // meanMR: [1, 0.5, 1, 1.5], meanMR = 1.0
        // LCL = 1.6 - 2.660 * 1.0 = -1.060 → capped to 0
        XCTAssertEqual(result.lcl, 0.0, accuracy: 0.001)
    }

    func test_mrUCL_equals_D4_times_meanMR() {
        // D4 = 3.267 for moving range of 2
        // meanMR = 1.5
        // MR_UCL = 3.267 * 1.5 = 4.9005
        let result = ControlChartEngine.computeIMR(values: sampleData)
        XCTAssertEqual(result.mrUCL, 4.9005, accuracy: 0.001)
    }

    func test_mrLCL_is_zero() {
        // D3 = 0 for n=2, so MR_LCL is always 0
        let result = ControlChartEngine.computeIMR(values: sampleData)
        XCTAssertEqual(result.mrLCL, 0.0, accuracy: 0.001)
    }
}
