import SwiftUI
import ControlChartStore
import ControlChart

/// Detail view for a single metric: chart, data table, and SPCs.
public struct MetricDetailView: View {

    @StateObject private var viewModel: MetricDetailViewModel
    @State private var showingDataEntry = false
    @State private var showingDataTable = false
    @State private var showingCSVImport = false
    @State private var showingExport = false
    @State private var showingChartSettings = false
    @State private var selectedSPC: SpecialCauseFlag? = nil

    public init(metricID: UUID, metricName: String, metricUnit: String, store: DuckDBControlChartStore) {
        let vm = MetricDetailViewModel(metricID: metricID, store: store)
        vm.metricName = metricName
        vm.metricUnit = metricUnit
        self._viewModel = StateObject(wrappedValue: vm)
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Header with name and unit
                HStack {
                    Text(viewModel.metricName)
                        .font(.title2)
                        .fontWeight(.semibold)
                    if !viewModel.metricUnit.isEmpty {
                        Text("(\(viewModel.metricUnit))")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Text("\(viewModel.dataPoints.count) points")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    if viewModel.calculationSettings.mode != .all {
                        Text("· \(viewModel.calculationSettings.mode.displayName)")
                            .font(.subheadline)
                            .foregroundColor(.orange)
                    }
                }
                .padding(.horizontal)

                // Chart
                if let result = viewModel.chartResult {
                    InteractiveChartView(
                        result: result,
                        specialCauses: viewModel.specialCauses,
                        dataPoints: viewModel.dataPoints,
                        store: viewModel.store,
                        metricID: viewModel.metricID,
                        chartType: viewModel.suggestedChartType,
                        processChangeIndices: viewModel.processChanges.map(\.dataPointIndex)
                    )
                    .frame(height: 350)
                    .padding(.horizontal)
                    .zoomable()

                    // Special cause summary
                    if !viewModel.specialCauses.isEmpty {
                        specialCauseSummary
                    }
                } else if viewModel.dataPoints.isEmpty {
                    EmptyStateView(
                        title: "No Data",
                        systemImage: "point.3.connected.trianglepath.dotted",
                        message: "Add data points to see the control chart."
                    )
                    Button {
                        showingDataEntry = true
                    } label: {
                        Label("Add Data Point", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.horizontal)
                } else {
                    EmptyStateView(
                        title: "Not Enough Data",
                        systemImage: "point.3.connected.trianglepath.dotted",
                        message: "Add at least 2 data points to generate a chart."
                    )
                }
            }
            .padding(.vertical)
        }
        .navigationTitle(viewModel.metricName)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(action: { showingDataTable = true }) {
                    Image(systemName: "tablecells")
                }
                Button(action: { showingExport = true }) {
                    Image(systemName: "square.and.arrow.up")
                }
                Button(action: { showingCSVImport = true }) {
                    Image(systemName: "doc.badge.plus")
                }
                Button(action: { showingChartSettings = true }) {
                    Image(systemName: "slider.horizontal.3")
                }
                Button(action: { showingDataEntry = true }) {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingDataEntry) {
            DataEntryView { value, date in
                viewModel.addDataPoint(value: value, timestamp: date)
            }
        }
        .sheet(isPresented: $showingDataTable) {
            DataTableView(
                dataPoints: viewModel.dataPoints,
                onDelete: viewModel.deleteDataPoint,
                onAdd: viewModel.addDataPoint
            )
        }
        .sheet(isPresented: $showingExport) {
            ExportView(
                metricName: viewModel.metricName,
                metricUnit: viewModel.metricUnit,
                result: viewModel.chartResult,
                specialCauses: viewModel.specialCauses,
                dataPoints: viewModel.dataPoints,
                investigations: []
            )
        }
        .sheet(isPresented: $showingCSVImport) {
            CSVImportView(metricID: viewModel.metricID, store: viewModel.store) { _ in
                viewModel.loadData()
            }
        }
        .sheet(isPresented: $showingChartSettings) {
            ChartSettingsView(viewModel: viewModel)
        }
        .sheet(item: $selectedSPC) { spc in
            let specialCauseID = viewModel.findOrCreateSpecialCause(for: spc) ?? UUID()
            FiveWhyView(
                specialCauseID: specialCauseID,
                spcID: spc.spcID,
                store: viewModel.store,
                existingJSON: viewModel.loadInvestigationJSON(specialCauseID: specialCauseID)
            )
        }
        .onAppear { viewModel.loadData() }
    }

