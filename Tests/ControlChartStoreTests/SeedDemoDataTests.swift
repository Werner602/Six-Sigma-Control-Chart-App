import XCTest
@testable import ControlChartStore

/// Verifies the demo-seeding path used by UI tests (`-seedDemoData`).
final class SeedDemoDataTests: XCTestCase {

    func test_seedDemoDataIfEmpty_createsMetricsAndPoints() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        try store.seedDemoDataIfEmpty()

        let metrics = try store.getAllMetrics()
        XCTAssertEqual(metrics.count, 2)

        for metric in metrics {
            let points = try store.getDataPoints(metricID: metric.id)
            XCTAssertEqual(points.count, 14, "\(metric.name) should have 14 points")
            XCTAssertTrue(points.allSatisfy { $0.timestamp != nil }, "seeded points must carry timestamps")
        }
    }

    func test_seedDemoDataIfEmpty_isNoOp_whenMetricsExist() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        _ = try store.createMetric(name: "Existing", unit: "")
        try store.seedDemoDataIfEmpty()

        let metrics = try store.getAllMetrics()
        XCTAssertEqual(metrics.count, 1)
        XCTAssertEqual(metrics[0].name, "Existing")
    }
}
