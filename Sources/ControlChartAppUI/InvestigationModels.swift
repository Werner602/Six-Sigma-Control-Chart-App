import Foundation
import SwiftUI
import ControlChartStore

/// A single leg of the 3-legged 5-Why investigation.
public struct FiveWhyLeg: Codable, Equatable {
    public var problem: String
    public var whys: [String]
    public var rootCause: String

    public init(problem: String = "", whys: [String] = .init(repeating: "", count: 5), rootCause: String = "") {
        self.problem = problem
        self.whys = whys
        self.rootCause = rootCause
    }

    public var isComplete: Bool {
        !problem.isEmpty &&
        whys.allSatisfy { !$0.isEmpty } &&
        !rootCause.isEmpty
    }
}

/// The three legs of a 5-Why RCA investigation.
public struct ThreeLeggedFiveWhy: Codable, Equatable {
    public var failure: FiveWhyLeg       // Why did it happen?
    public var detection: FiveWhyLeg     // Why wasn't it detected?
    public var systemic: FiveWhyLeg      // Why did the system allow it?

    public var correctiveActions: [String]

    public init(
        failure: FiveWhyLeg = FiveWhyLeg(),
        detection: FiveWhyLeg = FiveWhyLeg(),
        systemic: FiveWhyLeg = FiveWhyLeg(),
        correctiveActions: [String] = []
    ) {
        self.failure = failure
        self.detection = detection
        self.systemic = systemic
        self.correctiveActions = correctiveActions
    }

    public var isComplete: Bool {
        failure.isComplete && detection.isComplete && systemic.isComplete && !correctiveActions.isEmpty
    }

    public func toJSONString() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        guard let data = try? encoder.encode(self),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    public static func fromJSONString(_ json: String) -> ThreeLeggedFiveWhy {
        guard let data = json.data(using: .utf8),
              let result = try? JSONDecoder().decode(ThreeLeggedFiveWhy.self, from: data) else {
            return ThreeLeggedFiveWhy()
        }
        return result
    }
}

/// ViewModel for a single leg of the 5-Why investigation.
public class FiveWhyLegViewModel: ObservableObject {
    @Published public var leg: FiveWhyLeg
    public let title: String
    public let icon: String

    public init(leg: FiveWhyLeg, title: String, icon: String) {
        self.leg = leg
        self.title = title
        self.icon = icon
    }
}

/// ViewModel for the complete 3-legged 5-Why investigation.
public class ThreeLeggedFiveWhyViewModel: ObservableObject {

    @Published public var investigation: ThreeLeggedFiveWhy
    @Published public var errorMessage: String? = nil
    @Published public var isSaving = false

    public let failureLeg: FiveWhyLegViewModel
    public let detectionLeg: FiveWhyLegViewModel
    public let systemicLeg: FiveWhyLegViewModel

    public var isComplete: Bool { investigation.isComplete }

    private let specialCauseID: UUID
    private let store: DuckDBControlChartStore
    private var investigationID: UUID? = nil

    public init(specialCauseID: UUID, store: DuckDBControlChartStore, existingJSON: String? = nil) {
        self.specialCauseID = specialCauseID
        self.store = store

        let inv = existingJSON.map { ThreeLeggedFiveWhy.fromJSONString($0) } ?? ThreeLeggedFiveWhy()
        self.investigation = inv

        self.failureLeg = FiveWhyLegViewModel(
            leg: inv.failure,
            title: "Why did it happen?",
            icon: "wrench"
        )
        self.detectionLeg = FiveWhyLegViewModel(
            leg: inv.detection,
            title: "Why wasn't it detected?",
            icon: "eye"
        )
        self.systemicLeg = FiveWhyLegViewModel(
            leg: inv.systemic,
            title: "Why did the system allow it?",
            icon: "building.columns"
        )
    }

    public func load() {
        guard let invRecord = try? store.getInvestigation(specialCauseID: specialCauseID) else { return }
        investigationID = invRecord.id
        let loaded = ThreeLeggedFiveWhy.fromJSONString(invRecord.content)
        investigation = loaded
        failureLeg.leg = loaded.failure
        detectionLeg.leg = loaded.detection
        systemicLeg.leg = loaded.systemic
    }

    public func save() {
        isSaving = true
        errorMessage = nil

        // Sync leg data back
        investigation.failure = failureLeg.leg
        investigation.detection = detectionLeg.leg
        investigation.systemic = systemicLeg.leg

        let json = investigation.toJSONString()
        let complete = investigation.isComplete

        do {
            if let invID = investigationID {
                try store.updateInvestigation(id: invID, content: json, isComplete: complete)
            } else {
                let id = try store.createInvestigation(
                    specialCauseID: specialCauseID,
                    tier: .fiveWhy,
                    content: json
                )
                investigationID = id
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isSaving = false
    }
}
