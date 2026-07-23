import Foundation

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

    public static func computeIMR(values: [Double]) -> IMRResult {
        let mean = values.reduce(0, +) / Double(values.count)
        let movingRanges = computeMovingRanges(values)
        let meanMR = movingRanges.isEmpty ? 0 : movingRanges.reduce(0, +) / Double(movingRanges.count)

        let ucl = mean + E2 * meanMR
        let lcl = max(mean - E2 * meanMR, 0)
        let mrUCL = D4 * meanMR
        let mrLCL = D3 * meanMR

        return IMRResult(
            centreLine: mean,
            ucl: ucl,
            lcl: lcl,
            values: values,
            movingRanges: movingRanges,
            meanMovingRange: meanMR,
            mrUCL: mrUCL,
            mrLCL: mrLCL
        )
    }

    static func computeMovingRanges(_ values: [Double]) -> [Double] {
        guard values.count >= 2 else { return [] }
        return (1..<values.count).map { abs(values[$0] - values[$0 - 1]) }
    }
}
