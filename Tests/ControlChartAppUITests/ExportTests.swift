import XCTest
@testable import ControlChartAppUI
@testable import ControlChartStore
@testable import ControlChart

final class CSVExporterTests: XCTestCase {

    func test_exportCSV_withValueOnly() {
        let records = [
            DataPointRecord(id: UUID(), metricID: UUID(), value: 10.5, timestamp: nil, createdAt: Date()),
            DataPointRecord(id: UUID(), metricID: UUID(), value: 12.0, timestamp: nil, createdAt: Date()),
        ]

        let csv = CSVExporter.export(records: records)
        let lines = csv.components(separatedBy: .newlines).filter { !$0.isEmpty }

        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].contains("value"))
        XCTAssertTrue(lines[1].hasPrefix("10.5"))
        XCTAssertTrue(lines[2].hasPrefix("12.0"))
    }

    func test_exportCSV_includesTimestamp() {
        let ts = ISO8601DateFormatter().date(from: "2026-01-15T08:00:00Z")!
        let records = [
            DataPointRecord(id: UUID(), metricID: UUID(), value: 10.5, timestamp: ts, createdAt: Date()),
        ]

        let csv = CSVExporter.export(records: records)
        XCTAssertTrue(csv.contains("timestamp"))
        XCTAssertTrue(csv.contains("2026-01-15T08:00:00Z"))
    }

    func test_exportCSV_emptyRecords() {
        let csv = CSVExporter.export(records: [])
        XCTAssertEqual(csv.trimmingCharacters(in: .whitespacesAndNewlines), "value")
    }
}

final class PDFReportGeneratorTests: XCTestCase {

    func test_generatePDF_returnsNonEmptyData() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let flags = RunRuleEvaluator.evaluate(result: result)
        let records = values.map { DataPointRecord(id: UUID(), metricID: UUID(), value: $0, timestamp: nil, createdAt: Date()) }

        let pdfData = try PDFReportGenerator.generate(
            metricName: "Milk Yield",
            metricUnit: "litres",
            result: result,
            specialCauses: flags,
            dataPoints: records,
            investigations: []
        )

        XCTAssertGreaterThan(pdfData.count, 100)
        let header = pdfData.prefix(8)
        XCTAssertEqual(String(decoding: header, as: UTF8.self).prefix(5), "%PDF-")
    }

    func test_generatePDF_isValid() throws {
        let values = [10.0, 12.0]
        let result = ControlChartEngine.computeIMR(values: values)

        let pdfData = try PDFReportGenerator.generate(
            metricName: "Temperature",
            metricUnit: "°C",
            result: result,
            specialCauses: [],
            dataPoints: [],
            investigations: []
        )

        // Valid PDF has %PDF- header and %%EOF trailer
        let header = pdfData.prefix(8)
        let trailer = pdfData.suffix(8)
        XCTAssertEqual(String(decoding: header, as: UTF8.self).prefix(5), "%PDF-")
        XCTAssertTrue(String(decoding: trailer, as: UTF8.self).contains("%%EOF"))
    }
}
