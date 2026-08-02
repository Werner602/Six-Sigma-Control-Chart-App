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

    // MARK: - Corrupt database recovery

    func test_corruptDatabaseFile_isBackedUp_andFreshDBCreated() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cc-corrupt-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let fileURL = dir.appendingPathComponent("control_chart.duckdb")
        // Write garbage — an unreadable "database"
        try Data("this is not a duckdb file at all".utf8).write(to: fileURL)

        let store = try DuckDBControlChartStore(at: fileURL)
        try store.createTablesIfNeeded()
        _ = try store.createMetric(name: "Recovered", unit: "")

        let metrics = try store.getAllMetrics()
        XCTAssertEqual(metrics.map(\.name), ["Recovered"])

        // The corrupt file must have been moved aside (backup present)
        let backups = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.contains("corrupt") }
        XCTAssertFalse(backups.isEmpty, "expected a corrupt-backup file")
    }
}
