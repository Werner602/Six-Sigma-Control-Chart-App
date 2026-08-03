import Foundation
import CoreGraphics
import CoreText
import ControlChart

/// Color palette for control chart elements
public enum ChartColors {
    public static let background = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
    public static let centreLine = CGColor(red: 0, green: 0.5, blue: 0, alpha: 1)       // green
    public static let controlLimit = CGColor(red: 0.8, green: 0, blue: 0, alpha: 1)     // red
    public static let dataLine = CGColor(red: 0.2, green: 0.2, blue: 0.8, alpha: 1)     // blue
    public static let dataPoint = CGColor(red: 0.2, green: 0.2, blue: 0.8, alpha: 1)    // blue
    public static let specialCause = CGColor(red: 0.8, green: 0, blue: 0, alpha: 1)     // red

    // Zone shading colors (very light)
    static let zoneA = CGColor(red: 1, green: 0.95, blue: 0.95, alpha: 1)   // light red
    static let zoneB = CGColor(red: 1, green: 0.98, blue: 0.92, alpha: 1)   // light yellow
    static let zoneC = CGColor(red: 0.95, green: 0.97, blue: 1, alpha: 1)   // light blue

    public static func zoneFill(for zone: ChartZone) -> CGColor {
        switch zone {
        case .plus3sigma, .minus3sigma: return zoneA
        case .plus2sigma, .minus2sigma: return zoneB
        case .plus1sigma, .minus1sigma: return zoneC
        }
    }
}

/// Draws control charts to a Core Graphics bitmap context.
public enum ChartRenderer {

    /// Renders just the Individuals chart to a CGImage.
    public static func renderIndividualsChart(
        result: IMRResult,
        size: CGSize,
        specialCauseIndices: Set<Int> = [],
        timestamps: [Date?] = [],
        processChangeIndices: Set<Int> = []
    ) throws -> CGImage {
        let margin: CGFloat = 50
        let chartRect = CGRect(x: margin, y: 20, width: size.width - margin - 10, height: size.height - 40)
        let layout = ChartLayout(result: result, chartRect: chartRect, timestamps: timestamps)

        return try renderToBitmap(size: size) { ctx in
            drawBackground(ctx: ctx, size: size)
            drawZoneShading(ctx: ctx, layout: layout, result: result)
            drawControlLimits(ctx: ctx, layout: layout)
            drawCentreLine(ctx: ctx, layout: layout)
            drawProcessChanges(ctx: ctx, xPositions: layout.dataPointPositions.map(\.x), chartRect: layout.chartRect, indices: processChangeIndices)
            drawDataLine(ctx: ctx, layout: layout, result: result)
            drawDataPoints(ctx: ctx, layout: layout, result: result, specialCauseIndices: specialCauseIndices)
            if layout.timeFractions != nil {
                drawDateLabels(ctx: ctx, layout: layout, timestamps: timestamps)
            }
        }
    }

    /// Renders just the Moving Range chart to a CGImage.
    public static func renderMRChart(
        result: IMRResult,
        size: CGSize,
        timestamps: [Date?] = [],
        processChangeIndices: Set<Int> = []
    ) throws -> CGImage {
        let margin: CGFloat = 50
        let chartRect = CGRect(x: margin, y: 20, width: size.width - margin - 10, height: size.height - 40)
        let mrLayout = MRLayout(result: result, chartRect: chartRect, individualsDataPointCount: result.values.count, timestamps: timestamps)

        return try renderToBitmap(size: size) { ctx in
            drawBackground(ctx: ctx, size: size)
            drawHorizontalLine(ctx: ctx, y: mrLayout.mrUCLY, rect: chartRect, color: ChartColors.controlLimit, dashed: true)
            drawHorizontalLine(ctx: ctx, y: mrLayout.centreLineY, rect: chartRect, color: ChartColors.centreLine, dashed: false)
            drawHorizontalLine(ctx: ctx, y: mrLayout.mrLCLY, rect: chartRect, color: ChartColors.controlLimit, dashed: true)
            drawProcessChanges(ctx: ctx, xPositions: mrLayout.individualXPositions, chartRect: chartRect, indices: processChangeIndices)
            drawMRData(ctx: ctx, mrLayout: mrLayout)
        }
    }

