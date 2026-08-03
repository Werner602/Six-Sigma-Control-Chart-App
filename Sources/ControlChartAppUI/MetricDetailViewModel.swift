import Foundation
import ControlChart
import ControlChartStore

/// One row in the metric's special-cause summary list.
public struct SpecialCauseSummaryRow: Identifiable {
    public let id: UUID
    public let spcID: String
    public let rule: String
    public let value: Double
    public let dataPointIndex: Int
    public let createdAt: Date
    public let basicCause: String
}

/// ViewModel for the metric detail screen (chart + data + SPCs).
public final class MetricDetailViewModel: ObservableObject {

    @Published public var chartResult: IMRResult? = nil
    @Published public var dataPoints: [DataPointRecord] = []
    @Published public var specialCauses: [SpecialCauseFlag] = []
    @Published public var specialCauseSummaries: [SpecialCauseSummaryRow] = []
    @Published public var processChanges: [ProcessChangeRecord] = []
    @Published public var suggestedChartType: ChartType? = nil
    @Published public var calculationSettings = ChartCalculationSettings()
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

            // Load chart calculation settings
            let settingsJSON = try store.getChartSettingsJSON(metricID: metricID)
            calculationSettings = ChartCalculationSettings.fromJSONString(settingsJSON)

            // Load data points
            dataPoints = try store.getDataPoints(metricID: metricID)

            // Compute chart if enough data
            if dataPoints.count >= 2 {
                let values = dataPoints.map { $0.value }
                let result = ControlChartEngine.computeIMR(values: values, settings: calculationSettings)
                chartResult = result
                specialCauses = RunRuleEvaluator.evaluate(result: result, includeNelson: isPaidUser)

                // Suggest chart type
                suggestedChartType = ChartType.suggest(dataPoints: values)
            } else {
                chartResult = nil
                specialCauses = []
            }
            loadSpecialCauseSummaries()
            loadProcessChanges()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    // MARK: - Process changes

    private func loadProcessChanges() {
        processChanges = (try? store.getProcessChanges(metricID: metricID)) ?? []
        // When the baseline is the latest process change, keep the window in sync.
        if calculationSettings.mode == .fromPoint, let latest = processChanges.last {
            calculationSettings.windowSize = latest.dataPointIndex
        }
    }

    /// Logs a process change: control limits are re-calculated from this point onward.
    public func logProcessChange(at dataPointIndex: Int, note: String) {
        do {
            try store.createProcessChange(metricID: metricID, dataPointIndex: dataPointIndex, note: note)
            // Re-baseline: switch to from-point mode using the new change.
            calculationSettings.mode = .fromPoint
            calculationSettings.windowSize = dataPointIndex
            saveChartSettings()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteProcessChange(_ change: ProcessChangeRecord) {
        do {
            try store.deleteProcessChange(id: change.id)
            saveChartSettings()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Chart calculation settings

    /// Persists the current settings and recomputes the chart.
    public func saveChartSettings() {
        do {
            try store.setChartSettingsJSON(metricID: metricID, json: calculationSettings.toJSONString())
            loadData()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Locks the current control stats so new data doesn't change them.
    public func lockCurrentLimits() {
        guard let result = chartResult else { return }
        calculationSettings.mode = .frozen
        calculationSettings.lockedCL = result.centreLine
        calculationSettings.lockedUCL = result.ucl
        calculationSettings.lockedLCL = result.lcl
        saveChartSettings()
    }

    /// Unlocks limits and returns to automatic calculation from all points.
    public func unlockLimits() {
        calculationSettings = ChartCalculationSettings()
        saveChartSettings()
    }

    /// Builds the summary list: latest special causes first, each showing the
    /// investigation's basic cause (failure-leg root cause) when available.
    private func loadSpecialCauseSummaries() {
        guard let records = try? store.getSpecialCauses(metricID: metricID) else {
            specialCauseSummaries = []
            return
        }
        let valuesByDataPoint = Dictionary(uniqueKeysWithValues: dataPoints.map { ($0.id, $0.value) })
        let indexByDataPoint = Dictionary(uniqueKeysWithValues: dataPoints.enumerated().map { ($0.element.id, $0.offset) })

        specialCauseSummaries = records.compactMap { record in
            let basicCause: String = {
                guard let inv = try? store.getInvestigation(specialCauseID: record.id) else { return "" }
                return ThreeLeggedFiveWhy.fromJSONString(inv.content).failure.rootCause
            }()
            let index = indexByDataPoint[record.dataPointID] ?? 0
            return SpecialCauseSummaryRow(
                id: record.id,
                spcID: record.spcID,
                rule: record.ruleViolated,
                value: valuesByDataPoint[record.dataPointID] ?? 0,
                dataPointIndex: index,
                createdAt: record.createdAt,
                basicCause: basicCause
            )
        }
        .sorted { $0.createdAt > $1.createdAt }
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
