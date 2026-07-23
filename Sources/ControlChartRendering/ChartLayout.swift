import Foundation
import CoreGraphics
import ControlChart

public struct ChartLayout {

    /// Margin from chart rect edges for first/last data point
    public static let pointMargin: CGFloat = 10

    public let chartRect: CGRect
    public let yAxisMin: CGFloat
    public let yAxisMax: CGFloat
    public let centreLineY: CGFloat
    public let dataPointPositions: [CGPoint]

    public init(result: IMRResult, chartRect: CGRect) {
        self.chartRect = chartRect

        // Determine y-axis range with 10% padding
        let allValues = result.values + [result.ucl, result.lcl]
        let dataMin = CGFloat(allValues.min() ?? 0)
        let dataMax = CGFloat(allValues.max() ?? 1)
        let range = dataMax - dataMin
        let padding = range == 0 ? 1.0 : range * 0.1
        self.yAxisMin = dataMin - padding
        self.yAxisMax = dataMax + padding

        // Centre line y-position
        self.centreLineY = Self.valueToY(
            CGFloat(result.centreLine),
            yAxisMin: self.yAxisMin,
            yAxisMax: self.yAxisMax,
            chartRect: chartRect
        )

        // Data point positions
        let count = result.values.count
        let xSpacing: CGFloat
        if count <= 1 {
            xSpacing = 0
        } else {
            let availableWidth = chartRect.width - 2 * Self.pointMargin
            xSpacing = availableWidth / CGFloat(count - 1)
        }

        var positions: [CGPoint] = []
        for (index, value) in result.values.enumerated() {
            let x = chartRect.minX + Self.pointMargin + xSpacing * CGFloat(index)
            let y = Self.valueToY(
                CGFloat(value),
                yAxisMin: self.yAxisMin,
                yAxisMax: self.yAxisMax,
                chartRect: chartRect
            )
            positions.append(CGPoint(x: x, y: y))
        }
        self.dataPointPositions = positions
    }

    /// Convert a data value to a CG y-coordinate within the chart rect.
    /// Higher values map to lower CG y (closer to top of chart).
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
