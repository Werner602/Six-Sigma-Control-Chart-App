import Foundation

/// How control limits are calculated for a metric.
public enum ChartCalculationMode: String, Codable, CaseIterable, Sendable {
    /// Limits from all data points.
    case all
    /// Limits from the last `windowSize` points only.
    case lastN
    /// Limits re-calculated from a process-change point onward.
    case fromPoint
    /// Limits are locked — new data is plotted against frozen control stats.
    case frozen

    public var displayName: String {
        switch self {
        case .all: return "All points"
        case .lastN: return "Last N points"
        case .fromPoint: return "From process change"
        case .frozen: return "Locked limits"
        }
    }
}

/// Per-metric control-limit calculation settings.
public struct ChartCalculationSettings: Codable, Equatable, Sendable {
    public var mode: ChartCalculationMode
    /// For `.lastN`: number of recent points; for `.fromPoint`: 0-based index
    /// of the first point after the process change.
    public var windowSize: Int
    /// Frozen control stats (set when the user locks the limits).
    public var lockedCL: Double?
    public var lockedUCL: Double?
    public var lockedLCL: Double?

    public init(
        mode: ChartCalculationMode = .all,
        windowSize: Int = 0,
        lockedCL: Double? = nil,
        lockedUCL: Double? = nil,
        lockedLCL: Double? = nil
    ) {
        self.mode = mode
        self.windowSize = windowSize
        self.lockedCL = lockedCL
        self.lockedUCL = lockedUCL
        self.lockedLCL = lockedLCL
    }

    public func toJSONString() -> String {
        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(self),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    public static func fromJSONString(_ json: String) -> ChartCalculationSettings {
        guard let data = json.data(using: .utf8),
              let result = try? JSONDecoder().decode(ChartCalculationSettings.self, from: data) else {
            return ChartCalculationSettings()
        }
        return result
    }
}

public struct IMRResult {
    public let centreLine: Double
    public let ucl: Double
    public let lcl: Double
    public let values: [Double]
    public let movingRanges: [Double]
    public let meanMovingRange: Double
    public let mrUCL: Double
    public let mrLCL: Double

    /// Estimated sigma from moving range: σ̂ = MR̄ / d₂ (d₂ = 1.128 for n=2)
    public var estimatedSigma: Double {
        meanMovingRange / 1.128
    }

    public init(
        centreLine: Double,
        ucl: Double,
        lcl: Double,
        values: [Double],
        movingRanges: [Double],
        meanMovingRange: Double,
        mrUCL: Double,
        mrLCL: Double
    ) {
        self.centreLine = centreLine
        self.ucl = ucl
        self.lcl = lcl
        self.values = values
        self.movingRanges = movingRanges
        self.meanMovingRange = meanMovingRange
        self.mrUCL = mrUCL
        self.mrLCL = mrLCL
    }
}

public enum ControlChartEngine {

    // I-MR chart constants for moving range of 2
    private static let E2 = 2.660
    private static let D4 = 3.267
    private static let D3 = 0.0

    public static func computeIMR(values: [Double], settings: ChartCalculationSettings = .init()) -> IMRResult {
        // Select the calculation window
        let calcValues: [Double]
        switch settings.mode {
        case .all, .frozen:
            calcValues = values
        case .lastN:
            let n = max(2, settings.windowSize)
            calcValues = Array(values.suffix(n))
        case .fromPoint:
            let from = min(max(0, settings.windowSize), max(0, values.count - 2))
            calcValues = Array(values.dropFirst(from))
        }

        let mean = calcValues.reduce(0, +) / Double(calcValues.count)
        let movingRanges = computeMovingRanges(calcValues)
        let meanMR = movingRanges.isEmpty ? 0 : movingRanges.reduce(0, +) / Double(movingRanges.count)

        let ucl: Double
        let lcl: Double
        let centreLine: Double
        let effectiveMeanMR: Double

        if settings.mode == .frozen, let lockedUCL = settings.lockedUCL, let lockedLCL = settings.lockedLCL, let lockedCL = settings.lockedCL {
            // Locked limits: plot against frozen control stats
            centreLine = lockedCL
            ucl = lockedUCL
            lcl = lockedLCL
            effectiveMeanMR = meanMR > 0 ? meanMR : (lockedUCL - lockedCL) / E2
        } else {
            centreLine = mean
            ucl = mean + E2 * meanMR
            lcl = max(mean - E2 * meanMR, 0)
            effectiveMeanMR = meanMR
        }

        let mrUCL = D4 * effectiveMeanMR
        let mrLCL = D3 * effectiveMeanMR

        return IMRResult(
            centreLine: centreLine,
            ucl: ucl,
            lcl: lcl,
            values: values,
            movingRanges: computeMovingRanges(values),
            meanMovingRange: effectiveMeanMR,
            mrUCL: mrUCL,
            mrLCL: mrLCL
        )
    }

    static func computeMovingRanges(_ values: [Double]) -> [Double] {
        guard values.count >= 2 else { return [] }
        return (1..<values.count).map { abs(values[$0] - values[$0 - 1]) }
    }
}
