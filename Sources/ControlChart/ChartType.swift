import Foundation

/// Supported control chart types with tier assignment.
public enum ChartType: String, CaseIterable, Codable, Sendable {
    case imr    // Individuals & Moving Range
    case xbarR  // X-bar & R (subgrouped)
    case p      // Proportion defective
    case u      // Defects per unit
    case c      // Defect counts
    case g      // Geometric (time-between-events)
    case q      // Q-chart (non-parametric)

    public var displayName: String {
        switch self {
        case .imr: return "I-MR"
        case .xbarR: return "X-bar R"
        case .p: return "P"
        case .u: return "U"
        case .c: return "C"
        case .g: return "G"
        case .q: return "Q"
        }
    }

    public var isPaid: Bool { self != .imr }

    public var minDataPoints: Int {
        switch self {
        case .imr: return 2
        case .xbarR: return 2 // 2 subgroups minimum
        case .p, .u: return 1
        case .c, .g, .q: return 1
        }
    }

    /// Suggest the best chart type based on data characteristics.
    public static func suggest(dataPoints: [Double]) -> ChartType {
        guard dataPoints.count >= 2 else { return .imr }
        let values = dataPoints
        let allIntegers = values.allSatisfy { $0 == floor($0) && $0 >= 0 }
        let allBetween0and1 = values.allSatisfy { $0 >= 0 && $0 <= 1 }
        let variance = values.variance
        let mean = values.reduce(0, +) / Double(values.count)

        if allBetween0and1 { return .p }          // proportions (0-1)
        if allIntegers && mean > 0 && variance > mean * 0.8 {
            return .c                              // count data with mean ≈ variance
        }
        return .imr                                // default: continuous
    }
}

extension Array where Element == Double {
    var variance: Double {
        let mean = reduce(0, +) / Double(count)
        return reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(count)
    }
}
