import Foundation

public enum CSVImportError: Error, Equatable {
    case emptyInput
    case missingHeader
    case invalidHeader(String)
    case invalidValue(String, row: Int)
    case invalidDate(String, row: Int)
}

/// Supported CSV column layouts for data point import.
private struct CSVColumns {
    let hasTimestamp: Bool
    let valueIndex: Int
    let timestampIndex: Int?

    static func parse(_ header: String) throws -> CSVColumns {
        let cols = header.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        let lowercased = cols.map { $0.trimmingCharacters(in: CharacterSet.whitespaces).lowercased() }

        guard let valueIdx = lowercased.firstIndex(of: "value") else {
            throw CSVImportError.invalidHeader(header)
        }

        let tsIdx = lowercased.firstIndex(of: "timestamp")

        return CSVColumns(hasTimestamp: tsIdx != nil, valueIndex: valueIdx, timestampIndex: tsIdx)
    }
}

public struct CSVImportResult {
    public let rowsImported: Int
    public let rowsSkipped: Int
}

/// Parses a CSV string into rows of (value, optional timestamp).
/// Does not interact with the database — pure parsing.
public enum CSVImporter {

    public static func parse(csvString: String) throws -> [(value: Double, timestamp: Foundation.Date?)] {
        let lines = csvString
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !lines.isEmpty else { throw CSVImportError.emptyInput }
        guard lines.count >= 2 else { throw CSVImportError.missingHeader }

        let columns = try CSVColumns.parse(lines[0])
        let dataLines = Array(lines[1...])

        var results: [(Double, Foundation.Date?)] = []

        for (rowIdx, line) in dataLines.enumerated() {
            let fields = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)

            guard fields.indices.contains(columns.valueIndex) else {
                throw CSVImportError.invalidValue("missing", row: rowIdx)
            }

            let valueStr = fields[columns.valueIndex].trimmingCharacters(in: CharacterSet.whitespaces)
            guard let value = Double(valueStr) else {
                throw CSVImportError.invalidValue(valueStr, row: rowIdx)
            }

            var timestamp: Foundation.Date? = nil
            if let tsIdx = columns.timestampIndex, fields.indices.contains(tsIdx) {
                let tsStr = fields[tsIdx].trimmingCharacters(in: CharacterSet.whitespaces)
                if !tsStr.isEmpty {
                    guard let date = isoFormatter.date(from: tsStr) else {
                        throw CSVImportError.invalidDate(tsStr, row: rowIdx)
                    }
                    timestamp = date
                }
            }

            results.append((value, timestamp))
        }

        return results
    }
}
