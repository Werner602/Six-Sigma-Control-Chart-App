import XCTest
import CoreGraphics
import ControlChart
@testable import ControlChartRendering

/// Pixel-level verification that rendered markers land exactly where
/// ChartLayout predicts (guards against alignment regressions).
final class MarkerAlignmentTests: XCTestCase {

    func test_renderedDots_alignWithLayoutPositions() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0, 8.0, 7.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let size = CGSize(width: 350, height: 350)

        let image = try ChartRenderer.renderFullChart(result: result, size: size)
        let pixels = try extractPixels(from: image)

        let individualsHeight = size.height * 0.6
        let chartRect = CGRect(x: 50, y: 20, width: size.width - 60, height: individualsHeight - 40)
        let layout = ChartLayout(result: result, chartRect: chartRect)

        for (index, expected) in layout.dataPointPositions.enumerated() {
            // Find the nearest blue data-dot pixel within 3px of the predicted position
            let nearest = findNearestColor(
                in: pixels,
                size: size,
                near: expected,
                matching: { r, g, b in b > 150 && b > r + 60 && g < 120 }
            )
            XCTAssertNotNil(
                nearest,
                "point \(index): no blue marker found near \(expected)"
            )
            if let nearest {
                XCTAssertEqual(
                    nearest.x, expected.x, accuracy: 3.0,
                    "point \(index): x misalignment"
                )
                XCTAssertEqual(
                    nearest.y, expected.y, accuracy: 3.0,
                    "point \(index): y misalignment"
                )
            }
        }
    }

    func test_specialCauseMarker_renderedRed() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0, 20.0, 7.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let size = CGSize(width: 350, height: 350)

        // index 5 (20.0) should be beyond UCL
        let image = try ChartRenderer.renderFullChart(
            result: result,
            size: size,
            specialCauseIndices: [5]
        )
        let pixels = try extractPixels(from: image)

        let individualsHeight = size.height * 0.6
        let chartRect = CGRect(x: 50, y: 20, width: size.width - 60, height: individualsHeight - 40)
        let layout = ChartLayout(result: result, chartRect: chartRect)
        let expected = layout.dataPointPositions[5]

        let redFound = findNearestColor(
            in: pixels,
            size: size,
            near: expected,
            matching: { r, g, b in r > 180 && g < 90 && b < 90 }
        )
        XCTAssertNotNil(redFound, "special-cause marker at index 5 should be red")
    }

    // MARK: - Pixel helpers

    private struct Pixel {
        let x: CGFloat
        let y: CGFloat
        let r: Int
        let g: Int
        let b: Int
    }

    private func extractPixels(from image: CGImage) throws -> [Pixel] {
        let width = image.width
        let height = image.height
        let bytesPerRow = width * 4
        var data = [UInt8](repeating: 0, count: height * bytesPerRow)

        guard let ctx = CGContext(
            data: &data,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "test", code: 1)
        }
        // Match the image's top-left origin (CGContext defaults to bottom-left)
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var pixels: [Pixel] = []
        pixels.reserveCapacity(width * height)
        for y in 0..<height {
            for x in 0..<width {
                let i = y * bytesPerRow + x * 4
                pixels.append(Pixel(
                    x: CGFloat(x),
                    y: CGFloat(y),
                    r: Int(data[i]),
                    g: Int(data[i + 1]),
                    b: Int(data[i + 2])
                ))
            }
        }
        return pixels
    }

    private func findNearestColor(
        in pixels: [Pixel],
        size: CGSize,
        near target: CGPoint,
        radius: CGFloat = 8,
        matching: (Int, Int, Int) -> Bool
    ) -> Pixel? {
        var best: Pixel? = nil
        var bestDist = CGFloat.greatestFiniteMagnitude
        for p in pixels where matching(p.r, p.g, p.b) {
            let dx = p.x - target.x
            let dy = p.y - target.y
            let dist = dx * dx + dy * dy
            if dist < radius * radius && dist < bestDist {
                bestDist = dist
                best = p
            }
        }
        return best
    }
}
