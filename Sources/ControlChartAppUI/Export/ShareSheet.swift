import SwiftUI
import UniformTypeIdentifiers

#if os(iOS)
import UIKit

/// Wraps UIActivityViewController for sharing exported files.
struct ShareSheet: UIViewControllerRepresentable {

    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

#else
import AppKit

/// Wraps NSSharingServicePicker for sharing exported files on macOS.
struct ShareSheet: NSViewControllerRepresentable {

    let items: [Any]

    func makeNSViewController(context: Context) -> NSViewController {
        let picker = NSSharingServicePicker(items: items)
        let vc = NSViewController()
        picker.show(relativeTo: .zero, of: vc.view, preferredEdge: .minY)
        return vc
    }

    func updateNSViewController(_ vc: NSViewController, context: Context) {}
}
#endif
