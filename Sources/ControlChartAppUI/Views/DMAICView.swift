import SwiftUI
import ControlChartStore

/// DMAIC investigation form (paid tier).
public struct DMAICView: View {

    @StateObject private var vm: DMAICViewModel
    @Environment(\.dismiss) private var dismiss

    public init(specialCauseID: UUID, spcID: String, store: DuckDBControlChartStore, existingJSON: String? = nil) {
        self._vm = StateObject(wrappedValue: DMAICViewModel(
            specialCauseID: specialCauseID, store: store, existingJSON: existingJSON
        ))
        self.spcID = spcID
    }

    private let spcID: String

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text(spcID).font(.title2).fontWeight(.bold).foregroundColor(.red)
                        Spacer()
                        statusBadge
                    }
                }

                PhaseSection(title: "Define", icon: "scope", fields: $vm.content.define.fields, prompts: [
                    "problem": "What is the problem?",
                    "goal": "What is the goal?",
                    "scope": "What is in scope?",
                ])

                PhaseSection(title: "Measure", icon: "ruler", fields: $vm.content.measure.fields, prompts: [
                    "baseline": "What is the current baseline?",
                    "data_collection": "How was data collected?",
                ])

                PhaseSection(title: "Analyze", icon: "magnifyingglass", fields: $vm.content.analyze.fields, prompts: [
                    "root_cause": "What is the root cause?",
                    "tools_used": "What tools were used?",
                ])

                PhaseSection(title: "Improve", icon: "arrow.up.circle", fields: $vm.content.improve.fields, prompts: [
                    "solutions": "What solutions were implemented?",
                    "implementation_plan": "What was the implementation plan?",
                ])

                PhaseSection(title: "Control", icon: "checkmark.shield", fields: $vm.content.control.fields, prompts: [
                    "monitoring_plan": "How will it be monitored?",
                    "response_plan": "What is the response plan?",
                ])

                if let err = vm.errorMessage {
                    Section { Text(err).foregroundColor(.red).font(.caption) }
                }
            }
            .navigationTitle("DMAIC")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { vm.save(); dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .onAppear { vm.load() }
    }

    private var statusBadge: some View {
        Label(vm.isComplete ? "Complete" : "In Progress",
              systemImage: vm.isComplete ? "checkmark.circle.fill" : "pencil.circle")
            .foregroundColor(vm.isComplete ? .green : .orange)
            .font(.caption)
    }
}

// MARK: - Phase Section

struct PhaseSection: View {
    let title: String
    let icon: String
    @Binding var fields: [String: String]
    let prompts: [String: String]

    var body: some View {
        Section {
            ForEach(Array(prompts.keys.sorted()), id: \.self) { key in
                VStack(alignment: .leading, spacing: 4) {
                    Text(prompts[key] ?? key)
                        .font(.caption).fontWeight(.semibold).foregroundColor(.secondary)
                    TextEditor(text: Binding(
                        get: { fields[key] ?? "" },
                        set: { fields[key] = $0 }
                    ))
                    .font(.body)
                    .frame(minHeight: 60)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2)))
                }
            }
        } header: {
            Label(title, systemImage: icon).font(.headline)
        }
    }
}

// MARK: - ViewModel

public class DMAICViewModel: ObservableObject {
    @Published public var content: DMAICContent
    @Published public var errorMessage: String? = nil

    public var isComplete: Bool { content.isComplete }

    private let scID: UUID
    private let store: DuckDBControlChartStore
    private var investigationID: UUID?

    public init(specialCauseID: UUID, store: DuckDBControlChartStore, existingJSON: String? = nil) {
        self.scID = specialCauseID
        self.store = store
        self.content = existingJSON.map { DMAICContent.fromJSONString($0) } ?? DMAICContent()
    }

    public func load() {
        guard let inv = try? store.getInvestigation(specialCauseID: scID) else { return }
        investigationID = inv.id
        content = DMAICContent.fromJSONString(inv.content)
    }

    public func save() {
        let json = content.toJSONString()
        do {
            if let id = investigationID {
                try store.updateInvestigation(id: id, content: json, isComplete: content.isComplete)
            } else {
                investigationID = try store.createInvestigation(specialCauseID: scID, tier: .dmaic, content: json)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
