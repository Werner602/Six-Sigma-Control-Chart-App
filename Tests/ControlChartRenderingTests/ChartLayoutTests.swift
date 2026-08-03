import XCTest
@testable import ControlChartRendering
@testable import ControlChart

final class ChartLayoutTests: XCTestCase {

    let sampleValues = [10.0, 12.0, 11.0, 9.0, 10.0]
    let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)

    var individualsCount: Int { sampleValues.count }

    func test_yAxis_spans_from_lcl_to_ucl_with_padding() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertLessThan(layout.yAxisMin, CGFloat(result.lcl))
        XCTAssertGreaterThan(layout.yAxisMax, CGFloat(result.ucl))
    }

    func test_centreLine_pixel_within_chart() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertGreaterThanOrEqual(layout.centreLineY, chartRect.minY)
        XCTAssertLessThanOrEqual(layout.centreLineY, chartRect.maxY)
    }

    func test_dataPoints_evenly_spaced() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertEqual(layout.dataPointPositions.count, 5)
        let spacing = layout.dataPointPositions[1].x - layout.dataPointPositions[0].x
        XCTAssertEqual(spacing, layout.dataPointPositions[2].x - layout.dataPointPositions[1].x, accuracy: 0.001)
    }

    func test_firstAndLast_points_inset_from_edges() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertEqual(layout.dataPointPositions[0].x, chartRect.minX + ChartLayout.pointMargin, accuracy: 0.001)
        XCTAssertEqual(layout.dataPointPositions[4].x, chartRect.maxX - ChartLayout.pointMargin, accuracy: 0.001)
    }

    func test_higherValue_maps_to_higher_on_chart() {
        let result = ControlChartEngine.computeIMR(values: [10.0, 20.0])
        let layout = ChartLayout(result: result, chartRect: chartRect)

        XCTAssertLessThan(layout.dataPointPositions[1].y, layout.dataPointPositions[0].y)
    }

    // MARK: - Control Limits

    func test_uclY_is_above_centreLineY() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        // UCL is higher value → higher on chart → lower CG y
        XCTAssertLessThan(layout.uclY, layout.centreLineY)
    }

    func test_lclY_is_below_centreLineY() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        // LCL is lower value → lower on chart → higher CG y
        XCTAssertGreaterThan(layout.lclY, layout.centreLineY)
    }

    // MARK: - Zone Boundaries

    func test_zoneBoundaries_are_ordered_correctly() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        // Top to bottom: +3σ (UCL), +2σ, +1σ, CL, -1σ, -2σ, -3σ (LCL)
        // In CG: lower y = higher on screen
        XCTAssertLessThan(layout.zoneY(.plus3sigma), layout.zoneY(.plus2sigma))
        XCTAssertLessThan(layout.zoneY(.plus2sigma), layout.zoneY(.plus1sigma))
        XCTAssertLessThan(layout.zoneY(.plus1sigma), layout.centreLineY)
        XCTAssertGreaterThan(layout.zoneY(.minus1sigma), layout.centreLineY)
        XCTAssertGreaterThan(layout.zoneY(.minus2sigma), layout.zoneY(.minus1sigma))
        XCTAssertGreaterThan(layout.zoneY(.minus3sigma), layout.zoneY(.minus2sigma))
    }

    // MARK: - Zone Rects

    func test_zoneRects_fill_chart_width() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        for zone in ChartZone.allCases {
            let rect = layout.zoneRect(zone)
            XCTAssertEqual(rect.origin.x, chartRect.origin.x)
            XCTAssertEqual(rect.width, chartRect.width)
        }
    }

    func test_zoneRects_cover_full_chart_height() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        let allZones = ChartZone.allCases
        let topY = layout.zoneRect(allZones[0]).minY
        let bottomY = layout.zoneRect(allZones[allZones.count - 1]).maxY
        XCTAssertEqual(topY, chartRect.minY)
        XCTAssertEqual(bottomY, chartRect.maxY)
    }

    // MARK: - MR Chart Layout

    func test_mrLayout_yAxis_starts_at_zero() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let mrRect = CGRect(x: 60, y: 170, width: 240, height: 80)
        let mrLayout = MRLayout(result: result, chartRect: mrRect, individualsDataPointCount: individualsCount)

        XCTAssertEqual(mrLayout.yAxisMin, 0, accuracy: 0.001)
        XCTAssertGreaterThan(mrLayout.yAxisMax, CGFloat(result.mrUCL))
    }

    func test_mrLayout_points_at_midpoints_between_individuals_points() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)
        let mrRect = CGRect(x: 60, y: 170, width: 240, height: 80)

        let layout = ChartLayout(result: result, chartRect: chartRect)
        let mrLayout = MRLayout(result: result, chartRect: mrRect, individualsDataPointCount: individualsCount)

        // MR has n-1 points (midpoints between n individuals points)
        XCTAssertEqual(mrLayout.dataPointPositions.count, layout.dataPointPositions.count - 1)
        for i in 0..<mrLayout.dataPointPositions.count {
            let expectedMidX = (layout.dataPointPositions[i].x + layout.dataPointPositions[i + 1].x) / 2
            XCTAssertEqual(mrLayout.dataPointPositions[i].x, expectedMidX, accuracy: 0.001)
        }
    }

    // MARK: - Time-based x positioning

    func test_timestamps_space_points_proportionally_to_time() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)

        // Five points at day 0, 1, 2, 5, 5+ (uneven gaps)
        let day: TimeInterval = 86_400
        let t0 = Date(timeIntervalSince1970: day * 100)
        let timestamps: [Date?] = [
            t0,
            t0.addingTimeInterval(day),
            t0.addingTimeInterval(day * 2),
            t0.addingTimeInterval(day * 5),
            t0.addingTimeInterval(day * 8),
        ]

        let layout = ChartLayout(result: result, chartRect: chartRect, timestamps: timestamps)

        XCTAssertEqual(layout.dataPointPositions.count, 5)
        let x0 = layout.dataPointPositions[0].x
        let x1 = layout.dataPointPositions[1].x
        let x2 = layout.dataPointPositions[2].x
        let x4 = layout.dataPointPositions[4].x

        // x1 should be 1/8 of the way between x0 and x4 (day 1 of 8)
        XCTAssertEqual((x1 - x0) / (x4 - x0), 1.0 / 8.0, accuracy: 0.001)
        // x2 at day 2 of 8
        XCTAssertEqual((x2 - x0) / (x4 - x0), 2.0 / 8.0, accuracy: 0.001)
        // timeFractions are non-nil
        XCTAssertNotNil(layout.timeFractions)
    }

    func test_missing_timestamps_fall_back_to_even_spacing() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)

        // All-nil timestamps -> even spacing, no time fractions
        let layout = ChartLayout(result: result, chartRect: chartRect, timestamps: [nil, nil, nil, nil, nil])
        XCTAssertNil(layout.timeFractions)

        let spacing = layout.dataPointPositions[1].x - layout.dataPointPositions[0].x
        XCTAssertEqual(layout.dataPointPositions[2].x - layout.dataPointPositions[1].x, spacing, accuracy: 0.001)
    }

    func test_identical_timestamps_fall_back_to_even_spacing() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)

        // Same timestamp for all -> no span -> even spacing
        let t = Date()
        let layout = ChartLayout(result: result, chartRect: chartRect, timestamps: [t, t, t, t, t])
        XCTAssertNil(layout.timeFractions)
    }

    func test_mrLayout_alignsWith_timeSpacedIndividuals() {
        let result = ControlChartEngine.computeIMR(values: sampleValues)
        let chartRect = CGRect(x: 60, y: 10, width: 240, height: 140)
        let mrRect = CGRect(x: 60, y: 170, width: 240, height: 80)

        let day: TimeInterval = 86_400
        let t0 = Date(timeIntervalSince1970: day * 100)
        let timestamps: [Date?] = [
            t0,
            t0.addingTimeInterval(day),
            t0.addingTimeInterval(day * 3),
            t0.addingTimeInterval(day * 4),
            t0.addingTimeInterval(day * 9),
        ]

        let layout = ChartLayout(result: result, chartRect: chartRect, timestamps: timestamps)
        let mrLayout = MRLayout(
            result: result,
            chartRect: mrRect,
            individualsDataPointCount: sampleValues.count,
            timestamps: timestamps
        )

        // MR[i] midpoint must sit halfway between individuals points i and i+1
        for i in 0..<mrLayout.dataPointPositions.count {
            let expectedMid = (layout.dataPointPositions[i].x + layout.dataPointPositions[i + 1].x) / 2
            XCTAssertEqual(mrLayout.dataPointPositions[i].x, expectedMid, accuracy: 0.001)
        }
    }
}
