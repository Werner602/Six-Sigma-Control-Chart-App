import SwiftUI
import ControlChartStore

/// Home screen showing all metrics with data point counts.
public struct MetricsListView: View {

    @StateObject private var viewModel: MetricsListViewModel
    @State private var showingNewMetric = false
    @State private var newMetricName = ""
    @State private var newMetricUnit = ""

    public init(store: DuckDBControlChartStore) {
        self._viewModel = StateObject(wrappedValue: MetricsListViewModel(store: store))
    }

    public var body: some View {
        NavigationStack {
            List {
                if viewModel.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else if viewModel.metrics.isEmpty {
                    EmptyStateView(
                        title: "No Metrics",
                        systemImage: "chart.xyaxis.line",
                        message: "Create a metric to start tracking data."
                    )
                } else {
                    ForEach(viewModel.metrics) { metric in
                        NavigationLink {
                            MetricDetailView(
                                metricID: metric.id,
                                metricName: metric.name,
                                metricUnit: metric.unit,
                                store: viewModel.store
                            )
                        } label: {
                            MetricRow(metric: metric)
                        }
                    }
                    .onDelete { viewModel.deleteMetric(at: $0) }
                }
            }
            .navigationTitle("Control Charts")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        InvestigationsListView(store: viewModel.store)
                    } label: {
                        Image(systemName: "list.bullet.clipboard")
                    }
                    .accessibilityLabel("Investigations")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { showingNewMetric = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .alert("New Metric", isPresented: $showingNewMetric) {
                TextField("Name", text: $newMetricName)
                TextField("Unit (optional)", text: $newMetricUnit)
                Button("Cancel", role: .cancel) {
                    newMetricName = ""
                    newMetricUnit = ""
                }
                Button("Create") {
                    viewModel.createMetric(
                        name: newMetricName.trimmingCharacters(in: .whitespaces),
                        unit: newMetricUnit.trimmingCharacters(in: .whitespaces)
                    )
                    newMetricName = ""
                    newMetricUnit = ""
                }
                .disabled(newMetricName.trimmingCharacters(in: .whitespaces).isEmpty)
            } message: {
                Text("Enter a name and optional unit for the metric.")
            }
            .alert("Error", isPresented: .init(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("OK") { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
        .onAppear { viewModel.loadMetrics() }
    }
}

private struct MetricRow: View {
    let metric: MetricDisplay

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(metric.name)
                    .font(.headline)
                if !metric.unit.isEmpty {
                    Text(metric.unit)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            Text("\(metric.dataPointCount)")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
        }
        .padding(.vertical, 4)
    }
}
