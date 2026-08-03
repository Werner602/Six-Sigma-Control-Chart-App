import XCTest
@testable import ControlChartAppUI
@testable import ControlChartStore

final class InvestigationViewModelTests: XCTestCase {

    let noTimestamp: Foundation.Date? = nil

    func test_saveAndLoadInvestigation() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dpID = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)
        let scID = try store.createSpecialCause(metricID: metricID, dataPointID: dpID, ruleViolated: "Rule 1")

        let vm = ThreeLeggedFiveWhyViewModel(specialCauseID: scID, store: store)
        vm.failureLeg.leg.problem = "Motor failed"
        vm.failureLeg.leg.whys = ["A", "B", "C", "D", "E"]
        vm.failureLeg.leg.rootCause = "Trip setting"
        vm.detectionLeg.leg.problem = "No alarm"
        vm.detectionLeg.leg.whys = ["1", "2", "3", "4", "5"]
        vm.detectionLeg.leg.rootCause = "Sensor missing"
        vm.systemicLeg.leg.problem = "No procedure"
        vm.systemicLeg.leg.whys = ["1", "2", "3", "4", "5"]
        vm.systemicLeg.leg.rootCause = "No PM schedule"
        vm.investigation.correctiveActions = [
            CorrectiveAction(text: "Replace sensor", owner: "Bob", email: "bob@example.com", dueDate: Date().addingTimeInterval(172_800)),
            CorrectiveAction(text: "Update PM", owner: "Alice", email: "alice@example.com", dueDate: Date().addingTimeInterval(345_600)),
        ]

        vm.save()
        XCTAssertNil(vm.errorMessage)

        // Load into a new VM
        let vm2 = ThreeLeggedFiveWhyViewModel(specialCauseID: scID, store: store)
        vm2.load()

        XCTAssertEqual(vm2.failureLeg.leg.problem, "Motor failed")
        XCTAssertEqual(vm2.failureLeg.leg.rootCause, "Trip setting")
        XCTAssertEqual(vm2.detectionLeg.leg.rootCause, "Sensor missing")
        XCTAssertEqual(vm2.systemicLeg.leg.rootCause, "No PM schedule")
        XCTAssertEqual(vm2.investigation.correctiveActions.count, 2)
        XCTAssertEqual(vm2.investigation.correctiveActions[0].text, "Replace sensor")
        XCTAssertEqual(vm2.investigation.correctiveActions[0].owner, "Bob")
        XCTAssertEqual(vm2.investigation.correctiveActions[0].email, "bob@example.com")
        XCTAssertNotNil(vm2.investigation.correctiveActions[0].dueDate)
        XCTAssertEqual(vm2.investigation.correctiveActions[1].text, "Update PM")
        XCTAssertTrue(vm2.isComplete)
    }

    func test_savePartialInvestigation_canBeResumed() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Test", unit: "")
        let dpID = try store.createDataPoint(metricID: metricID, value: 10, timestamp: noTimestamp)
        let scID = try store.createSpecialCause(metricID: metricID, dataPointID: dpID, ruleViolated: "Rule 1")

        let vm = ThreeLeggedFiveWhyViewModel(specialCauseID: scID, store: store)
        vm.failureLeg.leg.problem = "Motor failed"
        vm.failureLeg.leg.whys = ["A", "B", "", "", ""]  // incomplete
        vm.failureLeg.leg.rootCause = "Trip setting"
        vm.save()
        XCTAssertNil(vm.errorMessage)

        // Load and verify partial state
        let vm2 = ThreeLeggedFiveWhyViewModel(specialCauseID: scID, store: store)
        vm2.load()
        XCTAssertEqual(vm2.failureLeg.leg.whys[0], "A")
        XCTAssertEqual(vm2.failureLeg.leg.whys[1], "B")
        XCTAssertTrue(vm2.failureLeg.leg.whys[2].isEmpty)
        XCTAssertFalse(vm2.isComplete)
    }
}