    private var specialCauseSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Special Causes", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundColor(.orange)

            ForEach(viewModel.specialCauseSummaries) { row in
                Button {
                    selectedSPC = SpecialCauseFlag(
                        spcID: row.spcID,
                        dataPointIndex: row.dataPointIndex,
                        value: row.value,
                        rule: row.rule
                    )
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Text(row.spcID)
                            .font(.caption).fontWeight(.bold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(4)
                        VStack(alignment: .leading, spacing: 2) {
                            if !row.basicCause.isEmpty {
                                Text(row.basicCause)
                                    .font(.subheadline)
                                    .lineLimit(2)
                            } else {
                                Text(row.rule)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Text("\(row.rule) · \(row.value, specifier: "%.2f")")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(Color.orange.opacity(0.05))
        .cornerRadius(8)
        .padding(.horizontal)
    }
}

/// Sheet for configuring how control limits are calculated.
struct ChartSettingsView: View {

    @ObservedObject var viewModel: MetricDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showingLogChange = false

    private var pointCount: Int { max(2, viewModel.dataPoints.count) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Control Limit Calculation") {
                    Picker("Calculate from", selection: $viewModel.calculationSettings.mode) {
                        ForEach(ChartCalculationMode.allCases, id: \.self) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }

                    if viewModel.calculationSettings.mode == .lastN {
                        Stepper(
                            "Use last \(viewModel.calculationSettings.windowSize) points",
                            value: $viewModel.calculationSettings.windowSize,
                            in: 2...pointCount
                        )
                    }

                    if viewModel.calculationSettings.mode == .fromPoint {
                        if let latest = viewModel.processChanges.last {
                            Text("Baseline: point \(latest.dataPointIndex + 1)\(latest.note.isEmpty ? "" : " — \(latest.note)")")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        } else {
                            Text("Log a process change below to set the baseline.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        let fromBinding = Binding<Int>(
                            get: { viewModel.calculationSettings.windowSize + 1 },
                            set: { viewModel.calculationSettings.windowSize = $0 - 1 }
                        )
                        Stepper(
                            "Re-calculate from point \(fromBinding.wrappedValue)",
                            value: fromBinding,
                            in: 1...max(1, pointCount - 1)
                        )
                    }

                    if viewModel.calculationSettings.mode == .frozen {
                        lockedLimitsSection
                    }
                }

                Section {
                    Button {
                        showingLogChange = true
                    } label: {
                        Label("Log Process Change", systemImage: "arrow.triangle.branch")
                    }
                } footer: {
                    Text("Log a process change to mark when the process changed. Control limits are re-calculated from that point onward and a line is drawn on the chart.")
                }

                if !viewModel.processChanges.isEmpty {
                    Section("Process Changes") {
                        ForEach(viewModel.processChanges.reversed()) { change in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Point \(change.dataPointIndex + 1)")
                                    .font(.subheadline).fontWeight(.semibold)
                                if !change.note.isEmpty {
                                    Text(change.note)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Text(change.createdAt.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                viewModel.deleteProcessChange(viewModel.processChanges.reversed()[idx])
                            }
                        }
                    }
                }

                if viewModel.calculationSettings.mode != .frozen {
                    Section {
                        Button {
                            viewModel.lockCurrentLimits()
                        } label: {
                            Label("Lock Current Limits", systemImage: "lock.fill")
                        }
                    } footer: {
                        Text("Locking freezes the centre line and control limits so new data points are compared against them instead of recalculating.")
                    }
                }
            }
            .navigationTitle("Chart Calculation")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: viewModel.calculationSettings.mode) { _ in
                // Sensible defaults when switching modes
                switch viewModel.calculationSettings.mode {
                case .lastN:
                    if viewModel.calculationSettings.windowSize < 2 {
                        viewModel.calculationSettings.windowSize = min(10, max(2, viewModel.dataPoints.count))
                    }
                case .fromPoint:
                    if let latest = viewModel.processChanges.last {
                        viewModel.calculationSettings.windowSize = latest.dataPointIndex
                    } else if viewModel.calculationSettings.windowSize <= 0 {
                        viewModel.calculationSettings.windowSize = max(0, viewModel.dataPoints.count / 2)
                    }
                default:
                    break
                }
                viewModel.saveChartSettings()
            }
            .onChange(of: viewModel.calculationSettings.windowSize) { _ in
                viewModel.saveChartSettings()
            }
            .sheet(isPresented: $showingLogChange) {
                LogProcessChangeView(viewModel: viewModel)
            }
        }
    }

    private var lockedLimitsSection: some View {
        Section("Locked Limits") {
            LabeledContent("Centre line", value: String(format: "%.3f", viewModel.calculationSettings.lockedCL ?? 0))
            LabeledContent("UCL", value: String(format: "%.3f", viewModel.calculationSettings.lockedUCL ?? 0))
            LabeledContent("LCL", value: String(format: "%.3f", viewModel.calculationSettings.lockedLCL ?? 0))
            Button(role: .destructive) {
                viewModel.unlockLimits()
            } label: {
                Label("Unlock Limits", systemImage: "lock.open")
            }
        }
    }
}

/// Small sheet to log a process change at a chosen point.
struct LogProcessChangeView: View {

    @ObservedObject var viewModel: MetricDetailViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var pointIndex: Int
    @State private var note = ""

    init(viewModel: MetricDetailViewModel) {
        self.viewModel = viewModel
        // Default to the most recent point
        _pointIndex = State(initialValue: max(0, viewModel.dataPoints.count - 1))
    }

    private var pointCount: Int { max(1, viewModel.dataPoints.count) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(
                        "At point \(pointIndex + 1) of \(pointCount)",
                        value: $pointIndex,
                        in: 0...max(0, pointCount - 1)
                    )
                    TextField("Note (optional)", text: $note, axis: .vertical)
                        .lineLimit(1...3)
                } header: {
                    Text("Process Change")
                } footer: {
                    Text("Control limits will be re-calculated using data from this point onward, and a dashed line marks the change on the chart.")
                }
            }
            .navigationTitle("Log Process Change")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Log") {
                        viewModel.logProcessChange(
                            at: pointIndex,
                            note: note.trimmingCharacters(in: .whitespaces)
                        )
                        dismiss()
                    }
                }
            }
        }
    }
}

