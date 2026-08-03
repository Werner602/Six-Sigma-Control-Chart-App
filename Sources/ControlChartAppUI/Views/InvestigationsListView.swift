import SwiftUI
import ControlChartStore

/// Searchable list of all special-cause investigations with CRUD:
/// tap to open/edit, swipe to delete.
public struct InvestigationsListView: View {

    @StateObject private var viewModel: InvestigationsListViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedSummary: InvestigationSummary? = nil

    public init(store: DuckDBControlChartStore) {
        self._viewModel = StateObject(wrappedValue: InvestigationsListViewModel(store: store))
    }

    public var body: some View {
        NavigationStack {
            Group {
                if viewModel.investigations.isEmpty {
                    EmptyStateView(
                        title: "No Investigations",
                        systemImage: "exclamationmark.magnifyingglass",
                        message: "Tap a red point on a control chart to start an investigation."
                    )
                } else {
                    List {
                        ForEach(viewModel.filtered) { summary in
                            Button {
                                selectedSummary = summary
                            } label: {
                                InvestigationRow(summary: summary)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                viewModel.delete(viewModel.filtered[idx])
                            }
                        }
                    }
                }
            }
            .navigationTitle("Investigations")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .searchable(text: $viewModel.searchText, prompt: "Search SPC, metric, rule")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear { viewModel.load() }
        .sheet(item: $selectedSummary) { summary in
            FiveWhyView(
                specialCauseID: summary.specialCauseID,
                spcID: summary.spcID,
                store: viewModel.store,
                existingJSON: summary.content
            )
        }
    }
}

// MARK: - Row

/// One row in the investigations list.
struct InvestigationRow: View {

    let summary: InvestigationSummary

    private var actions: [CorrectiveAction] {
        ThreeLeggedFiveWhy.fromJSONString(summary.content).correctiveActions
    }

    private var basicCause: String {
        ThreeLeggedFiveWhy.fromJSONString(summary.content).failure.rootCause
    }

    private var overdueCount: Int {
        let now = Date()
        return actions.filter { action in
            guard let due = action.dueDate else { return false }
            return due < now
        }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(summary.spcID)
                    .font(.caption).fontWeight(.bold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(4)
                Text(summary.metricName)
                    .font(.subheadline).fontWeight(.semibold)
                    .lineLimit(1)
                Spacer()
                statusBadge
            }

            if !basicCause.isEmpty {
                Text(basicCause)
                    .font(.subheadline)
                    .lineLimit(2)
            } else {
                Text(summary.rule)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Text(summary.rule)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)

            HStack(spacing: 12) {
                Label(
                    summary.updatedAt.formatted(date: .abbreviated, time: .omitted),
                    systemImage: "clock"
                )
                if !actions.isEmpty {
                    Label("\(actions.count)", systemImage: "checklist")
                }
                if overdueCount > 0 {
                    Label("\(overdueCount) overdue", systemImage: "exclamationmark.triangle")
                        .foregroundColor(.red)
                }
            }
            .font(.caption2)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    private var statusBadge: some View {
        Group {
            if summary.isComplete {
                Label("Complete", systemImage: "checkmark.circle.fill")
                    .font(.caption2)
                    .foregroundColor(.green)
            } else {
                Label("In Progress", systemImage: "pencil.circle")
                    .font(.caption2)
                    .foregroundColor(.orange)
            }
        }
    }
}
