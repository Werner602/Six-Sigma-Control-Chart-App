import XCTest
import CoreGraphics
@testable import ControlChartRendering
@testable import ControlChart

final class ChartRendererTests: XCTestCase {

    func test_renderIndividualsChart_producesImageOfCorrectSize() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let size = CGSize(width: 300, height: 200)

        let image = try ChartRenderer.renderIndividualsChart(result: result, size: size)

        XCTAssertEqual(image.width, 300)
        XCTAssertEqual(image.height, 200)
    }

    func test_renderIndividualsChart_backgroundIsWhite() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let size = CGSize(width: 300, height: 200)

        let image = try ChartRenderer.renderIndividualsChart(result: result, size: size)
        let pixel = image.pixelAt(x: 0, y: 0)

        XCTAssertEqual(pixel.r, 255)
        XCTAssertEqual(pixel.g, 255)
        XCTAssertEqual(pixel.b, 255)
    }

    func test_renderIndividualsChart_hasNonWhitePixelsInsideChart() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let size = CGSize(width: 300, height: 200)

        let image = try ChartRenderer.renderIndividualsChart(result: result, size: size)

        // Centre of the chart area should have zone shading or lines
        let pixel = image.pixelAt(x: 150, y: 100)
        // At least one channel shouldn't be pure white
        let isNotWhite = pixel.r < 255 || pixel.g < 255 || pixel.b < 255
        XCTAssertTrue(isNotWhite, "Chart center should not be pure white")
    }

    func test_renderMRChart_producesImageOfCorrectSize() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let size = CGSize(width: 300, height: 100)

        let image = try ChartRenderer.renderMRChart(result: result, size: size)

        XCTAssertEqual(image.width, 300)
        XCTAssertEqual(image.height, 100)
    }

    func test_renderFullChart_producesCombinedImage() throws {
        let values = [10.0, 12.0, 11.0, 9.0, 10.0]
        let result = ControlChartEngine.computeIMR(values: values)
        let size = CGSize(width: 300, height: 320)

        let image = try ChartRenderer.renderFullChart(result: result, size: size)

        XCTAssertEqual(image.width, 300)
        XCTAssertEqual(image.height, 320)
    }
}

// MARK: - CGImage pixel inspection

struct Pixel {
    let r: UInt8, g: UInt8, b: UInt8, a: UInt8
}

extension CGImage {

    func pixelAt(x: Int, y: Int) -> Pixel {
        let w = self.width
        let h = self.height
        guard x >= 0, x < w, y >= 0, y < h else {
            return Pixel(r: 0, g: 0, b: 0, a: 0)
        }

        let data = self.dataProvider!.data!
        let ptr = CFDataGetBytePtr(data)!
        let bytesPerRow = self.bytesPerRow
        let offset = y * bytesPerRow + x * 4
        return Pixel(
            r: ptr[offset],
            g: ptr[offset + 1],
            b: ptr[offset + 2],
            a: ptr[offset + 3]
        )
    }
}
