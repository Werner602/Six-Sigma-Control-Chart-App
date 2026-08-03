import SwiftUI
import CoreGraphics
import ControlChart
import ControlChartRendering
import ControlChartStore

/// A tappable control chart. Tap data points to see values/notes,
/// tap special causes to open a 3-legged 5-Why investigation.
public struct InteractiveChartView: View {

    let result: IMRResult
    let specialCauses: [SpecialCauseFlag]
    let dataPoints: [DataPointRecord]
    let store: DuckDBControlChartStore
    let metricID: UUID
    let chartType: ChartType?
    let processChangeIndices: [Int]

    @State private var pointNotes: [NoteRecord] = []
    @State private var investigationError: String?
    @State private var isPaidUser = false  // TODO: wire to StoreKit

    /// Single sheet presentation (one sheet modifier — avoids iOS 16 multi-sheet conflicts).
    private enum ActiveSheet: Identifiable {
        case pointDetails(DataPointRecord)
        case investigation(SpecialCauseFlag)

        var id: String {
            switch self {
            case .pointDetails(let dp): return "details-\(dp.id.uuidString)"
            case .investigation(let spc): return "investigation-\(spc.id)"
            }
        }
    }

    @State private var activeSheet: ActiveSheet? = nil

    public init(
        result: IMRResult,
        specialCauses: [SpecialCauseFlag],
        dataPoints: [DataPointRecord],
        store: DuckDBControlChartStore,
        metricID: UUID,
        chartType: ChartType? = nil,
        processChangeIndices: [Int] = []
    ) {
        self.result = result
        self.specialCauses = specialCauses
        self.dataPoints = dataPoints
        self.store = store
        self.metricID = metricID
        self.chartType = chartType
        self.processChangeIndices = processChangeIndices
    }

