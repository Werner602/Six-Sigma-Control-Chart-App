import Foundation

/// Each phase of the DMAIC framework.
public struct DMAICPhase: Codable, Equatable {
    public var fields: [String: String]

    public init(fields: [String: String] = [:]) {
        self.fields = fields
    }

    public var isComplete: Bool {
        !fields.values.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty })
    }
}

/// Complete DMAIC investigation content (paid tier).
public struct DMAICContent: Codable, Equatable {
    public var define: DMAICPhase    // Problem, Goal, Scope
    public var measure: DMAICPhase   // Baseline, Data Collection
    public var analyze: DMAICPhase   // Root Cause, Tools Used
    public var improve: DMAICPhase   // Solutions[], Implementation Plan
    public var control: DMAICPhase   // Monitoring Plan, Response Plan

    public init(
        define: DMAICPhase = DMAICPhase(fields: ["problem": "", "goal": "", "scope": ""]),
        measure: DMAICPhase = DMAICPhase(fields: ["baseline": "", "data_collection": ""]),
        analyze: DMAICPhase = DMAICPhase(fields: ["root_cause": "", "tools_used": ""]),
        improve: DMAICPhase = DMAICPhase(fields: ["solutions": "", "implementation_plan": ""]),
        control: DMAICPhase = DMAICPhase(fields: ["monitoring_plan": "", "response_plan": ""])
    ) {
        self.define = define
        self.measure = measure
        self.analyze = analyze
        self.improve = improve
        self.control = control
    }

    public var isComplete: Bool {
        define.isComplete && measure.isComplete && analyze.isComplete && improve.isComplete && control.isComplete
    }

    public func toJSONString() -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = .prettyPrinted
        return (try? String(data: enc.encode(self), encoding: .utf8)) ?? "{}"
    }

    public static func fromJSONString(_ json: String) -> DMAICContent {
        guard let data = json.data(using: .utf8),
              let result = try? JSONDecoder().decode(DMAICContent.self, from: data) else {
            return DMAICContent()
        }
        return result
    }
}
