import SwiftUI
import ControlChartStore

/// Full 3-legged 5-Why investigation form.
public struct FiveWhyView: View {

    @StateObject private var viewModel: ThreeLeggedFiveWhyViewModel
    @Environment(\.dismiss) private var dismiss

    public init(specialCauseID: UUID, spcID: String, store: DuckDBControlChartStore, existingJSON: String? = nil) {
        self._viewModel = StateObject(wrappedValue: ThreeLeggedFiveWhyViewModel(
            specialCauseID: specialCauseID,
            store: store,
            existingJSON: existingJSON
        ))
        self.spcID = spcID
    }

    private let spcID: String

    public var body: some View {
        NavigationStack {
            Form {
                // Header
                Section {
                    HStack {
                        Text(spcID)
                            .font(.title2).fontWeight(.bold)
                            .foregroundColor(.red)
                        Spacer()
                        if viewModel.isComplete {
                            Label("Complete", systemImage: "checkmark.circle.fill")
                                .foregroundColor(.green)
                        } else {
                            Label("In Progress", systemImage: "pencil.circle")
                                .foregroundColor(.orange)
                        }
                    }
                }

                // Leg 1: Why did it happen?
                FiveWhyLegView(
                    viewModel: viewModel.failureLeg,
                    color: .red,
                    systemImage: "wrench.fill"
                )

                // Leg 2: Why wasn't it detected?
                FiveWhyLegView(
                    viewModel: viewModel.detectionLeg,
                    color: .orange,
                    systemImage: "eye.fill"
                )

                // Leg 3: Why did the system allow it?
                FiveWhyLegView(
                    viewModel: viewModel.systemicLeg,
                    color: .blue,
                    systemImage: "building.columns.fill"
                )

                // Corrective Actions
                Section {
                    ForEach(viewModel.investigation.correctiveActions.indices, id: \.self) { idx in
                        TextField("Action \(idx + 1)", text: $viewModel.investigation.correctiveActions[idx])
                    }
                    .onDelete { viewModel.investigation.correctiveActions.remove(atOffsets: $0) }

                    Button(action: { viewModel.investigation.correctiveActions.append("") }) {
                        Label("Add Action", systemImage: "plus.circle")
                    }
                } header: {
                    Label("Corrective Actions", systemImage: "checklist")
                }

                // Error
                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle("5-Why RCA")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Button("Save") {
                            viewModel.save()
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onAppear { viewModel.load() }
    }
}

// MARK: - Single Leg View

struct FiveWhyLegView: View {

    @ObservedObject var viewModel: FiveWhyLegViewModel
    let color: Color
    let systemImage: String

    var body: some View {
        Section {
            // Problem statement
            VStack(alignment: .leading, spacing: 4) {
                Text("Problem")
                    .font(.caption).fontWeight(.semibold).foregroundColor(.secondary)
                TextField("What happened?", text: $viewModel.leg.problem)
                    .textFieldStyle(.roundedBorder)
            }

            // 5 Whys
            ForEach(0..<5, id: \.self) { idx in
                VStack(alignment: .leading, spacing: 4) {
                    Text("Why \(idx + 1)?")
                        .font(.caption).fontWeight(.semibold).foregroundColor(.secondary)
                    TextField("Because...", text: $viewModel.leg.whys[idx])
                        .textFieldStyle(.roundedBorder)
                }
            }

            // Root cause
            VStack(alignment: .leading, spacing: 4) {
                Text("Root Cause")
                    .font(.caption).fontWeight(.semibold).foregroundColor(.secondary)
                TextField("The fundamental reason...", text: $viewModel.leg.rootCause)
                    .textFieldStyle(.roundedBorder)
            }
        } header: {
            Label(viewModel.title, systemImage: systemImage)
                .foregroundColor(color)
                .font(.headline)
        }
    }
}
