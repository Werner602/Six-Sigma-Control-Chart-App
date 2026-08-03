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
                        CorrectiveActionRow(action: $viewModel.investigation.correctiveActions[idx])
                    }
                    .onDelete { viewModel.investigation.correctiveActions.remove(atOffsets: $0) }

                    Button(action: { viewModel.investigation.correctiveActions.append(CorrectiveAction()) }) {
                        Label("Add Action", systemImage: "plus.circle")
                    }
                } header: {
                    Label("Corrective Actions", systemImage: "checklist")
                } footer: {
                    Text("Each action needs an owner and due date. The owner's email is recorded for future reminders.")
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

// MARK: - Corrective Action Row

/// One corrective action: description, owner, email, due date.
struct CorrectiveActionRow: View {

    @Binding var action: CorrectiveAction
    @State private var showDueDatePicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Action description", text: $action.text, axis: .vertical)
                .lineLimit(1...3)

            HStack(spacing: 8) {
                Image(systemName: "person.fill")
                    .foregroundColor(.secondary)
                TextField("Action owner", text: $action.owner)
            }

            HStack(spacing: 8) {
                Image(systemName: "envelope.fill")
                    .foregroundColor(.secondary)
                TextField("Owner email", text: $action.email)
                    #if os(iOS)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    #endif
            }
            if !action.email.isEmpty && !action.hasValidEmail {
                Text("Enter a valid email address")
                    .font(.caption2)
                    .foregroundColor(.orange)
            }

            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .foregroundColor(.secondary)
                Button {
                    withAnimation { showDueDatePicker.toggle() }
                } label: {
                    Text(dueDateLabel)
                        .foregroundColor(action.dueDate == nil ? .secondary : .primary)
                }
                Spacer()
                if action.dueDate != nil {
                    Button(role: .destructive) {
                        action.dueDate = nil
                        showDueDatePicker = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }

            if showDueDatePicker || action.dueDate != nil {
                DatePicker(
                    "Due",
                    selection: Binding(
                        get: { action.dueDate ?? Date() },
                        set: { action.dueDate = $0 }
                    ),
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.compact)
            }
        }
        .padding(.vertical, 4)
    }

    private var dueDateLabel: String {
        guard let due = action.dueDate else { return "Set due date" }
        return due.formatted(date: .abbreviated, time: .shortened)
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
