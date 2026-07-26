import Foundation
import ControlChartStore

/// ViewModel for the home screen metric list.
public final class MetricsListViewModel: ObservableObject {

    @Published public var metrics: [MetricDisplay] = []
    @Published public var errorMessage: String? = nil
    @Published public var isLoading = false

    public let store: DuckDBControlChartStore

    public init(store: DuckDBControlChartStore) {
        self.store = store
    }

    public func loadMetrics() {
        isLoading = true
        errorMessage = nil
        do {
            let records = try store.getAllMetrics()
            metrics = records.map { MetricDisplay(record: $0, dataPointCount: 0) }
            // Load data point counts
            for i in metrics.indices {
                metrics[i].dataPointCount = try store.getDataPoints(metricID: metrics[i].id).count
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    public var isPaidUser = false
    public static let freeMetricLimit = 3

    public func createMetric(name: String, unit: String) {
        do {
            if !isPaidUser {
                let count = try store.metricCount()
                if count >= Self.freeMetricLimit {
                    errorMessage = "Free tier limited to \(Self.freeMetricLimit) metrics. Subscribe for unlimited."
                    return
                }
            }
            try store.createMetric(name: name, unit: unit)
            loadMetrics()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteMetric(at offsets: IndexSet) {
        do {
            for index in offsets {
                try store.deleteMetric(id: metrics[index].id)
            }
            loadMetrics()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Display model for a metric row on the home screen.
public struct MetricDisplay: Identifiable {
    public let id: UUID
    public let name: String
    public let unit: String
    public var dataPointCount: Int

    public init(record: MetricRecord, dataPointCount: Int) {
        self.id = record.id
        self.name = record.name
        self.unit = record.unit
        self.dataPointCount = dataPointCount
    }
}
