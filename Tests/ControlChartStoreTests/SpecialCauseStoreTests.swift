import XCTest
@testable import ControlChartStore

final class SpecialCauseStoreTests: XCTestCase {

    let noTimestamp: Foundation.Date? = nil

    func makeStore() throws -> DuckDBControlChartStore {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        return store
    }

    // MARK: - Special Causes

    func test_createAndRetrieveSpecialCause() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dpID = try store.createDataPoint(metricID: metricID, value: 10.5, timestamp: noTimestamp)

        let scID = try store.createSpecialCause(
            metricID: metricID,
            dataPointID: dpID,
            ruleViolated: "Rule 1 — Point beyond control limit"
        )

        let causes = try store.getSpecialCauses(metricID: metricID)
        XCTAssertEqual(causes.count, 1)
        XCTAssertEqual(causes[0].ruleViolated, "Rule 1 — Point beyond control limit")
        XCTAssertEqual(causes[0].dataPointID, dpID)
        XCTAssertEqual(causes[0].status, .open)
        XCTAssertTrue(causes[0].spcID.hasPrefix("SPC"))
    }

    func test_getSpecialCauses_returnsEmpty_forMetricWithNone() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Empty", unit: "")

        let causes = try store.getSpecialCauses(metricID: metricID)
        XCTAssertTrue(causes.isEmpty)
    }

    func test_getOpenSpecialCauses_filtersByStatus() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dp1 = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)
        let dp2 = try store.createDataPoint(metricID: metricID, value: 20, timestamp: noTimestamp)

        let sc1 = try store.createSpecialCause(metricID: metricID, dataPointID: dp1, ruleViolated: "Rule 1")
        let sc2 = try store.createSpecialCause(metricID: metricID, dataPointID: dp2, ruleViolated: "Rule 1")
        try store.closeSpecialCause(id: sc2)

        let open = try store.getSpecialCauses(metricID: metricID, status: .open)
        XCTAssertEqual(open.count, 1)
        XCTAssertEqual(open[0].id, sc1)

        let closed = try store.getSpecialCauses(metricID: metricID, status: .closed)
        XCTAssertEqual(closed.count, 1)
        XCTAssertEqual(closed[0].id, sc2)
    }

    // MARK: - Investigations

    func test_createAndRetrieveInvestigation() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dpID = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)
        let scID = try store.createSpecialCause(metricID: metricID, dataPointID: dpID, ruleViolated: "Rule 1")

        let content = """
        {"problem_statement": "Temperature spike", "whys": ["Why 1", "Why 2"], "root_cause": "Equipment fault"}
        """
        let invID = try store.createInvestigation(
            specialCauseID: scID,
            tier: .fiveWhy,
            content: content
        )

        let inv = try store.getInvestigation(specialCauseID: scID)
        XCTAssertNotNil(inv)
        XCTAssertEqual(inv?.id, invID)
        XCTAssertEqual(inv?.tier, .fiveWhy)
        XCTAssertFalse(inv!.isComplete)
    }

    func test_updateInvestigationMarksComplete() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dpID = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)
        let scID = try store.createSpecialCause(metricID: metricID, dataPointID: dpID, ruleViolated: "Rule 1")

        let invID = try store.createInvestigation(specialCauseID: scID, tier: .fiveWhy, content: "{}")
        try store.updateInvestigation(id: invID, content: """
        {"problem_statement": "Found it", "whys": ["A", "B", "C", "D", "E"], "root_cause": "Fixed", "corrective_actions": ["Action"]}
        """, isComplete: true)

        let inv = try store.getInvestigation(specialCauseID: scID)
        XCTAssertNotNil(inv)
        XCTAssertTrue(inv!.isComplete)
    }

    // MARK: - Notes

    func test_createAndRetrieveNote() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dpID = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)

        let noteID = try store.createNote(dataPointID: dpID, text: "Temperature seems off today")

        let notes = try store.getNotes(dataPointID: dpID)
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes[0].id, noteID)
        XCTAssertEqual(notes[0].text, "Temperature seems off today")
    }

    func test_getNotes_returnsEmpty_forDataPointWithNone() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dpID = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)

        let notes = try store.getNotes(dataPointID: dpID)
        XCTAssertTrue(notes.isEmpty)
    }

    func test_getAllInvestigationsForMetric() throws {
        let store = try makeStore()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dp1 = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)
        let dp2 = try store.createDataPoint(metricID: metricID, value: 20, timestamp: noTimestamp)

        let sc1 = try store.createSpecialCause(metricID: metricID, dataPointID: dp1, ruleViolated: "R1")
        let sc2 = try store.createSpecialCause(metricID: metricID, dataPointID: dp2, ruleViolated: "R2")

        try store.createInvestigation(specialCauseID: sc1, tier: .fiveWhy, content: "{}")
        try store.createInvestigation(specialCauseID: sc2, tier: .fiveWhy, content: "{}")

        let all = try store.getAllInvestigations(metricID: metricID)
        XCTAssertEqual(all.count, 2)
    }
}
