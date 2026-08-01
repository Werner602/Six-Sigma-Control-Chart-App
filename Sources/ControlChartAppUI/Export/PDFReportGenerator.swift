import Foundation
import CoreGraphics
import CoreText
#if os(macOS)
import AppKit
#endif
import ControlChart
import ControlChartRendering
import ControlChartStore

/// Generates a PDF report combining chart, data summary, and investigations.
public enum PDFReportGenerator {

    public static func generate(
        metricName: String,
        metricUnit: String,
        result: IMRResult,
        specialCauses: [SpecialCauseFlag],
        dataPoints: [DataPointRecord],
        investigations: [InvestigationRecord]
    ) throws -> Data {

        let pdfData = NSMutableData()
        let consumer = CGDataConsumer(data: pdfData as CFMutableData)!
        var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw NSError(domain: "PDFReport", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create PDF context"])
        }

        // --- Page 1: Title + Chart + Summary ---
        ctx.beginPDFPage(nil)

        // Title
        ctx.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
        drawText("Control Chart Report", at: CGPoint(x: 36, y: 36), size: 24, bold: true, ctx: ctx)

        // Subtitle
        let subtitle = metricUnit.isEmpty ? metricName : "\(metricName) (\(metricUnit))"
        drawText(subtitle, at: CGPoint(x: 36, y: 68), size: 16, bold: false, ctx: ctx)

        // Chart image
        let chartSize = CGSize(width: 540, height: 300)
        if let chartImage = try? ChartRenderer.renderFullChart(result: result, size: chartSize) {
            ctx.draw(chartImage, in: CGRect(x: 36, y: 100, width: 540, height: 300))
        }

        // Summary stats
        let statsY: CGFloat = 420
        let stats = [
            "Data Points: \(dataPoints.count)",
            "Centre Line: \(String(format: "%.2f", result.centreLine))",
            "UCL: \(String(format: "%.2f", result.ucl))",
            "LCL: \(String(format: "%.2f", result.lcl))",
            "Special Causes: \(specialCauses.count)",
        ]
        for (idx, stat) in stats.enumerated() {
            let col = idx < 3 ? 0 : 1
            let row = idx < 3 ? idx : idx - 3
            let x: CGFloat = col == 0 ? 36 : 220
            let y = statsY + CGFloat(row) * 18
            drawText(stat, at: CGPoint(x: x, y: y), size: 11, bold: false, ctx: ctx)
        }

        // Special causes
        if !specialCauses.isEmpty {
            let titleY: CGFloat = 490
            drawText("Special Causes", at: CGPoint(x: 36, y: titleY), size: 13, bold: true, ctx: ctx)
            for (idx, spc) in specialCauses.enumerated() {
                let y = titleY + 18 + CGFloat(idx) * 14
                let text = "\(spc.spcID): \(spc.rule) — Value: \(String(format: "%.2f", spc.value))"
                drawText(text, at: CGPoint(x: 36, y: y), size: 10, bold: false, ctx: ctx)
            }
        }

        ctx.endPDFPage()

        // --- Page 2: Data Table + Investigations ---
        ctx.beginPDFPage(nil)

        drawText("Data Table", at: CGPoint(x: 36, y: 36), size: 13, bold: true, ctx: ctx)

        for (idx, dp) in dataPoints.prefix(55).enumerated() {
            let y: CGFloat = 56 + CGFloat(idx) * 13
            if idx % 2 == 0 {
                ctx.setFillColor(CGColor(red: 0.95, green: 0.95, blue: 0.95, alpha: 1))
                ctx.fill(CGRect(x: 36, y: y - 1, width: 540, height: 13))
            }
            let valueStr = String(format: "%.2f", dp.value)
            let timestampStr = dp.timestamp.map { isoFormatter.string(from: $0) } ?? ""
            let line = "\(valueStr)\t\(timestampStr)"
            drawText(line, at: CGPoint(x: 40, y: y), size: 10, bold: false, ctx: ctx)
        }

        if dataPoints.count > 55 {
            drawText("... and \(dataPoints.count - 55) more", at: CGPoint(x: 36, y: 56 + CGFloat(55) * 13), size: 10, bold: false, ctx: ctx)
        }

        // Investigations
        if !investigations.isEmpty {
            let invY = max(56 + CGFloat(min(dataPoints.count, 55)) * 13 + 24, 400)
            drawText("Investigations", at: CGPoint(x: 36, y: invY), size: 13, bold: true, ctx: ctx)
            for (idx, inv) in investigations.enumerated() {
                let y = invY + 18 + CGFloat(idx) * 14
                let status = inv.isComplete ? "Complete" : "In Progress"
                let text = "\(inv.tier.rawValue) — \(status)"
                drawText(text, at: CGPoint(x: 36, y: y), size: 10, bold: false, ctx: ctx)
            }
        }

        ctx.endPDFPage()
        ctx.closePDF()

        return pdfData as Data
    }

    // MARK: - Text drawing helper

    private static func drawText(_ text: String, at point: CGPoint, size: CGFloat, bold: Bool, ctx: CGContext) {
        // Use Core Text for cross-platform text rendering
        let fontName: CFString = bold ? "Helvetica-Bold" as CFString : "Helvetica" as CFString
        let font = CTFontCreateWithName(fontName, size, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1),
        ]

        let attrStr = NSAttributedString(string: text, attributes: attributes)
        let line = CTLineCreateWithAttributedString(attrStr)
        ctx.textMatrix = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: 0)
        ctx.textPosition = point
        CTLineDraw(line, ctx)
    }
}
