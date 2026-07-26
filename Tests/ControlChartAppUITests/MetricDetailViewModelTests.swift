import XCTest
@testable import ControlChartAppUI
@testable import ControlChartStore
@testable import ControlChart

final class MetricDetailViewModelTests: XCTestCase {

    func test_loadDataPoints_returnsChartResult() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Yield", unit: "kg")
        try store.createDataPoint(metricID: metricID, value: 10, timestamp: nil)
        try store.createDataPoint(metricID: metricID, value: 12, timestamp: nil)
        try store.createDataPoint(metricID: metricID, value: 11, timestamp: nil)

        let vm = MetricDetailViewModel(metricID: metricID, store: store)
        vm.loadData()

        let chart = try XCTUnwrap(vm.chartResult)
        XCTAssertEqual(chart.centreLine, 11.0, accuracy: 0.001)
        XCTAssertEqual(vm.dataPoints.count, 3)
        XCTAssertNil(vm.errorMessage)
    }

    func test_loadDataPoints_emptyMetric_returnsNilChart() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Empty", unit: "")

        let vm = MetricDetailViewModel(metricID: metricID, store: store)
        vm.loadData()

        XCTAssertNil(vm.chartResult)
        XCTAssertTrue(vm.dataPoints.isEmpty)
    }

    func test_addDataPoint_updatesChart() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Test", unit: "")
        try store.createDataPoint(metricID: metricID, value: 10, timestamp: nil)
        try store.createDataPoint(metricID: metricID, value: 12, timestamp: nil)

        let vm = MetricDetailViewModel(metricID: metricID, store: store)
        vm.loadData()
        XCTAssertEqual(vm.dataPoints.count, 2)

        vm.addDataPoint(value: 14)
        XCTAssertEqual(vm.dataPoints.count, 3)
        XCTAssertNotNil(vm.chartResult)
    }

    func test_deleteDataPoint_updatesChart() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let metricID = try store.createMetric(name: "Test", unit: "")
        try store.createDataPoint(metricID: metricID, value: 10, timestamp: nil)
        let dp2 = try store.createDataPoint(metricID: metricID, value: 12, timestamp: nil)
        try store.createDataPoint(metricID: metricID, value: 11, timestamp: nil)

        let vm = MetricDetailViewModel(metricID: metricID, store: store)
        vm.loadData()
        XCTAssertEqual(vm.dataPoints.count, 3)

        vm.deleteDataPoint(id: dp2)
        XCTAssertEqual(vm.dataPoints.count, 2)
    }
}