    /// Renders the combined I-MR chart (individuals on top, MR below).
    public static func renderFullChart(
        result: IMRResult,
        size: CGSize,
        specialCauseIndices: Set<Int> = [],
        timestamps: [Date?] = [],
        processChangeIndices: Set<Int> = []
    ) throws -> CGImage {
        let totalHeight = size.height
        let individualsHeight = totalHeight * 0.6
        let mrHeight = totalHeight * 0.4

        let individualsSize = CGSize(width: size.width, height: individualsHeight)
        let mrSize = CGSize(width: size.width, height: mrHeight)

        let individualsImage = try renderIndividualsChart(
            result: result,
            size: individualsSize,
            specialCauseIndices: specialCauseIndices,
            timestamps: timestamps,
            processChangeIndices: processChangeIndices
        )
        let mrImage = try renderMRChart(
            result: result,
            size: mrSize,
            processChangeIndices: processChangeIndices
        )

        // Combine vertically
        return try renderToBitmap(size: size) { ctx in
            ctx.draw(individualsImage, in: CGRect(x: 0, y: 0, width: size.width, height: individualsHeight))
            ctx.draw(mrImage, in: CGRect(x: 0, y: individualsHeight, width: size.width, height: mrHeight))
        }
    }

    // MARK: - Drawing Primitives

    private static func drawBackground(ctx: CGContext, size: CGSize) {
        ctx.setFillColor(ChartColors.background)
        ctx.fill(CGRect(origin: .zero, size: size))
    }

    private static func drawZoneShading(ctx: CGContext, layout: ChartLayout, result: IMRResult) {
        // Skip zone shading if sigma is zero (no variation)
        guard result.estimatedSigma > 0 else { return }

        for zone in ChartZone.allCases {
            let rect = layout.zoneRect(zone)
            ctx.setFillColor(ChartColors.zoneFill(for: zone))
            ctx.fill(rect)
        }
    }

    private static func drawControlLimits(ctx: CGContext, layout: ChartLayout) {
        drawHorizontalLine(ctx: ctx, y: layout.uclY, rect: layout.chartRect, color: ChartColors.controlLimit, dashed: true)
        drawHorizontalLine(ctx: ctx, y: layout.lclY, rect: layout.chartRect, color: ChartColors.controlLimit, dashed: true)
    }

    private static func drawCentreLine(ctx: CGContext, layout: ChartLayout) {
        drawHorizontalLine(ctx: ctx, y: layout.centreLineY, rect: layout.chartRect, color: ChartColors.centreLine, dashed: false)
    }

    private static func drawDataLine(ctx: CGContext, layout: ChartLayout, result: IMRResult) {
        guard layout.dataPointPositions.count >= 2 else { return }
        ctx.setStrokeColor(ChartColors.dataLine)
        ctx.setLineWidth(1)
        ctx.addLines(between: layout.dataPointPositions)
        ctx.strokePath()
    }

    private static func drawDataPoints(ctx: CGContext, layout: ChartLayout, result: IMRResult, specialCauseIndices: Set<Int>) {
        for (index, point) in layout.dataPointPositions.enumerated() {
            let isSpecial = specialCauseIndices.contains(index)
            if isSpecial {
                // Prominent highlight ring around special-cause points
                ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
                ctx.fillEllipse(in: CGRect(x: point.x - 8, y: point.y - 8, width: 16, height: 16))
            }
            ctx.setFillColor(isSpecial ? ChartColors.specialCause : ChartColors.dataPoint)
            ctx.fillEllipse(in: CGRect(x: point.x - (isSpecial ? 4.5 : 3), y: point.y - (isSpecial ? 4.5 : 3), width: isSpecial ? 9 : 6, height: isSpecial ? 9 : 6))
        }
    }

