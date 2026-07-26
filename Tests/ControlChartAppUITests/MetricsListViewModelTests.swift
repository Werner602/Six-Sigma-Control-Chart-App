import XCTest
@testable import ControlChartAppUI
@testable import ControlChartStore

final class MetricsListViewModelTests: XCTestCase {

    func test_loadMetrics_returnsEmpty_whenNoMetrics() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let vm = MetricsListViewModel(store: store)

        vm.loadMetrics()

        XCTAssertEqual(vm.metrics.count, 0)
        XCTAssertNil(vm.errorMessage)
    }

    func test_loadMetrics_returnsCreatedMetrics() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        try store.createMetric(name: "Yield", unit: "kg")
        try store.createMetric(name: "pH", unit: "")

        let vm = MetricsListViewModel(store: store)
        vm.loadMetrics()

        XCTAssertEqual(vm.metrics.count, 2)
        XCTAssertEqual(vm.metrics[0].name, "Yield")
        XCTAssertEqual(vm.metrics[1].name, "pH")
    }

    func test_createMetric_addsToList() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let vm = MetricsListViewModel(store: store)

        vm.createMetric(name: "Temperature", unit: "°C")

        XCTAssertEqual(vm.metrics.count, 1)
        XCTAssertEqual(vm.metrics[0].name, "Temperature")
    }

    func test_deleteMetric_removesFromList() throws {
        let store = try DuckDBControlChartStore(inMemory: true)
        try store.createTablesIfNeeded()
        let vm = MetricsListViewModel(store: store)
        vm.createMetric(name: "To Delete", unit: "")

        vm.deleteMetric(at: IndexSet(integer: 0))

        XCTAssertEqual(vm.metrics.count, 0)
    }

    func test_errorState_isSet_onStoreFailure() {
        // Create store but don't create tables — query will fail
        let store = try! DuckDBControlChartStore(inMemory: true)
        let vm = MetricsListViewModel(store: store)

        vm.loadMetrics()

        XCTAssertNotNil(vm.errorMessage)
        XCTAssertTrue(vm.metrics.isEmpty)
    }
}
