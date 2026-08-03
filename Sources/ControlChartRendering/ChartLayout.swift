import Foundation
import CoreGraphics
import ControlChart

/// The six zones of a control chart (A, B, C above and below centre).
public enum ChartZone: CaseIterable {
    case plus3sigma  // Zone A+ (between +2σ and +3σ / UCL)
    case plus2sigma  // Zone B+ (between +1σ and +2σ)
    case plus1sigma  // Zone C+ (between CL and +1σ)
    case minus1sigma // Zone C- (between CL and -1σ)
    case minus2sigma // Zone B- (between -1σ and -2σ)
    case minus3sigma // Zone A- (between -2σ and -3σ / LCL)
}

// MARK: - Individuals Chart Layout

public struct ChartLayout {

    /// Margin from chart rect edges for first/last data point
    public static let pointMargin: CGFloat = 10

    public let chartRect: CGRect
    public let yAxisMin: CGFloat
    public let yAxisMax: CGFloat

    public let centreLineY: CGFloat
    public let uclY: CGFloat
    public let lclY: CGFloat
    public let zoneBoundaries: [ChartZone: CGFloat]
    public let dataPointPositions: [CGPoint]

    /// Time fractions (0...1) per data point, when timestamps are usable.
    /// nil when points are spaced evenly by index instead.
    public let timeFractions: [CGFloat]?