    /// Draws a few date labels under the chart when timestamps are present.
    private static func drawDateLabels(ctx: CGContext, layout: ChartLayout, timestamps: [Date?]) {
        let dates = timestamps.compactMap { $0 }
        guard dates.count >= 2, dates.count == layout.dataPointPositions.count else { return }

        // Pick evenly spread labels: first, last, and up to 3 in between.
        let total = dates.count
        let labelIndices = stride(from: 0, to: total, by: max(1, total / 5))
        let fmt = DateFormatter()
        fmt.dateFormat = "MM/dd"

        let font = CTFontCreateWithName("Helvetica" as CFString, 10, nil)
        let attrs: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: CGColor(gray: 0.35, alpha: 1),
        ]

        for idx in labelIndices {
            let point = layout.dataPointPositions[idx]
            let text = fmt.string(from: dates[idx]) as CFString
            let attributed = CFAttributedStringCreate(nil, text, attrs as CFDictionary)
            guard let attributed else { continue }
            let line = CTLineCreateWithAttributedString(attributed)
            let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
            ctx.textPosition = CGPoint(x: point.x - width / 2, y: layout.chartRect.maxY + 8)
            CTLineDraw(line, ctx)
        }
    }

    /// Draws dashed vertical lines at the given x positions (process changes).
    private static func drawProcessChanges(ctx: CGContext, xPositions: [CGFloat], chartRect: CGRect, indices: Set<Int>) {
        guard !indices.isEmpty else { return }
        ctx.setStrokeColor(CGColor(gray: 0.5, alpha: 0.85))
        ctx.setLineWidth(1.2)
        ctx.setLineDash(phase: 0, lengths: [5, 4])
        for idx in indices where idx < xPositions.count {
            let x = xPositions[idx]
            ctx.move(to: CGPoint(x: x, y: chartRect.minY))
            ctx.addLine(to: CGPoint(x: x, y: chartRect.maxY))
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
    }

    private static func drawMRData(ctx: CGContext, mrLayout: MRLayout) {
        guard mrLayout.dataPointPositions.count >= 2 else { return }
        ctx.setStrokeColor(ChartColors.dataLine)
        ctx.setLineWidth(1)
        ctx.addLines(between: mrLayout.dataPointPositions)
        ctx.strokePath()

        for point in mrLayout.dataPointPositions {
            ctx.setFillColor(ChartColors.dataPoint)
            ctx.fillEllipse(in: CGRect(x: point.x - 3, y: point.y - 3, width: 6, height: 6))
        }
    }

    private static func drawHorizontalLine(ctx: CGContext, y: CGFloat, rect: CGRect, color: CGColor, dashed: Bool) {
        ctx.setStrokeColor(color)
        ctx.setLineWidth(dashed ? 1 : 1.5)
        if dashed {
            ctx.setLineDash(phase: 0, lengths: [4, 4])
        } else {
            ctx.setLineDash(phase: 0, lengths: [])
        }
        ctx.move(to: CGPoint(x: rect.minX, y: y))
        ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
        ctx.strokePath()
    }

    private static func renderToBitmap(size: CGSize, draw: (CGContext) throws -> Void) throws -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bytesPerPixel = 4
        let bytesPerRow = Int(size.width) * bytesPerPixel
        var bitmapData = [UInt8](repeating: 255, count: Int(size.height) * bytesPerRow)

        guard let ctx = CGContext(
            data: &bitmapData,
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "ChartRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGContext"])
        }

        try draw(ctx)
        guard let image = ctx.makeImage() else {
            throw NSError(domain: "ChartRenderer", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGImage"])
        }
        return image
    }
}
