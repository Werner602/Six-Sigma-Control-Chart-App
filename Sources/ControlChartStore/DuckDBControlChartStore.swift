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

public enum SpecialCauseStatus: String, Equatable {
    case open
    case closed
}

public struct SpecialCauseRecord: Equatable {
    public let id: UUID
    public let spcID: String
    public let metricID: UUID
    public let dataPointID: UUID
    public let ruleViolated: String
    public let status: SpecialCauseStatus
    public let createdAt: Foundation.Date
}

public enum InvestigationTier: String, Equatable {
    case fiveWhy = "5-why"
    case dmaic = "dmaic"
}

public struct InvestigationRecord: Equatable {
    public let id: UUID
    public let specialCauseID: UUID
    public let tier: InvestigationTier
    public let content: String
    public let isComplete: Bool
    public let createdAt: Foundation.Date
    public let updatedAt: Foundation.Date
}

/// A search-list row: investigation joined with its special cause and metric.
public struct InvestigationSummary: Equatable, Identifiable {
    public let investigationID: UUID
    public let specialCauseID: UUID
    public let spcID: String
    public let metricID: UUID
    public let metricName: String
    public let rule: String
    public let isComplete: Bool
    public let createdAt: Foundation.Date
    public let updatedAt: Foundation.Date
    public let content: String

    public var id: UUID { investigationID }
}

public struct NoteRecord: Equatable {
    public let id: UUID
    public let dataPointID: UUID
    public let text: String
    public let createdAt: Foundation.Date
}

/// A logged process change: limits are re-calculated from this point onward.
public struct ProcessChangeRecord: Equatable, Identifiable {
    public let id: UUID
    public let metricID: UUID
    public let dataPointIndex: Int
    public let note: String
    public let createdAt: Foundation.Date
}

public enum DuckDBStoreError: Error {
    case connectionFailed
    case queryFailed(String)
    case unexpectedResult
}

public let isoFormatter: ISO8601DateFormatter = {
    let fmt = ISO8601DateFormatter()
    fmt.formatOptions = [.withInternetDateTime]
    return fmt
}()

public final class DuckDBControlChartStore {
    private let connection: Connection

