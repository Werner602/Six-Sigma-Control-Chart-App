import SwiftUI
import CoreGraphics
import ControlChart
import ControlChartRendering

/// Wraps the Core Graphics rendered chart in a SwiftUI view.
public struct ChartView: View {

    let result: IMRResult
    let specialCauses: [SpecialCauseFlag]

    public init(result: IMRResult, specialCauses: [SpecialCauseFlag]) {
        self.result = result
        self.specialCauses = specialCauses
    }

    public var body: some View {
        if let cgImage = renderChart() {
            Image(decorative: cgImage, scale: 1.0)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            Text("Unable to render chart")
                .foregroundColor(.secondary)
        }
    }

    private func renderChart() -> CGImage? {
        let totalHeight: CGFloat = 320
        let size = CGSize(width: 600, height: totalHeight)
        return try? ChartRenderer.renderFullChart(result: result, size: size)
    }
}