/// Sheet for entering a single data point.
struct DataEntryView: View {

    @Environment(\.dismiss) private var dismiss
    @State private var valueText = ""
    @State private var timestamp = Date()
    let onSave: (Double, Date) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Value") {
                    TextField("Value", text: $valueText)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                }
                Section("Date") {
                    DatePicker("Recorded", selection: $timestamp, displayedComponents: [.date, .hourAndMinute])
                }
            }
            .navigationTitle("Add Data Point")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Save") {
                        if let value = Double(valueText) {
                            onSave(value, timestamp)
                        }
                        dismiss()
                    }
                    .disabled(Double(valueText) == nil)
                }
            }
        }
    }
}

/// Sheet showing raw data points in a table.
struct DataTableView: View {

    @Environment(\.dismiss) private var dismiss
    @State private var showingAddPoint = false
    let dataPoints: [DataPointRecord]
    let onDelete: (UUID) -> Void
    let onAdd: (Double, Date) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if dataPoints.isEmpty {
                    EmptyStateView(
                        title: "No Data Points",
                        systemImage: "chart.xyaxis.line",
                        message: "Tap + to add your first data point."
                    )
                } else {
                    List {
                        ForEach(dataPoints, id: \.id) { dp in
                            HStack {
                                Text(dp.value, format: .number.precision(.fractionLength(2)))
                                    .font(.body.monospacedDigit())
                                Spacer()
                                if let ts = dp.timestamp {
                                    Text(ts, format: .dateTime)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .onDelete { offsets in
                            for idx in offsets {
                                onDelete(dataPoints[idx].id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Data Points")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddPoint = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add Data Point")
                }
            }
            .sheet(isPresented: $showingAddPoint) {
                DataEntryView { value, date in
                    onAdd(value, date)
                }
            }
        }
    }
}
