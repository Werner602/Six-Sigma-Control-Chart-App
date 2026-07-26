import SwiftUI

/// Wraps chart content with pinch-to-zoom and drag-to-pan gestures.
/// Double-tap to reset zoom.
public struct ZoomableChartView<Content: View>: View {

    let content: Content
    let minScale: CGFloat
    let maxScale: CGFloat

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    public init(
        minScale: CGFloat = 1.0,
        maxScale: CGFloat = 5.0,
        @ViewBuilder content: () -> Content
    ) {
        self.minScale = minScale
        self.maxScale = maxScale
        self.content = content()
    }

    public var body: some View {
        content
            .scaleEffect(scale, anchor: .center)
            .offset(offset)
            .gesture(
                MagnificationGesture()
                    .onChanged { value in
                        let delta = value / lastScale
                        lastScale = value
                        scale = min(max(scale * delta, minScale), maxScale)
                    }
                    .onEnded { _ in
                        lastScale = 1.0
                    }
            )
            .simultaneousGesture(
                DragGesture()
                    .onChanged { value in
                        offset = CGSize(
                            width: lastOffset.width + value.translation.width,
                            height: lastOffset.height + value.translation.height
                        )
                    }
                    .onEnded { _ in
                        lastOffset = offset
                    }
            )
            .onTapGesture(count: 2) {
                withAnimation(.spring(response: 0.3)) {
                    scale = 1.0
                    offset = .zero
                    lastScale = 1.0
                    lastOffset = .zero
                }
            }
            .clipped()
    }
}

// MARK: - View extension for ergonomic use

public extension View {

    /// Enable pinch-to-zoom and pan on this view. Double-tap to reset.
    func zoomable(minScale: CGFloat = 1.0, maxScale: CGFloat = 5.0) -> some View {
        ZoomableChartView(minScale: minScale, maxScale: maxScale) {
            self
        }
    }
}
