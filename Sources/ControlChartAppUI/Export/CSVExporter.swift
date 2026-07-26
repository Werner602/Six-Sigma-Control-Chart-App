import Foundation
import ControlChartStore

/// Generates CSV text from data point records.
public enum CSVExporter {

    public static func export(records: [DataPointRecord]) -> String {
        let hasTimestamp = records.contains { $0.timestamp != nil }
        var lines: [String] = []

        if hasTimestamp {
            lines.append("value,timestamp")
            for record in records {
                let ts = record.timestamp.map { isoFormatter.string(from: $0) } ?? ""
                lines.append("\(record.value),\(ts)")
            }
        } else {
            lines.append("value")
            for record in records {
                lines.append("\(record.value)")
            }
        }

        return lines.joined(separator: "\n")
    }
}
