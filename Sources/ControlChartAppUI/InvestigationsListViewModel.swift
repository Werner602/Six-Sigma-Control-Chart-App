import Foundation
import ControlChartStore

/// ViewModel for the searchable list of all special-cause investigations.
public final class InvestigationsListViewModel: ObservableObject {

    @Published public var investigations: [InvestigationSummary] = []
    @Published public var searchText = ""
    @Published public var errorMessage: String? = nil

    public let store: DuckDBControlChartStore

    public init(store: DuckDBControlChartStore) {
        self.store = store
    }

    /// Investigations filtered by search text (SPC ID, metric, rule).
    public var filtered: [InvestigationSummary] {
        guard !searchText.isEmpty else { return investigations }
        return investigations.filter { summary in
            summary.spcID.localizedCaseInsensitiveContains(searchText)
                || summary.metricName.localizedCaseInsensitiveContains(searchText)
                || summary.rule.localizedCaseInsensitiveContains(searchText)
                || (!summary.isComplete && "in progress".localizedCaseInsensitiveContains(searchText))
                || (summary.isComplete && "complete".localizedCaseInsensitiveContains(searchText))
        }
    }

    public func load() {
        do {
            investigations = try store.getAllInvestigationSummaries()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func delete(_ summary: InvestigationSummary) {
        do {
            try store.deleteInvestigation(id: summary.investigationID)
            load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
