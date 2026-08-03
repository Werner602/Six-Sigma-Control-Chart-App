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

/// A corrective action with ownership and a due date, recorded against an
/// email address so reminders can be sent in future.
public struct CorrectiveAction: Codable, Equatable, Identifiable {
    public var id: UUID
    public var text: String
    public var owner: String
    public var email: String
    public var dueDate: Date?

    public init(
        id: UUID = UUID(),
        text: String = "",
        owner: String = "",
        email: String = "",
        dueDate: Date? = nil
    ) {
        self.id = id
        self.text = text
        self.owner = owner
        self.email = email
        self.dueDate = dueDate
    }

    public var hasValidEmail: Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("@"), trimmed.contains("."), trimmed.count >= 5 else { return false }
        return true
    }
}

/// The three legs of a 5-Why RCA investigation.
public struct ThreeLeggedFiveWhy: Codable, Equatable {
    public var failure: FiveWhyLeg       // Why did it happen?
    public var detection: FiveWhyLeg     // Why wasn't it detected?
    public var systemic: FiveWhyLeg      // Why did the system allow it?

    public var correctiveActions: [CorrectiveAction]

    public init(
        failure: FiveWhyLeg = FiveWhyLeg(),
        detection: FiveWhyLeg = FiveWhyLeg(),
        systemic: FiveWhyLeg = FiveWhyLeg(),
        correctiveActions: [CorrectiveAction] = []
    ) {
        self.failure = failure
        self.detection = detection
        self.systemic = systemic
        self.correctiveActions = correctiveActions
    }

    // MARK: Codable (backward compatible with legacy `[String]` actions)

    private enum CodingKeys: String, CodingKey {
        case failure, detection, systemic, correctiveActions
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        failure = try container.decodeIfPresent(FiveWhyLeg.self, forKey: .failure) ?? FiveWhyLeg()
        detection = try container.decodeIfPresent(FiveWhyLeg.self, forKey: .detection) ?? FiveWhyLeg()
        systemic = try container.decodeIfPresent(FiveWhyLeg.self, forKey: .systemic) ?? FiveWhyLeg()

        if let structured = try? container.decodeIfPresent([CorrectiveAction].self, forKey: .correctiveActions) {
            correctiveActions = structured
        } else if let legacy = try? container.decodeIfPresent([String].self, forKey: .correctiveActions) {
            // Older versions stored actions as plain strings — migrate them.
            correctiveActions = legacy.map { CorrectiveAction(text: $0) }
        } else {
            correctiveActions = []
        }
    }

    public var isComplete: Bool {
        failure.isComplete && detection.isComplete && systemic.isComplete && !correctiveActions.isEmpty
    }

    public func toJSONString() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Self.investigationDateFormatter.string(from: date))
        }
        guard let data = try? encoder.encode(self),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    public static func fromJSONString(_ json: String) -> ThreeLeggedFiveWhy {
        guard let data = json.data(using: .utf8) else { return ThreeLeggedFiveWhy() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = investigationDateFormatter.date(from: string) {
                return date
            }
            // Fall back to whole-second ISO8601 (older data)
            let wholeSecond = ISO8601DateFormatter()
            if let date = wholeSecond.date(from: string) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unparseable date: \(string)")
        }
        guard let result = try? decoder.decode(ThreeLeggedFiveWhy.self, from: data) else {
            return ThreeLeggedFiveWhy()
        }
        return result
    }

    /// ISO8601 with fractional seconds (lossless date round-trip).
    private static let investigationDateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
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
