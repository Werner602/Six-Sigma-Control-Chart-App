import Foundation
import DuckDB

public struct MetricRecord: Equatable {
    public let id: UUID
    public let name: String
    public let unit: String
    public let chartType: String
    public let createdAt: Foundation.Date
}

public struct DataPointRecord: Equatable {
    public let id: UUID
    public let metricID: UUID
    public let value: Double
    public let timestamp: Foundation.Date?
    public let createdAt: Foundation.Date
}

public enum DuckDBStoreError: Error {
    case connectionFailed
    case queryFailed(String)
    case unexpectedResult
}

let isoFormatter: ISO8601DateFormatter = {
    let fmt = ISO8601DateFormatter()
    fmt.formatOptions = [.withInternetDateTime]
    return fmt
}()

public final class DuckDBControlChartStore {
    private let connection: Connection

    public init(inMemory: Bool) throws {
        let database: Database
        if inMemory {
            database = try Database(store: .inMemory)
        } else {
            let fileURL = URL(fileURLWithPath: "control_chart.duckdb")
            database = try Database(store: .file(at: fileURL))
        }
        self.connection = try database.connect()
    }

    public func createTablesIfNeeded() throws {
        // Use query() instead of execute() for better error reporting
        let sql1 = """
            CREATE TABLE IF NOT EXISTS metrics (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                unit TEXT NOT NULL DEFAULT '',
                chart_type TEXT NOT NULL DEFAULT 'imr',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """
        let _ = try connection.query(sql1)

        let sql2 = """
            CREATE TABLE IF NOT EXISTS data_points (
                id TEXT PRIMARY KEY,
                metric_id TEXT NOT NULL,
                value DOUBLE NOT NULL,
                timestamp TIMESTAMP,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """
        let _ = try connection.query(sql2)
    }



    public func deleteDataPoint(id: UUID) throws {
        let _ = try connection.query("DELETE FROM data_points WHERE id = '\(id.uuidString)'")
    }

    public func deleteMetric(id: UUID) throws {
        let _ = try connection.query("DELETE FROM data_points WHERE metric_id = '\(id.uuidString)'")
        let _ = try connection.query("DELETE FROM metrics WHERE id = '\(id.uuidString)'")
    }

    @discardableResult
    public func createMetric(name: String, unit: String) throws -> UUID {
        let id = UUID()
        try connection.execute("""
            INSERT INTO metrics (id, name, unit, chart_type, created_at)
            VALUES ('\(id.uuidString)', '\(name)', '\(unit)', 'imr', CURRENT_TIMESTAMP)
        """)
        return id
    }

    @discardableResult
    public func createDataPoint(metricID: UUID, value: Double, timestamp: Foundation.Date?) throws -> UUID {
        let id = UUID()
        if let ts = timestamp {
            let tsStr = isoFormatter.string(from: ts)
            try connection.execute("""
                INSERT INTO data_points (id, metric_id, value, timestamp, created_at)
                VALUES ('\(id.uuidString)', '\(metricID.uuidString)', \(value), '\(tsStr)', CURRENT_TIMESTAMP)
            """)
        } else {
            try connection.execute("""
                INSERT INTO data_points (id, metric_id, value, timestamp, created_at)
                VALUES ('\(id.uuidString)', '\(metricID.uuidString)', \(value), NULL, CURRENT_TIMESTAMP)
            """)
        }
        return id
    }

    public func getDataPoints(metricID: UUID) throws -> [DataPointRecord] {
        let result = try connection.query("""
            SELECT id, metric_id, value,
                   strftime(timestamp, '%Y-%m-%dT%H:%M:%S') || 'Z' as timestamp,
                   strftime(created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at
            FROM data_points
            WHERE metric_id = '\(metricID.uuidString)'
            ORDER BY created_at
        """)

        guard result.rowCount > 0 else { return [] }

        let idCol = result[0].cast(to: String.self)
        let metricIdCol = result[1].cast(to: String.self)
        let valueCol = result[2].cast(to: Double.self)
        let timestampCol = result[3].cast(to: String.self)
        let createdAtCol = result[4].cast(to: String.self)

        var points: [DataPointRecord] = []
        for rowIdx in 0..<DBInt(result.rowCount) {
            guard let idStr = idCol[rowIdx], let id = UUID(uuidString: idStr),
                  let metricIdStr = metricIdCol[rowIdx], let metricUUID = UUID(uuidString: metricIdStr),
                  let value = valueCol[rowIdx],
                  let createdAtStr = createdAtCol[rowIdx],
                  let createdAt = isoFormatter.date(from: createdAtStr) else {
                throw DuckDBStoreError.unexpectedResult
            }
            let timestamp: Foundation.Date?
            if let tsStr = timestampCol[rowIdx], !tsStr.isEmpty {
                timestamp = isoFormatter.date(from: tsStr)
            } else {
                timestamp = nil
            }
            points.append(DataPointRecord(
                id: id,
                metricID: metricUUID,
                value: value,
                timestamp: timestamp,
                createdAt: createdAt
            ))
        }
        return points
    }

    /// Parses CSV string and bulk-inserts data points for the given metric.
    @discardableResult
    public func importCSV(metricID: UUID, csvString: String) throws -> Int {
        let rows = try CSVImporter.parse(csvString: csvString)
        for (value, timestamp) in rows {
            try createDataPoint(metricID: metricID, value: value, timestamp: timestamp)
        }
        return rows.count
    }

    public func getAllMetrics() throws -> [MetricRecord] {
        let result = try connection.query("SELECT id, name, unit, chart_type, strftime(created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at FROM metrics ORDER BY created_at")

        guard result.rowCount > 0 else { return [] }

        let idCol = result[0].cast(to: String.self)
        let nameCol = result[1].cast(to: String.self)
        let unitCol = result[2].cast(to: String.self)
        let chartTypeCol = result[3].cast(to: String.self)
        let createdAtCol = result[4].cast(to: String.self)

        var metrics: [MetricRecord] = []
        for rowIdx in 0..<DBInt(result.rowCount) {
            guard let idStr = idCol[rowIdx], let id = UUID(uuidString: idStr),
                  let name = nameCol[rowIdx],
                  let unit = unitCol[rowIdx],
                  let chartType = chartTypeCol[rowIdx],
                  let dateStr = createdAtCol[rowIdx],
                  let createdAt = isoFormatter.date(from: dateStr) else {
                throw DuckDBStoreError.unexpectedResult
            }
            metrics.append(MetricRecord(
                id: id,
                name: name,
                unit: unit,
                chartType: chartType,
                createdAt: createdAt
            ))
        }
        return metrics
    }
}
