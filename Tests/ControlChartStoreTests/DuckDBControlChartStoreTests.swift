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

    func test_chartSettingsJSON_roundTrip() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Limits", unit: "")

        // Fresh metric → default settings
        XCTAssertEqual(try store.getChartSettingsJSON(metricID: metricID), "{}")

        let json = "{\"mode\":\"frozen\",\"windowSize\":0,\"lockedCL\":5,\"lockedUCL\":9,\"lockedLCL\":1}"
        try store.setChartSettingsJSON(metricID: metricID, json: json)
        XCTAssertEqual(try store.getChartSettingsJSON(metricID: metricID), json)
    }

    func test_chartSettingsJSON_survivesReopen() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cc-settings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let fileURL = dir.appendingPathComponent("control_chart.duckdb")

        let metricID: UUID
        do {
            let store = try DuckDBControlChartStore(at: fileURL)
            try store.createTablesIfNeeded()
            metricID = try store.createMetric(name: "Persist", unit: "")
            try store.setChartSettingsJSON(metricID: metricID, json: "{\"mode\":\"lastN\",\"windowSize\":7}")
        }
        // Reopen the file
        let store2 = try DuckDBControlChartStore(at: fileURL)
        try store2.createTablesIfNeeded()
        XCTAssertEqual(try store2.getChartSettingsJSON(metricID: metricID), "{\"mode\":\"lastN\",\"windowSize\":7}")
    }

    // MARK: - Process changes

    func test_processChange_createListDelete() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "PC", unit: "")

        XCTAssertTrue(try store.getProcessChanges(metricID: metricID).isEmpty)

        let id1 = try store.createProcessChange(metricID: metricID, dataPointIndex: 3, note: "New line installed")
        let id2 = try store.createProcessChange(metricID: metricID, dataPointIndex: 8, note: "")

        let changes = try store.getProcessChanges(metricID: metricID)
        XCTAssertEqual(changes.count, 2)
        XCTAssertEqual(changes.map(\.dataPointIndex), [3, 8])
        XCTAssertEqual(changes[0].note, "New line installed")

        try store.deleteProcessChange(id: id1)
        let remaining = try store.getProcessChanges(metricID: metricID)
        XCTAssertEqual(remaining.map(\.id), [id2])
    }
}
