import XCTest
@testable import ControlChartStore

final class CSVImporterTests: XCTestCase {

    // MARK: - Pure parsing (no database)

    func test_parse_csvWithOnlyValueColumn() throws {
        let csv = """
        value
        10.5
        12.0
        11.2
        """

        let rows = try CSVImporter.parse(csvString: csv)
        XCTAssertEqual(rows.count, 3)
        XCTAssertEqual(rows[0].value, 10.5, accuracy: 0.001)
        XCTAssertNil(rows[0].timestamp)
        XCTAssertEqual(rows[1].value, 12.0, accuracy: 0.001)
        XCTAssertEqual(rows[2].value, 11.2, accuracy: 0.001)
    }

    func test_parse_csvWithValueAndTimestamp() throws {
        let csv = """
        value,timestamp
        10.5,2026-01-15T08:00:00Z
        12.0,2026-01-16T09:30:00Z
        """

        let rows = try CSVImporter.parse(csvString: csv)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].value, 10.5, accuracy: 0.001)
        XCTAssertNotNil(rows[0].timestamp)
        XCTAssertEqual(rows[1].value, 12.0, accuracy: 0.001)
        XCTAssertNotNil(rows[1].timestamp)
    }

    func test_parse_rejectsInvalidHeader() {
        let csv = """
        wrong,header
        10.5,abc
        """

        XCTAssertThrowsError(try CSVImporter.parse(csvString: csv)) { error in
            guard case CSVImportError.invalidHeader = error else {
                return XCTFail("Expected invalidHeader error, got \(error)")
            }
        }
    }

    func test_parse_rejectsNonNumericValues() {
        let csv = """
        value
        abc
        """

        XCTAssertThrowsError(try CSVImporter.parse(csvString: csv)) { error in
            guard case CSVImportError.invalidValue = error else {
                return XCTFail("Expected invalidValue error, got \(error)")
            }
        }
    }

    func test_parse_emptyString_throwsError() {
        XCTAssertThrowsError(try CSVImporter.parse(csvString: "")) { error in
            guard case CSVImportError.emptyInput = error else {
                return XCTFail("Expected emptyInput error, got \(error)")
            }
        }
    }

    func test_parse_headerOnlyWithoutData_throwsError() {
        let csv = "value"
        XCTAssertThrowsError(try CSVImporter.parse(csvString: csv)) { error in
            guard case CSVImportError.missingHeader = error else {
                return XCTFail("Expected missingHeader error, got \(error)")
            }
        }
    }

    func test_parse_handlesExtraWhitespace() throws {
        let csv = """
        value, timestamp
          10.5 , 2026-01-15T08:00:00Z
          12.0
        """

        let rows = try CSVImporter.parse(csvString: csv)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].value, 10.5, accuracy: 0.001)
        XCTAssertNotNil(rows[0].timestamp)
        XCTAssertEqual(rows[1].value, 12.0, accuracy: 0.001)
        XCTAssertNil(rows[1].timestamp)
    }

    // MARK: - End-to-end via store

    func test_importCSV_viaStore_createsDataPoints() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Test", unit: "")

        let csv = """
        value
        10.5
        12.0
        11.2
        """

        let count = try store.importCSV(metricID: metricID, csvString: csv)
        XCTAssertEqual(count, 3)

        let points = try store.getDataPoints(metricID: metricID)
        XCTAssertEqual(points.count, 3)
        XCTAssertEqual(points[0].value, 10.5, accuracy: 0.001)
        XCTAssertEqual(points[1].value, 12.0, accuracy: 0.001)
        XCTAssertEqual(points[2].value, 11.2, accuracy: 0.001)
    }
}
