import Foundation

// MARK: - X-bar R Chart

public struct XBarRResult {
    public let grandMean: Double
    public let meanRange: Double
    public let uclX: Double
    public let lclX: Double
    public let uclR: Double
    public let lclR: Double
    public let subgroupMeans: [Double]
    public let subgroupRanges: [Double]

    /// A2 constant by subgroup size
    public static func A2(n: Int) -> Double {
        [0, 0, 1.880, 1.023, 0.729, 0.577, 0.483, 0.419, 0.373, 0.337, 0.308][n]
    }

    /// D4 constant by subgroup size
    public static func D4(n: Int) -> Double {
        [0, 0, 3.267, 2.574, 2.282, 2.114, 2.004, 1.924, 1.864, 1.816, 1.777][n]
    }

    /// D3 constant by subgroup size
    public static func D3(n: Int) -> Double {
        [0, 0, 0, 0, 0, 0, 0, 0.076, 0.136, 0.184, 0.223][n]
    }
}

// MARK: - P Chart

public struct PChartResult {
    public let pBar: Double
    public let cl: Double
    public let uclValues: [Double]
    public let lclValues: [Double]
    public let proportions: [Double]
}

// MARK: - C Chart

public struct CChartResult {
    public let cBar: Double
    public let cl: Double
    public let ucl: Double
    public let lcl: Double
    public let values: [Double]
}

// MARK: - U Chart

public struct UChartResult {
    public let uBar: Double
    public let cl: Double
    public let uclValues: [Double]
    public let lclValues: [Double]
    public let rates: [Double]
}

// MARK: - G Chart

public struct GChartResult {
    public let mean: Double
    public let cl: Double
    public let ucl: Double
    public let lcl: Double
    public let values: [Double]
}

// MARK: - Engine Extension

public extension ControlChartEngine {

    /// X-bar R chart for subgrouped continuous data.
    static func computeXBarR(subgroups: [[Double]]) -> XBarRResult {
        let n = subgroups.first?.count ?? 2
        let means = subgroups.map { $0.reduce(0, +) / Double($0.count) }
        let ranges = subgroups.map { ($0.max() ?? 0) - ($0.min() ?? 0) }
        let grandMean = means.reduce(0, +) / Double(means.count)
        let meanRange = ranges.reduce(0, +) / Double(ranges.count)

        let A2 = XBarRResult.A2(n: n)
        let D4 = XBarRResult.D4(n: n)
        let D3 = XBarRResult.D3(n: n)

        return XBarRResult(
            grandMean: grandMean, meanRange: meanRange,
            uclX: grandMean + A2 * meanRange, lclX: grandMean - A2 * meanRange,
            uclR: D4 * meanRange, lclR: D3 * meanRange,
            subgroupMeans: means, subgroupRanges: ranges
        )
    }

    /// P chart for proportion defective data.
    static func computePChart(data: [(defect: Int, total: Int)]) -> PChartResult {
        let totalDefects = data.reduce(0) { $0 + $1.defect }
        let totalItems = data.reduce(0) { $0 + $1.total }
        let pBar = Double(totalDefects) / Double(totalItems)

        var uclValues: [Double] = []
        var lclValues: [Double] = []
        let proportions = data.map { Double($0.defect) / Double($0.total) }

        for (_, total) in data {
            let n = Double(total)
            let se = sqrt(pBar * (1 - pBar) / n)
            uclValues.append(pBar + 3 * se)
            lclValues.append(max(pBar - 3 * se, 0))
        }

        return PChartResult(pBar: pBar, cl: pBar, uclValues: uclValues, lclValues: lclValues, proportions: proportions)
    }

    /// C chart for defect counts with constant sample size.
    static func computeCChart(defects: [Double]) -> CChartResult {
        let cBar = defects.reduce(0, +) / Double(defects.count)
        let se = sqrt(cBar)
        return CChartResult(
            cBar: cBar, cl: cBar,
            ucl: cBar + 3 * se, lcl: max(cBar - 3 * se, 0),
            values: defects
        )
    }

    /// U chart for defects per unit with varying sample size.
    static func computeUChart(data: [(defects: Int, units: Double)]) -> UChartResult {
        let totalDefects = data.reduce(0) { $0 + $1.defects }
        let totalUnits = data.reduce(0) { $0 + $1.units }
        let uBar = Double(totalDefects) / totalUnits

        var uclValues: [Double] = []
        var lclValues: [Double] = []
        let rates = data.map { Double($0.defects) / $0.units }

        for (_, units) in data {
            let se = sqrt(uBar / units)
            uclValues.append(uBar + 3 * se)
            lclValues.append(max(uBar - 3 * se, 0))
        }

        return UChartResult(uBar: uBar, cl: uBar, uclValues: uclValues, lclValues: lclValues, rates: rates)
    }

    /// G chart for time-between-events (geometric distribution).
    static func computeGChart(values: [Double]) -> GChartResult {
        let mean = values.reduce(0, +) / Double(values.count)
        return GChartResult(
            mean: mean, cl: mean,
            ucl: mean * 3.687, lcl: 0,
            values: values
        )
    }

    /// Q chart — non-parametric using median + MAD for robustness.
    /// Q-values are approximately standard normal: CL=0, UCL=+3, LCL=-3.
    static func computeQChart(values: [Double]) -> QChartResult {
        let sorted = values.sorted()
        let median: Double
        if sorted.count % 2 == 0 {
            median = (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
        } else {
            median = sorted[sorted.count / 2]
        }
        let absoluteDeviations = values.map { abs($0 - median) }.sorted()
        let mad: Double
        if absoluteDeviations.count % 2 == 0 {
            mad = (absoluteDeviations[absoluteDeviations.count / 2 - 1] + absoluteDeviations[absoluteDeviations.count / 2]) / 2
        } else {
            mad = absoluteDeviations[absoluteDeviations.count / 2]
        }
        let madConsistent = mad * 1.4826  // scale to σ

        let qValues = madConsistent > 0
            ? values.map { ($0 - median) / madConsistent }
            : [Double](repeating: 0, count: values.count)

        return QChartResult(
            median: median, mad: mad,
            cl: 0, ucl: 3, lcl: -3,
            qValues: qValues
        )
    }
}

public struct QChartResult {
    public let median: Double
    public let mad: Double
    public let cl: Double
    public let ucl: Double
    public let lcl: Double
    public let qValues: [Double]
}