    /// Resolves the on-disk database location.
    /// - iOS/macOS app sandbox: Documents directory (writable, user-visible).
    /// - Command-line / SPM executable (macOS): current working directory.
    public static func defaultDatabaseURL() -> URL {
        #if os(iOS)
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("control_chart.duckdb")
        #else
        if let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
            return appSupport.appendingPathComponent("control_chart.duckdb")
        }
        return URL(fileURLWithPath: "control_chart.duckdb")
        #endif
    }

    public init(inMemory: Bool) throws {
        let database: Database
        if inMemory {
            database = try Database(store: .inMemory)
        } else {
            database = try Self.openDatabase(at: Self.defaultDatabaseURL())
        }
        self.connection = try database.connect()
    }

    /// Opens the store at an explicit file URL (used by seeding and tests).
    public init(at fileURL: URL) throws {
        let database = try Self.openDatabase(at: fileURL)
        self.connection = try database.connect()
    }

    /// Opens a database file, recovering from corrupt/incompatible files by
    /// moving them aside (timestamped backup) and creating a fresh database.
    private static func openDatabase(at fileURL: URL) throws -> Database {
        do {
            return try Database(store: .file(at: fileURL))
        } catch {
            // Never brick the app on a bad DB file: keep a backup, start fresh.
            backupCorruptDatabase(at: fileURL)
            return try Database(store: .file(at: fileURL))
        }
    }

    /// Renames a database that failed to open (plus its WAL) to a timestamped
    /// backup so a fresh database can be created in its place.
    static func backupCorruptDatabase(at fileURL: URL) {
        let fm = FileManager.default
        let stamp = Int(Date().timeIntervalSince1970)
        let backupBase = fileURL.deletingLastPathComponent()
            .appendingPathComponent("\(fileURL.deletingPathExtension().lastPathComponent)-corrupt-\(stamp)")

        for suffix in ["", ".wal", ".tmp"] {
            let src = URL(fileURLWithPath: fileURL.path + suffix)
            let dst = URL(fileURLWithPath: backupBase.path + suffix)
            if fm.fileExists(atPath: src.path) {
                try? fm.moveItem(at: src, to: dst)
            }
        }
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
        // Migration: settings column for control-limit calculation (older DBs lack it).
        // DuckDB does not support constraints on added columns — NULL is handled by the reader.
        let _ = try connection.query("ALTER TABLE metrics ADD COLUMN IF NOT EXISTS settings TEXT")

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

        let sql3 = """
            CREATE TABLE IF NOT EXISTS special_causes (
                id TEXT PRIMARY KEY,
                spc_id TEXT NOT NULL,
                metric_id TEXT NOT NULL,
                data_point_id TEXT NOT NULL,
                rule_violated TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'open',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """
        let _ = try connection.query(sql3)

        let sql4 = """
            CREATE TABLE IF NOT EXISTS investigations (
                id TEXT PRIMARY KEY,
                special_cause_id TEXT NOT NULL,
                tier TEXT NOT NULL,
                content TEXT NOT NULL DEFAULT '{}',
                is_complete BOOLEAN NOT NULL DEFAULT false,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """
        let _ = try connection.query(sql4)

        let sql5 = """
            CREATE TABLE IF NOT EXISTS notes (
                id TEXT PRIMARY KEY,
                data_point_id TEXT NOT NULL,
                text TEXT NOT NULL,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """
        let _ = try connection.query(sql5)

        let sql6 = """
            CREATE TABLE IF NOT EXISTS process_changes (
                id TEXT PRIMARY KEY,
                metric_id TEXT NOT NULL,
                data_point_index INTEGER NOT NULL,
                note TEXT NOT NULL DEFAULT '',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """
        let _ = try connection.query(sql6)
    }



    public func deleteDataPoint(id: UUID) throws {
        let _ = try connection.query("DELETE FROM data_points WHERE id = '\(id.uuidString)'")
    }

    public func deleteMetric(id: UUID) throws {
        let _ = try connection.query("DELETE FROM data_points WHERE metric_id = '\(id.uuidString)'")
        let _ = try connection.query("DELETE FROM metrics WHERE id = '\(id.uuidString)'")
    }

    /// Seeds two demo metrics with data that reliably triggers special causes.
    /// No-op when metrics already exist. Used by UI tests and demo mode
    /// (launch with `-seedDemoData`).
    public func seedDemoDataIfEmpty() throws {
        guard try metricCount() == 0 else { return }

        // Metric 1: 14-point downtrend (triggers Rule 2 — run on one side)
        let metricID = try createMetric(name: "Daily Output", unit: "units")
        let day: TimeInterval = 86_400
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)
        let downTrend = [10.0, 9.8, 9.5, 9.2, 8.8, 8.4, 8.0, 7.5, 7.0, 6.2, 5.5, 4.8, 4.0, 3.2]
        for (i, v) in downTrend.enumerated() {
            try createDataPoint(metricID: metricID, value: v, timestamp: t0.addingTimeInterval(day * Double(i)))
        }

        // Metric 2: spikes beyond limits (triggers Rule 1)
        let metricID2 = try createMetric(name: "Reject Rate", unit: "%")
        let spikes = [2.0, 2.1, 1.9, 2.0, 8.5, 2.2, 2.0, 1.8, 2.1, 2.3, 2.0, 9.0, 1.9, 2.2]
        for (i, v) in spikes.enumerated() {
            try createDataPoint(metricID: metricID2, value: v, timestamp: t0.addingTimeInterval(day * Double(i)))
        }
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

    public func metricCount() throws -> Int {
        let result = try connection.query("SELECT COUNT(*) as cnt FROM metrics")
        guard result.rowCount > 0 else { return 0 }
        return result[0].cast(to: Int.self)[0] ?? 0
    }

    // MARK: - Chart calculation settings

    public func getChartSettingsJSON(metricID: UUID) throws -> String {
        let result = try connection.query("SELECT settings FROM metrics WHERE id = '\(metricID.uuidString)'")
        guard result.rowCount > 0 else { return "{}" }
        return result[0].cast(to: String.self)[0] ?? "{}"
    }

    public func setChartSettingsJSON(metricID: UUID, json: String) throws {
        let escaped = json.replacingOccurrences(of: "'", with: "''")
        let _ = try connection.query("UPDATE metrics SET settings = '\(escaped)' WHERE id = '\(metricID.uuidString)'")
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

    // MARK: - Special Causes

    @discardableResult
    public func createSpecialCause(metricID: UUID, dataPointID: UUID, ruleViolated: String) throws -> UUID {
        let id = UUID()
        let spcID = String(format: "SPC%05d", try nextSPCNumber())
        let _ = try connection.query("""
            INSERT INTO special_causes (id, spc_id, metric_id, data_point_id, rule_violated, status)
            VALUES ('\(id.uuidString)', '\(spcID)', '\(metricID.uuidString)', '\(dataPointID.uuidString)', '\(ruleViolated)', 'open')
        """)
        return id
    }

    public func getSpecialCauses(metricID: UUID, status: SpecialCauseStatus? = nil) throws -> [SpecialCauseRecord] {
        var sql = "SELECT id, spc_id, metric_id, data_point_id, rule_violated, status, strftime(created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at FROM special_causes WHERE metric_id = '\(metricID.uuidString)'"
        if let s = status {
            sql += " AND status = '\(s.rawValue)'"
        }
        sql += " ORDER BY created_at"

        let result = try connection.query(sql)
        guard result.rowCount > 0 else { return [] }

        let idCol = result[0].cast(to: String.self)
        let spcIdCol = result[1].cast(to: String.self)
        let metricIdCol = result[2].cast(to: String.self)
        let dpIdCol = result[3].cast(to: String.self)
        let ruleCol = result[4].cast(to: String.self)
        let statusCol = result[5].cast(to: String.self)
        let createdAtCol = result[6].cast(to: String.self)

        var records: [SpecialCauseRecord] = []
        for rowIdx in 0..<DBInt(result.rowCount) {
            guard let idStr = idCol[rowIdx], let id = UUID(uuidString: idStr),
                  let spc = spcIdCol[rowIdx],
                  let midStr = metricIdCol[rowIdx], let mid = UUID(uuidString: midStr),
                  let didStr = dpIdCol[rowIdx], let did = UUID(uuidString: didStr),
                  let rule = ruleCol[rowIdx],
                  let st = statusCol[rowIdx], let statusEnum = SpecialCauseStatus(rawValue: st),
                  let dateStr = createdAtCol[rowIdx], let date = isoFormatter.date(from: dateStr) else {
                throw DuckDBStoreError.unexpectedResult
            }
            records.append(SpecialCauseRecord(id: id, spcID: spc, metricID: mid, dataPointID: did, ruleViolated: rule, status: statusEnum, createdAt: date))
        }
        return records
    }

    public func closeSpecialCause(id: UUID) throws {
        let _ = try connection.query("UPDATE special_causes SET status = 'closed' WHERE id = '\(id.uuidString)'")
    }

    private func nextSPCNumber() throws -> Int {
        let result = try connection.query("SELECT COALESCE(MAX(CAST(SUBSTRING(spc_id, 4) AS INTEGER)), 0) + 1 FROM special_causes")
        guard result.rowCount > 0 else { return 1 }
        let col = result[0].cast(to: Int.self)
        return col[0] ?? 1
    }

    // MARK: - Investigations

    @discardableResult
    public func createInvestigation(specialCauseID: UUID, tier: InvestigationTier, content: String) throws -> UUID {
        let id = UUID()
        let _ = try connection.query("""
            INSERT INTO investigations (id, special_cause_id, tier, content, is_complete)
            VALUES ('\(id.uuidString)', '\(specialCauseID.uuidString)', '\(tier.rawValue)', '\(content)', false)
        """)
        return id
    }

    public func getInvestigation(specialCauseID: UUID) throws -> InvestigationRecord? {
        let result = try connection.query("""
            SELECT id, special_cause_id, tier, content, is_complete,
                   strftime(created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at,
                   strftime(updated_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as updated_at
            FROM investigations WHERE special_cause_id = '\(specialCauseID.uuidString)'
        """)
        guard result.rowCount > 0 else { return nil }

        let idCol = result[0].cast(to: String.self)
        let scIdCol = result[1].cast(to: String.self)
        let tierCol = result[2].cast(to: String.self)
        let contentCol = result[3].cast(to: String.self)
        let completeCol = result[4].cast(to: Bool.self)
        let createdAtCol = result[5].cast(to: String.self)
        let updatedAtCol = result[6].cast(to: String.self)

        guard let idStr = idCol[0], let id = UUID(uuidString: idStr),
              let scStr = scIdCol[0], let scID = UUID(uuidString: scStr),
              let tierStr = tierCol[0], let tierEnum = InvestigationTier(rawValue: tierStr),
              let content = contentCol[0],
              let isComplete = completeCol[0],
              let dateStr = createdAtCol[0], let date = isoFormatter.date(from: dateStr),
              let updStr = updatedAtCol[0], let upd = isoFormatter.date(from: updStr) else {
            throw DuckDBStoreError.unexpectedResult
        }
        return InvestigationRecord(id: id, specialCauseID: scID, tier: tierEnum, content: content, isComplete: isComplete, createdAt: date, updatedAt: upd)
    }

    public func updateInvestigation(id: UUID, content: String, isComplete: Bool) throws {
        let _ = try connection.query("""
            UPDATE investigations SET content = '\(content)', is_complete = \(isComplete), updated_at = CURRENT_TIMESTAMP
            WHERE id = '\(id.uuidString)'
        """)
    }

    public func getAllInvestigations(metricID: UUID) throws -> [InvestigationRecord] {
        let result = try connection.query("""
            SELECT inv.id, inv.special_cause_id, inv.tier, inv.content, inv.is_complete,
                   strftime(inv.created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at,
                   strftime(inv.updated_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as updated_at
            FROM investigations inv
            JOIN special_causes sc ON inv.special_cause_id = sc.id
            WHERE sc.metric_id = '\(metricID.uuidString)'
            ORDER BY inv.created_at
        """)
        guard result.rowCount > 0 else { return [] }

        let idCol = result[0].cast(to: String.self)
        let scIdCol = result[1].cast(to: String.self)
        let tierCol = result[2].cast(to: String.self)
        let contentCol = result[3].cast(to: String.self)
        let completeCol = result[4].cast(to: Bool.self)
        let createdAtCol = result[5].cast(to: String.self)
        let updatedAtCol = result[6].cast(to: String.self)

        var records: [InvestigationRecord] = []
        for rowIdx in 0..<DBInt(result.rowCount) {
            guard let idStr = idCol[rowIdx], let id = UUID(uuidString: idStr),
                  let scStr = scIdCol[rowIdx], let scID = UUID(uuidString: scStr),
                  let tierStr = tierCol[rowIdx], let tierEnum = InvestigationTier(rawValue: tierStr),
                  let content = contentCol[rowIdx],
                  let isComplete = completeCol[rowIdx],
                  let dateStr = createdAtCol[rowIdx], let date = isoFormatter.date(from: dateStr),
                  let updStr = updatedAtCol[rowIdx], let upd = isoFormatter.date(from: updStr) else {
                throw DuckDBStoreError.unexpectedResult
            }
            records.append(InvestigationRecord(id: id, specialCauseID: scID, tier: tierEnum, content: content, isComplete: isComplete, createdAt: date, updatedAt: upd))
        }
        return records
    }

    /// All investigations across all metrics, joined with their special cause
    /// and metric (for the searchable investigations list).
    public func getAllInvestigationSummaries() throws -> [InvestigationSummary] {
        let result = try connection.query("""
            SELECT inv.id, inv.special_cause_id, sc.spc_id, m.id, m.name, sc.rule_violated,
                   inv.is_complete,
                   strftime(inv.created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at,
                   strftime(inv.updated_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as updated_at,
                   inv.content
            FROM investigations inv
            JOIN special_causes sc ON inv.special_cause_id = sc.id
            JOIN metrics m ON sc.metric_id = m.id
            ORDER BY inv.updated_at DESC
        """)
        guard result.rowCount > 0 else { return [] }

        let invIdCol = result[0].cast(to: String.self)
        let scIdCol = result[1].cast(to: String.self)
        let spcIdCol = result[2].cast(to: String.self)
        let metricIdCol = result[3].cast(to: String.self)
        let metricNameCol = result[4].cast(to: String.self)
        let ruleCol = result[5].cast(to: String.self)
        let completeCol = result[6].cast(to: Bool.self)
        let createdAtCol = result[7].cast(to: String.self)
        let updatedAtCol = result[8].cast(to: String.self)
        let contentCol = result[9].cast(to: String.self)

        var summaries: [InvestigationSummary] = []
        for rowIdx in 0..<DBInt(result.rowCount) {
            guard let invIdStr = invIdCol[rowIdx], let invID = UUID(uuidString: invIdStr),
                  let scStr = scIdCol[rowIdx], let scID = UUID(uuidString: scStr),
                  let spcID = spcIdCol[rowIdx],
                  let midStr = metricIdCol[rowIdx], let mid = UUID(uuidString: midStr),
                  let metricName = metricNameCol[rowIdx],
                  let rule = ruleCol[rowIdx],
                  let isComplete = completeCol[rowIdx],
                  let dateStr = createdAtCol[rowIdx], let date = isoFormatter.date(from: dateStr),
                  let updStr = updatedAtCol[rowIdx], let upd = isoFormatter.date(from: updStr),
                  let content = contentCol[rowIdx] else {
                throw DuckDBStoreError.unexpectedResult
            }
            summaries.append(InvestigationSummary(
                investigationID: invID,
                specialCauseID: scID,
                spcID: spcID,
                metricID: mid,
                metricName: metricName,
                rule: rule,
                isComplete: isComplete,
                createdAt: date,
                updatedAt: upd,
                content: content
            ))
        }
        return summaries
    }

    public func deleteInvestigation(id: UUID) throws {
        let _ = try connection.query("DELETE FROM investigations WHERE id = '\(id.uuidString)'")
    }

    // MARK: - Process changes

    @discardableResult
    public func createProcessChange(metricID: UUID, dataPointIndex: Int, note: String) throws -> UUID {
        let id = UUID()
        let escaped = note.replacingOccurrences(of: "'", with: "''")
        let _ = try connection.query("""
            INSERT INTO process_changes (id, metric_id, data_point_index, note)
            VALUES ('\(id.uuidString)', '\(metricID.uuidString)', \(dataPointIndex), '\(escaped)')
        """)
        return id
    }

    public func getProcessChanges(metricID: UUID) throws -> [ProcessChangeRecord] {
        let result = try connection.query("""
            SELECT id, metric_id, data_point_index, note,
                   strftime(created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at
            FROM process_changes WHERE metric_id = '\(metricID.uuidString)' ORDER BY data_point_index
        """)
        guard result.rowCount > 0 else { return [] }

        let idCol = result[0].cast(to: String.self)
        let metricIdCol = result[1].cast(to: String.self)
        let indexCol = result[2].cast(to: Int.self)
        let noteCol = result[3].cast(to: String.self)
        let createdAtCol = result[4].cast(to: String.self)

        var records: [ProcessChangeRecord] = []
        for rowIdx in 0..<DBInt(result.rowCount) {
            guard let idStr = idCol[rowIdx], let id = UUID(uuidString: idStr),
                  let midStr = metricIdCol[rowIdx], let mid = UUID(uuidString: midStr),
                  let index = indexCol[rowIdx],
                  let dateStr = createdAtCol[rowIdx], let date = isoFormatter.date(from: dateStr) else {
                throw DuckDBStoreError.unexpectedResult
            }
            records.append(ProcessChangeRecord(
                id: id,
                metricID: mid,
                dataPointIndex: index,
                note: noteCol[rowIdx] ?? "",
                createdAt: date
            ))
        }
        return records
    }

    public func deleteProcessChange(id: UUID) throws {
        let _ = try connection.query("DELETE FROM process_changes WHERE id = '\(id.uuidString)'")
    }

    // MARK: - Notes

    @discardableResult
    public func createNote(dataPointID: UUID, text: String) throws -> UUID {
        let id = UUID()
        let escaped = text.replacingOccurrences(of: "'", with: "''")
        let _ = try connection.query("""
            INSERT INTO notes (id, data_point_id, text)
            VALUES ('\(id.uuidString)', '\(dataPointID.uuidString)', '\(escaped)')
        """)
        return id
    }

    public func getNotes(dataPointID: UUID) throws -> [NoteRecord] {
        let result = try connection.query("""
            SELECT id, data_point_id, text, strftime(created_at, '%Y-%m-%dT%H:%M:%S') || 'Z' as created_at
            FROM notes WHERE data_point_id = '\(dataPointID.uuidString)' ORDER BY created_at
        """)
        guard result.rowCount > 0 else { return [] }

        let idCol = result[0].cast(to: String.self)
        let dpIdCol = result[1].cast(to: String.self)
        let textCol = result[2].cast(to: String.self)
        let createdAtCol = result[3].cast(to: String.self)

        var records: [NoteRecord] = []
        for rowIdx in 0..<DBInt(result.rowCount) {
            guard let idStr = idCol[rowIdx], let id = UUID(uuidString: idStr),
                  let didStr = dpIdCol[rowIdx], let did = UUID(uuidString: didStr),
                  let text = textCol[rowIdx],
                  let dateStr = createdAtCol[rowIdx], let date = isoFormatter.date(from: dateStr) else {
                throw DuckDBStoreError.unexpectedResult
            }
            records.append(NoteRecord(id: id, dataPointID: did, text: text, createdAt: date))
        }
        return records
    }
}
