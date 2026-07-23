import XCTest
@testable import ControlChartRendering
@testable import ControlChart

final class ChartLayoutTests: XCTestCase {

    func test_individualsChart_yAxis_spans_from_lcl_to_ucl_with_padding() {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        // CL = 10.4, UCL ≈ 14.39, LCL ≈ 6.41

        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertLessThan(layout.yAxisMin, CGFloat(result.lcl))
        XCTAssertGreaterThan(layout.yAxisMax, CGFloat(result.ucl))
    }

    func test_individualsChart_centreLine_pixel_position() {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertGreaterThanOrEqual(layout.centreLineY, chartRect.minY)
        XCTAssertLessThanOrEqual(layout.centreLineY, chartRect.maxY)
    }

    func test_individualsChart_dataPoints_are_evenly_spaced_horizontally() {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertEqual(layout.dataPointPositions.count, 5)
        let spacing = layout.dataPointPositions[1].x - layout.dataPointPositions[0].x
        XCTAssertEqual(spacing, layout.dataPointPositions[2].x - layout.dataPointPositions[1].x, accuracy: 0.001)
    }

    func test_individualsChart_firstAndLast_points_inset_from_edges() {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertEqual(layout.dataPointPositions[0].x, chartRect.minX + ChartLayout.pointMargin, accuracy: 0.001)
        XCTAssertEqual(layout.dataPointPositions[4].x, chartRect.maxX - ChartLayout.pointMargin, accuracy: 0.001)
    }

    func test_higherValue_maps_to_higher_pixel_y() {
        let values = [10.0, 20.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        // Higher value (20) should be higher on chart → lower CG y
        XCTAssertLessThan(layout.dataPointPositions[1].y, layout.dataPointPositions[0].y)
    }
}