    public init(result: IMRResult, chartRect: CGRect, timestamps: [Date?] = []) {
        self.chartRect = chartRect

        // Decide x mapping: proportional to time when usable, else even spacing.
        let usableTimestamps = timestamps.count == result.values.count && timestamps.allSatisfy { $0 != nil }
        var fractions: [CGFloat]? = nil
        if usableTimestamps {
            let times = timestamps.map { $0!.timeIntervalSince1970 }
            let minT = times.min() ?? 0
            let maxT = times.max() ?? 0
            if maxT > minT {
                let span = maxT - minT
                fractions = times.map { CGFloat(($0 - minT) / span) }
            }
        }
        self.timeFractions = fractions

        let sigma = CGFloat(result.estimatedSigma)
        let cl = CGFloat(result.centreLine)

        // Determine y-axis range with 10% padding
        let allValues = result.values + [result.lcl, result.ucl]
        let dataMin = CGFloat(allValues.min() ?? 0)
        let dataMax = CGFloat(allValues.max() ?? 1)
        let range = dataMax - dataMin
        let padding = range == 0 ? 1.0 : range * 0.1
        self.yAxisMin = dataMin - padding
        self.yAxisMax = dataMax + padding

        // Compute Y positions for control limits and zone boundaries
        self.uclY = Self.valueToY(CGFloat(result.ucl), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
        self.lclY = Self.valueToY(CGFloat(result.lcl), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
        self.centreLineY = Self.valueToY(cl, yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)

        let zone2PlusY = Self.valueToY(cl + 2 * sigma, yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
        let zone1PlusY = Self.valueToY(cl + sigma, yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
        let zone1MinusY = Self.valueToY(cl - sigma, yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
        let zone2MinusY = Self.valueToY(cl - 2 * sigma, yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)

        self.zoneBoundaries = [
            .plus3sigma: uclY,
            .plus2sigma: zone2PlusY,
            .plus1sigma: zone1PlusY,
            .minus1sigma: zone1MinusY,
            .minus2sigma: zone2MinusY,
            .minus3sigma: lclY,
        ]

        // Data point positions
        let count = result.values.count
        let availableWidth = chartRect.width - 2 * Self.pointMargin

        var positions: [CGPoint] = []
        if let fractions, count > 0 {
            // Time-proportional spacing
            for (index, value) in result.values.enumerated() {
                let x = chartRect.minX + Self.pointMargin + fractions[index] * availableWidth
                let y = Self.valueToY(CGFloat(value), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
                positions.append(CGPoint(x: x, y: y))
            }
        } else {
            // Even index-based spacing
            let xSpacing: CGFloat
            if count <= 1 {
                xSpacing = 0
            } else {
                xSpacing = availableWidth / CGFloat(count - 1)
            }
            for (index, value) in result.values.enumerated() {
                let x = chartRect.minX + Self.pointMargin + xSpacing * CGFloat(index)
                let y = Self.valueToY(CGFloat(value), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
                positions.append(CGPoint(x: x, y: y))
            }
        }
        self.dataPointPositions = positions
    }

    /// Y position of the named sigma boundary (e.g., `.plus2sigma` returns the y-position of +2σ).
    public func zoneY(_ zone: ChartZone) -> CGFloat {
        zoneBoundaries[zone]!
    }

    /// The rectangle spanning the full chart width for a given zone.
    /// Zone `.plus3sigma` is the topmost (between +2σ and chart top),
    /// zone `.minus3sigma` is the bottommost (between -2σ and chart bottom).
    public func zoneRect(_ zone: ChartZone) -> CGRect {
        let zones = ChartZone.allCases
        guard let idx = zones.firstIndex(of: zone) else { return .zero }

        let topY: CGFloat
        if idx == 0 {
            topY = chartRect.minY
        } else {
            // Top of this zone = bottom of the zone above
            topY = zoneBoundaries[zones[idx - 1]]!
        }

        let bottomY: CGFloat
        if idx == zones.count - 1 {
            bottomY = chartRect.maxY
        } else {
            bottomY = zoneBoundaries[zone]!
        }
        return CGRect(x: chartRect.minX, y: topY, width: chartRect.width, height: bottomY - topY)
    }

    private static func valueToY(
        _ value: CGFloat,
        yAxisMin: CGFloat,
        yAxisMax: CGFloat,
        chartRect: CGRect
    ) -> CGFloat {
        let normalized = (value - yAxisMin) / (yAxisMax - yAxisMin)
        return chartRect.maxY - normalized * chartRect.height
    }
}

// MARK: - Moving Range Chart Layout

public struct MRLayout {

    public static let pointMargin: CGFloat = 10

    public let chartRect: CGRect
    public let yAxisMin: CGFloat
    public let yAxisMax: CGFloat
    public let centreLineY: CGFloat
    public let mrUCLY: CGFloat
    public let mrLCLY: CGFloat
    public let dataPointPositions: [CGPoint]
    /// X positions of the individuals-chart points (same time mapping), used to
    /// draw process-change lines at the correct x.
    public let individualXPositions: [CGFloat]

    /// Number of data points on the individuals chart (used for x-spacing alignment).
    private let individualsDataPointCount: Int

    public init(result: IMRResult, chartRect: CGRect, individualsDataPointCount: Int? = nil, timestamps: [Date?] = []) {
        self.chartRect = chartRect
        self.individualsDataPointCount = individualsDataPointCount ?? result.movingRanges.count

        // MR chart y-axis starts at 0
        let mrDataMax = max(CGFloat(result.movingRanges.max() ?? 0), CGFloat(result.mrUCL))
        let range = mrDataMax
        let padding = range == 0 ? 1.0 : range * 0.1
        self.yAxisMin = 0
        self.yAxisMax = mrDataMax + padding

        self.centreLineY = Self.valueToY(CGFloat(result.meanMovingRange), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
        self.mrUCLY = Self.valueToY(CGFloat(result.mrUCL), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
        self.mrLCLY = Self.valueToY(CGFloat(result.mrLCL), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)

        // Time fractions (0...1) per individual point — same mapping as ChartLayout.
        let count = self.individualsDataPointCount
        var fractions: [CGFloat]? = nil
        let usableTimestamps = timestamps.count == count && timestamps.allSatisfy { $0 != nil }
        if usableTimestamps {
            let times = timestamps.map { $0!.timeIntervalSince1970 }
            let minT = times.min() ?? 0
            let maxT = times.max() ?? 0
            if maxT > minT {
                let span = maxT - minT
                fractions = times.map { CGFloat(($0 - minT) / span) }
            }
        }

        let availableWidth = chartRect.width - 2 * Self.pointMargin

        // X positions of the individuals points (for change lines and alignment)
        var individualXs: [CGFloat] = []
        if let fractions {
            individualXs = fractions.map { chartRect.minX + Self.pointMargin + $0 * availableWidth }
        } else {
            let xSpacing = count <= 1 ? 0 : availableWidth / CGFloat(count - 1)
            individualXs = (0..<count).map { chartRect.minX + Self.pointMargin + xSpacing * CGFloat($0) }
        }
        self.individualXPositions = individualXs

        // MR data points correspond to gaps between consecutive values.
        // Position MR[i] halfway between value[i] and value[i+1] (in time when available).
        var positions: [CGPoint] = []
        for (index, mrValue) in result.movingRanges.enumerated() {
            let midX: CGFloat
            if individualXs.count > index + 1 {
                midX = (individualXs[index] + individualXs[index + 1]) / 2
            } else {
                midX = chartRect.minX + Self.pointMargin + availableWidth / 2
            }
            let y = Self.valueToY(CGFloat(mrValue), yAxisMin: yAxisMin, yAxisMax: yAxisMax, chartRect: chartRect)
            positions.append(CGPoint(x: midX, y: y))
        }
        self.dataPointPositions = positions
    }

    private static func valueToY(
        _ value: CGFloat,
        yAxisMin: CGFloat,
        yAxisMax: CGFloat,
        chartRect: CGRect
    ) -> CGFloat {
        let normalized = (value - yAxisMin) / (yAxisMax - yAxisMin)
        return chartRect.maxY - normalized * chartRect.height
    }
}
