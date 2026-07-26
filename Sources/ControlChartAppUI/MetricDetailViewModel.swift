import Foundation
import ControlChart
import ControlChartStore

/// ViewModel for the metric detail screen (chart + data + SPCs).
public final class MetricDetailViewModel: ObservableObject {

    @Published public var chartResult: IMRResult? = nil
    @Published public var dataPoints: [DataPointRecord] = []
    @Published public var specialCauses: [SpecialCauseFlag] = []
    @Published public var errorMessage: String? = nil
    @Published public var isLoading = false

    public let metricID: UUID
    public var metricName: String = ""
    public var metricUnit: String = ""

    private let store: DuckDBControlChartStore

    public init(metricID: UUID, store: DuckDBControlChartStore) {
        self.metricID = metricID
        self.store = store
    }

    public func loadData() {
        isLoading = true
        errorMessage = nil
        do {
            // Load metric info
            let metrics = try store.getAllMetrics()
            if let metric = metrics.first(where: { $0.id == metricID }) {
                metricName = metric.name
                metricUnit = metric.unit
            }

            // Load data points
            dataPoints = try store.getDataPoints(metricID: metricID)

            // Compute chart if enough data
            if dataPoints.count >= 2 {
                let values = dataPoints.map { $0.value }
                let result = ControlChartEngine.computeIMR(values: values)
                chartResult = result
                specialCauses = RunRuleEvaluator.evaluate(result: result)
            } else {
                chartResult = nil
                specialCauses = []
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    public func addDataPoint(value: Double) {
        do {
            try store.createDataPoint(metricID: metricID, value: value, timestamp: nil)
            loadData()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteDataPoint(id: UUID) {
        do {
            try store.deleteDataPoint(id: id)
            loadData()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