    public var body: some View {
        GeometryReader { geo in
            let layout = ChartLayout(result: result, chartRect: individualsChartRect(from: geo.size))
            let renderScale = Self.displayScale
            let renderSize = CGSize(width: geo.size.width * renderScale, height: geo.size.height * renderScale)

            ZStack(alignment: .topLeading) {
                // Rendered chart
                let specialIndices = Set(specialCauses.map { $0.dataPointIndex })
                let timestamps: [Date?] = dataPoints.map { $0.timestamp }
                let changeIndices = Set(processChangeIndices)
                if let cgImage = try? ChartRenderer.renderFullChart(
                    result: result,
                    size: renderSize,
                    specialCauseIndices: specialIndices,
                    timestamps: timestamps,
                    processChangeIndices: changeIndices
                ) {
                    Image(decorative: cgImage, scale: renderScale)
                        .frame(width: geo.size.width, height: geo.size.height)
                }

                // Chart type badge
                Text(chartType?.displayName ?? "I-MR")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.gray.opacity(0.15))
                    .cornerRadius(6)
                    .padding(8)

                // Tappable overlays on individuals chart data points
                ForEach(Array(layout.dataPointPositions.enumerated()), id: \.offset) { idx, pos in
                    let isSpecial = specialCauses.contains { $0.dataPointIndex == idx }
                    tappableDot(at: pos, isSpecial: isSpecial, index: idx)
                }
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .pointDetails(let dp):
                dataPointDetailsSheet(point: dp)
            case .investigation(let spc):
                investigationSheet(spc: spc)
            }
        }
    }

    /// Renders the chart bitmap at the display's pixel density so markers
    /// stay crisp and pixel-perfect on retina devices.
    private static var displayScale: CGFloat {
        #if os(iOS)
        return UIScreen.main.scale
        #else
        return 1.0
        #endif
    }

    // MARK: - Tappable overlay

    /// Invisible tap target over each data point. The rendered chart already
    /// draws the markers — the overlay only provides hit-testing (and a subtle
    /// ring on special causes so tappable SPCs are discoverable).
    private func tappableDot(at position: CGPoint, isSpecial: Bool, index: Int) -> some View {
        Button {
            handleTap(at: index)
        } label: {
            Circle()
                .fill(isSpecial ? Color.red.opacity(0.08) : Color.blue.opacity(0.05))
                .frame(width: isSpecial ? 36 : 28, height: isSpecial ? 36 : 28)
                .contentShape(Circle())
                .overlay(
                    Circle()
                        .stroke(
                            isSpecial ? Color.red.opacity(0.6) : Color.blue.opacity(0.3),
                            lineWidth: isSpecial ? 1.5 : 1.0
                        )
                )
        }
        .position(x: position.x, y: position.y)
        .buttonStyle(.plain)
        .accessibilityIdentifier(isSpecial ? "chart.spc.\(index)" : "chart.point.\(index)")
    }

    // MARK: - Tap handling

    private func handleTap(at index: Int) {
        guard index < dataPoints.count else { return }
        let dp = dataPoints[index]

        // Refresh notes for this point
        pointNotes = (try? store.getNotes(dataPointID: dp.id)) ?? []

        if let spc = specialCauses.first(where: { $0.dataPointIndex == index }) {
            // It's a special cause — open investigation (SCID resolved at sheet presentation)
            activeSheet = .investigation(spc)
        } else {
            // Regular data point — show details + notes
            activeSheet = .pointDetails(dp)
        }
    }

    // MARK: - Investigation sheet

    private func investigationSheet(spc: SpecialCauseFlag) -> some View {
        Group {
            if let scID = resolveInvestigationSCID(for: spc) {
                if isPaidUser {
                    DMAICView(
                        specialCauseID: scID,
                        spcID: spc.spcID,
                        store: store,
                        existingJSON: loadInvestigationJSON(specialCauseID: scID)
                    )
                } else {
                    FiveWhyView(
                        specialCauseID: scID,
                        spcID: spc.spcID,
                        store: store,
                        existingJSON: loadInvestigationJSON(specialCauseID: scID)
                    )
                }
            } else {
                VStack(spacing: 8) {
                    Text("Unable to open investigation")
                        .font(.headline)
                    Text("spc=\(spc.spcID) idx=\(spc.dataPointIndex) points=\(dataPoints.count)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    if let error = investigationError {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                    } else {
                        Text("scID=nil, no error captured")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Button("Close") { activeSheet = nil }
                        .buttonStyle(.bordered)
                }
                .padding()
            }
        }
    }

    /// Finds the existing special-cause record for the flag, or creates one.
    /// Returns the record's UUID, or nil on failure (investigationError set).
    private func resolveInvestigationSCID(for spc: SpecialCauseFlag) -> UUID? {
        guard spc.dataPointIndex < dataPoints.count else {
            investigationError = "Flag index \(spc.dataPointIndex) out of range (\(dataPoints.count) points)"
            return nil
        }
        let dpID = dataPoints[spc.dataPointIndex].id
        do {
            if let existing = try store.getSpecialCauses(metricID: metricID).first(where: {
                $0.dataPointID == dpID && $0.ruleViolated == spc.rule
            }) {
                return existing.id
            }
            let scID = try store.createSpecialCause(metricID: metricID, dataPointID: dpID, ruleViolated: spc.rule)
            return scID
        } catch {
            investigationError = error.localizedDescription
            return nil
        }
    }

    private func loadInvestigationJSON(specialCauseID: UUID) -> String? {
        guard let inv = try? store.getInvestigation(specialCauseID: specialCauseID) else { return nil }
        return inv.content
    }

    // MARK: - Data point details sheet

    private func dataPointDetailsSheet(point: DataPointRecord) -> some View {
        NavigationStack {
            List {
                Section("Value") {
                    Text(point.value, format: .number.precision(.fractionLength(2)))
                        .font(.title2)
                    if let ts = point.timestamp {
                        Text("Recorded: \(ts, format: .dateTime)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Section("Notes") {
                    if pointNotes.isEmpty {
                        Text("No notes for this data point.")
                            .foregroundColor(.secondary)
                    }
                    ForEach(pointNotes, id: \.id) { note in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.text)
                            Text(note.createdAt, format: .dateTime)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section {
                    AddNoteRow(dataPointID: point.id, store: store) {
                        pointNotes = (try? store.getNotes(dataPointID: point.id)) ?? []
                    }
                }
            }
            .navigationTitle("Data Point")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { activeSheet = nil }
                }
            }
        }
    }
}

// MARK: - Chart rect computation

/// The individuals-chart region of the full rendered I-MR chart.
/// (The renderer lays out individuals at the top 60%, MR at the bottom 40%.
/// Must match ChartRenderer.renderIndividualsChart's chartRect exactly.)
func individualsChartRect(from size: CGSize) -> CGRect {
    let margin: CGFloat = 50
    let individualsHeight = size.height * 0.6
    return CGRect(x: margin, y: 20, width: size.width - margin - 10, height: individualsHeight - 40)
}

// MARK: - Add Note Row

struct AddNoteRow: View {

    let dataPointID: UUID
    let store: DuckDBControlChartStore
    let onSaved: () -> Void

    @State private var text = ""

    var body: some View {
        HStack {
            TextField("Add note...", text: $text)
                .textFieldStyle(.roundedBorder)
            Button("Save") {
                let trimmed = text.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { return }
                if (try? store.createNote(dataPointID: dataPointID, text: trimmed)) != nil {
                    text = ""
                    onSaved()
                }
            }
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}
