import XCTest
@testable import ControlChart

final class XBarREngineTests: XCTestCase {

    func test_xbarR_computesGrandMeanAndMeanRange() {
        let subgroups: [[Double]] = [
            [10, 12, 11, 9, 10],
            [11, 13, 10, 12, 11],
            [9, 10, 11, 10, 9],
        ]
        let result = ControlChartEngine.computeXBarR(subgroups: subgroups)
        // Subgroup means: 10.4, 11.4, 9.8 → grand mean = 10.533
        // Subgroup ranges: 3, 3, 2 → mean range = 2.667
        XCTAssertEqual(result.grandMean, 10.533, accuracy: 0.001)
        XCTAssertEqual(result.meanRange, 2.667, accuracy: 0.001)
    }

    func test_xbarR_controlLimits() {
        let subgroups: [[Double]] = [
            [10, 12, 11, 9, 10],
            [11, 13, 10, 12, 11],
            [9, 10, 11, 10, 9],
        ]
        let result = ControlChartEngine.computeXBarR(subgroups: subgroups)
        // A2 for n=5 = 0.577
        // UCL_X = 10.533 + 0.577 * 2.667 = 12.072
        // LCL_X = 10.533 - 0.577 * 2.667 = 8.995
        // D4 for n=5 = 2.114, D3 for n=5 = 0
        // UCL_R = 2.114 * 2.667 = 5.637
        // LCL_R = 0
        XCTAssertEqual(result.uclX, 12.072, accuracy: 0.001)
        XCTAssertEqual(result.lclX, 8.995, accuracy: 0.001)
        XCTAssertEqual(result.uclR, 5.637, accuracy: 0.001)
        XCTAssertEqual(result.lclR, 0, accuracy: 0.001)
    }
}

final class PChartEngineTests: XCTestCase {

    func test_pChart_computesProportion() {
        let data: [(defect: Int, total: Int)] = [(2, 100), (3, 100), (1, 100), (4, 100)]
        let result = ControlChartEngine.computePChart(data: data)
        // p-bar = (2+3+1+4)/(100+100+100+100) = 10/400 = 0.025
        XCTAssertEqual(result.pBar, 0.025, accuracy: 0.001)
        XCTAssertEqual(result.cl, 0.025, accuracy: 0.001)
    }

    func test_pChart_variableSampleSize() {
        let data: [(defect: Int, total: Int)] = [(2, 100), (3, 200), (1, 50)]
        let result = ControlChartEngine.computePChart(data: data)
        // p-bar = (2+3+1)/(100+200+50) = 6/350 = 0.01714
        // UCL is per-subgroup based on n_i
        XCTAssertEqual(result.pBar, 0.01714, accuracy: 0.001)
        XCTAssertEqual(result.uclValues.count, 3)
        XCTAssertGreaterThan(result.uclValues[0], result.pBar)
    }
}

final class CChartEngineTests: XCTestCase {

    func test_cChart_computesMeanDefects() {
        let defects: [Int] = [3, 5, 2, 4, 3, 6, 2, 4]
        let result = ControlChartEngine.computeCChart(defects: defects.map(Double.init))
        // c-bar = (3+5+2+4+3+6+2+4)/8 = 29/8 = 3.625
        XCTAssertEqual(result.cBar, 3.625, accuracy: 0.001)
        // UCL = 3.625 + 3*sqrt(3.625) = 3.625 + 5.712 = 9.337
        // LCL = max(3.625 - 3*sqrt(3.625), 0) = 0
        XCTAssertEqual(result.ucl, 9.337, accuracy: 0.001)
        XCTAssertEqual(result.lcl, 0, accuracy: 0.001)
    }
}

final class UChartEngineTests: XCTestCase {

    func test_uChart_computesDefectsPerUnit() {
        let data: [(defects: Int, units: Double)] = [(5, 10), (3, 10), (7, 10), (4, 10)]
        let result = ControlChartEngine.computeUChart(data: data)
        // u-bar = (5+3+7+4)/(10+10+10+10) = 19/40 = 0.475
        XCTAssertEqual(result.uBar, 0.475, accuracy: 0.001)
    }
}

final class GChartEngineTests: XCTestCase {

    func test_gChart_computesMean() {
        let values: [Double] = [15, 22, 18, 30, 25, 20, 17, 28]
        let result = ControlChartEngine.computeGChart(values: values)
        // Mean time between events
        XCTAssertEqual(result.mean, 21.875, accuracy: 0.001)
    }
}
