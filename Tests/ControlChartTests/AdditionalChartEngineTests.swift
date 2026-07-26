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
        XCTAssertEqual(result.pBar, 0.025, accuracy: 0.001)
        XCTAssertEqual(result.cl, 0.025, accuracy: 0.001)
    }

    func test_pChart_variableSampleSize() {
        let data: [(defect: Int, total: Int)] = [(2, 100), (3, 200), (1, 50)]
        let result = ControlChartEngine.computePChart(data: data)
        XCTAssertEqual(result.pBar, 0.01714, accuracy: 0.001)
        XCTAssertEqual(result.uclValues.count, 3)
        XCTAssertGreaterThan(result.uclValues[0], result.pBar)
    }
}

final class CChartEngineTests: XCTestCase {

    func test_cChart_computesMeanDefects() {
        let defects: [Int] = [3, 5, 2, 4, 3, 6, 2, 4]
        let result = ControlChartEngine.computeCChart(defects: defects.map(Double.init))
        XCTAssertEqual(result.cBar, 3.625, accuracy: 0.001)
        XCTAssertEqual(result.ucl, 9.337, accuracy: 0.001)
        XCTAssertEqual(result.lcl, 0, accuracy: 0.001)
    }
}

final class UChartEngineTests: XCTestCase {

    func test_uChart_computesDefectsPerUnit() {
        let data: [(defects: Int, units: Double)] = [(5, 10), (3, 10), (7, 10), (4, 10)]
        let result = ControlChartEngine.computeUChart(data: data)
        XCTAssertEqual(result.uBar, 0.475, accuracy: 0.001)
    }
}

final class GChartEngineTests: XCTestCase {

    func test_gChart_computesMean() {
        let values: [Double] = [15, 22, 18, 30, 25, 20, 17, 28]
        let result = ControlChartEngine.computeGChart(values: values)
        XCTAssertEqual(result.mean, 21.875, accuracy: 0.001)
    }
}

final class QChartEngineTests: XCTestCase {

    func test_qChart_median_evenCount() {
        let values: [Double] = [10, 12, 11, 9, 10, 13, 10, 11, 12, 10]
        let result = ControlChartEngine.computeQChart(values: values)
        // Sorted: [9,10,10,10,10,11,11,12,12,13] → median = (10+11)/2 = 10.5
        XCTAssertEqual(result.median, 10.5, accuracy: 0.001)
    }

    func test_qChart_limits() {
        let values: [Double] = [10, 12, 11, 9, 10, 13, 10, 11, 12, 10]
        let result = ControlChartEngine.computeQChart(values: values)
        XCTAssertEqual(result.cl, 0)
        XCTAssertEqual(result.ucl, 3)
        XCTAssertEqual(result.lcl, -3)
    }

    func test_qChart_detectsOutlier() {
        // MAD > 0 needed — ensure spread around median
        let values: [Double] = [8, 12, 10, 11, 9, 10, 10, 11, 100]
        let result = ControlChartEngine.computeQChart(values: values)
        let lastQ = result.qValues.last ?? 0
        XCTAssertGreaterThan(lastQ, 3, "Outlier 100 should have Q > +3")
    }

    func test_qChart_constantValues_produceZeroQ() {
        let values: [Double] = [5, 5, 5, 5, 5]
        let result = ControlChartEngine.computeQChart(values: values)
        XCTAssertTrue(result.qValues.allSatisfy { $0 == 0 })
    }
}
