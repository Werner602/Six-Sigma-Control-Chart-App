import XCTest
@testable import ControlChartStore

final class DuckDBControlChartStoreTests: XCTestCase {

    let noTimestamp: Foundation.Date? = nil

    func test_createAndRetrieveMetric() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()

        let id = try store.createMetric(name: "Milk Yield", unit: "litres")
        let metrics = try store.getAllMetrics()

        XCTAssertEqual(metrics.count, 1)
        XCTAssertEqual(metrics[0].name, "Milk Yield")
        XCTAssertEqual(metrics[0].unit, "litres")
        XCTAssertEqual(metrics[0].id, id)
    }

    func test_getAllMetrics_returnsEmpty_whenNoMetrics() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()

        let metrics = try store.getAllMetrics()
        XCTAssertTrue(metrics.isEmpty)
    }

    func test_createMultipleMetrics() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()

        let id1 = try store.createMetric(name: "Yield", unit: "kg")
        let id2 = try store.createMetric(name: "Temperature", unit: "°C")
        let id3 = try store.createMetric(name: "pH", unit: "")

        let metrics = try store.getAllMetrics()
        XCTAssertEqual(metrics.count, 3)
        XCTAssertEqual(metrics[0].name, "Yield")
        XCTAssertEqual(metrics[1].name, "Temperature")
        XCTAssertEqual(metrics[2].name, "pH")
    }

    func test_createAndRetrieveDataPoints() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()

        let metricID = try store.createMetric(name: "Milk Yield", unit: "litres")

        let dp1 = try store.createDataPoint(metricID: metricID, value: 10.5, timestamp: noTimestamp)
        let dp2 = try store.createDataPoint(metricID: metricID, value: 12.0, timestamp: noTimestamp)
        let dp3 = try store.createDataPoint(metricID: metricID, value: 11.2, timestamp: noTimestamp)

        XCTAssertNotEqual(dp1, dp2)
        XCTAssertNotEqual(dp2, dp3)

        let allPoints = try store.getDataPoints(metricID: metricID)
        XCTAssertEqual(allPoints.count, 3)
        XCTAssertEqual(allPoints[0].value, 10.5, accuracy: 0.001)
        XCTAssertEqual(allPoints[1].value, 12.0, accuracy: 0.001)
        XCTAssertEqual(allPoints[2].value, 11.2, accuracy: 0.001)
    }

    func test_getDataPoints_returnsEmpty_forMetricWithNoData() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()

        let metricID = try store.createMetric(name: "Empty", unit: "")
        let points = try store.getDataPoints(metricID: metricID)

        XCTAssertTrue(points.isEmpty)
    }
}
