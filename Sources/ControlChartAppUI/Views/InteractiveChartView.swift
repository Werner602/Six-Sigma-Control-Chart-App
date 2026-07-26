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

    @State private var selectedPoint: DataPointRecord?
    @State private var selectedSPC: SpecialCauseFlag?
    @State private var showingDetails = false
    @State private var showingInvestigation = false
    @State private var pointNotes: [NoteRecord] = []
    @State private var investigationSCID: UUID?

    public init(
        result: IMRResult,
        specialCauses: [SpecialCauseFlag],
        dataPoints: [DataPointRecord],
        store: DuckDBControlChartStore,
        metricID: UUID
    ) {
        self.result = result
        self.specialCauses = specialCauses
        self.dataPoints = dataPoints
        self.store = store
        self.metricID = metricID
    }

    @State private var isPaidUser = false

    public var body: some View {
        GeometryReader { geo in
            let chartRect = ChartRect.compute(from: geo.size)
            let layout = ChartLayout(result: result, chartRect: chartRect.individuals)
            let mrLayout = MRLayout(result: result, chartRect: chartRect.mr, individualsDataPointCount: result.values.count)

            ZStack(alignment: .topLeading) {
                // Rendered chart
                if let cgImage = try? ChartRenderer.renderFullChart(result: result, size: geo.size) {
                    Image(decorative: cgImage, scale: 1.0)
                        .frame(width: geo.size.width, height: geo.size.height)
                }

                // Tappable overlays on individuals chart data points
                ForEach(Array(layout.dataPointPositions.enumerated()), id: \.offset) { idx, pos in
                    let isSpecial = specialCauses.contains { $0.dataPointIndex == idx }
                    tappableDot(at: pos, isSpecial: isSpecial, index: idx)
                }
            }
        }
        .sheet(isPresented: $showingDetails) {
            dataPointDetailsSheet
        }
        .sheet(isPresented: $showingInvestigation) {
            investigationSheet
        }
    }

    // MARK: - Tappable overlay

    private func tappableDot(at position: CGPoint, isSpecial: Bool, index: Int) -> some View {
        Button {
            handleTap(at: index)
        } label: {
            Circle()
                .fill(isSpecial ? Color.red.opacity(0.3) : Color.blue.opacity(0.15))
                .frame(width: isSpecial ? 30 : 22, height: isSpecial ? 30 : 22)
                .overlay(
                    Circle()
                        .stroke(isSpecial ? Color.red : Color.blue, lineWidth: 1.5)
                )
        }
        .position(x: position.x, y: position.y)
        .buttonStyle(.plain)
    }

    // MARK: - Tap handling

    private func handleTap(at index: Int) {
        guard index < dataPoints.count else { return }
        let dp = dataPoints[index]

        // Refresh notes for this point
        pointNotes = (try? store.getNotes(dataPointID: dp.id)) ?? []

        if let spc = specialCauses.first(where: { $0.dataPointIndex == index }) {
            // It's a special cause — open investigation
            selectedSPC = spc
            resolveInvestigationSCID(for: spc)
            showingInvestigation = true
        } else {
            // Regular data point — show details + notes
            selectedPoint = dp
            showingDetails = true
        }
    }

    // MARK: - Investigation sheet

    private var investigationSheet: some View {
        Group {
            if let spc = selectedSPC, let scID = investigationSCID {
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
                Text("Unable to open investigation")
            }
        }
    }

    private func resolveInvestigationSCID(for spc: SpecialCauseFlag) {
        guard spc.dataPointIndex < dataPoints.count else { return }
        let dpID = dataPoints[spc.dataPointIndex].id
        if let existing = try? store.getSpecialCauses(metricID: metricID).first(where: {
            $0.dataPointID == dpID && $0.ruleViolated == spc.rule
        }) {
            investigationSCID = existing.id
            return
        }
        investigationSCID = try? store.createSpecialCause(metricID: metricID, dataPointID: dpID, ruleViolated: spc.rule)
    }

    private func loadInvestigationJSON(specialCauseID: UUID) -> String? {
        guard let inv = try? store.getInvestigation(specialCauseID: specialCauseID) else { return nil }
        return inv.content
    }

    // MARK: - Data point details sheet

    private var dataPointDetailsSheet: some View {
        NavigationStack {
            List {
                if let dp = selectedPoint {
                    Section("Value") {
                        Text(dp.value, format: .number.precision(.fractionLength(2)))
                            .font(.title2)
                        if let ts = dp.timestamp {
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
                        AddNoteRow(dataPointID: dp.id, store: store) {
                            pointNotes = (try? store.getNotes(dataPointID: dp.id)) ?? []
                        }
                    }
                }
            }
            .navigationTitle("Data Point")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showingDetails = false }
                }
            }
        }
    }
}

// MARK: - Chart rect computation

struct ChartRect {
    let individuals: CGRect
    let mr: CGRect

    static func compute(from size: CGSize) -> ChartRect {
        let margin: CGFloat = 50
        let indHeight = size.height * 0.6
        let mrHeight = size.height * 0.4

        return ChartRect(
            individuals: CGRect(x: margin, y: 10, width: max(size.width - margin - 10, 50), height: max(indHeight - 20, 50)),
            mr: CGRect(x: margin, y: indHeight + 10, width: max(size.width - margin - 10, 50), height: max(mrHeight - 20, 50))
        )
    }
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
                try? store.createNote(dataPointID: dataPointID, text: trimmed)
                text = ""
                onSaved()
            }
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}
