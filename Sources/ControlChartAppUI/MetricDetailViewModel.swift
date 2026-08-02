import Foundation
import ControlChart
import ControlChartStore

/// ViewModel for the metric detail screen (chart + data + SPCs).
public final class MetricDetailViewModel: ObservableObject {

    @Published public var chartResult: IMRResult? = nil
    @Published public var dataPoints: [DataPointRecord] = []
    @Published public var specialCauses: [SpecialCauseFlag] = []
    @Published public var suggestedChartType: ChartType? = nil
    @Published public var errorMessage: String? = nil
    @Published public var isLoading = false

    public let metricID: UUID
    public var metricName: String = ""
    public var metricUnit: String = ""
    public let store: DuckDBControlChartStore

    public init(metricID: UUID, store: DuckDBControlChartStore) {
        self.metricID = metricID
        self.store = store
    }

    public var isPaidUser = false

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
                specialCauses = RunRuleEvaluator.evaluate(result: result, includeNelson: isPaidUser)

                // Suggest chart type
                suggestedChartType = ChartType.suggest(dataPoints: values)
            } else {
                chartResult = nil
                specialCauses = []
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    public func addDataPoint(value: Double, timestamp: Date? = nil) {
        do {
            try store.createDataPoint(metricID: metricID, value: value, timestamp: timestamp)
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

    /// Find the data point UUID for a special cause flagged at a given index.
    public func dataPointID(for flag: SpecialCauseFlag) -> UUID? {
        guard flag.dataPointIndex < dataPoints.count else { return nil }
        return dataPoints[flag.dataPointIndex].id
    }

    /// Find existing special cause record or create a new one. Returns its UUID.
    public func findOrCreateSpecialCause(for spcFlag: SpecialCauseFlag) -> UUID? {
        guard let dpID = dataPointID(for: spcFlag) else { return nil }
        // Check if already exists
        if let existing = try? store.getSpecialCauses(metricID: metricID).first(where: {
            $0.dataPointID == dpID && $0.ruleViolated == spcFlag.rule
        }) {
            return existing.id
        }
        // Create new
        return try? store.createSpecialCause(metricID: metricID, dataPointID: dpID, ruleViolated: spcFlag.rule)
    }

    /// Load existing investigation JSON for a special cause, if any.
    public func loadInvestigationJSON(specialCauseID: UUID) -> String? {
        guard let inv = try? store.getInvestigation(specialCauseID: specialCauseID) else { return nil }
        return inv.content
    }
}
