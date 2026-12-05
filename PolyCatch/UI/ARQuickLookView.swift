import SwiftUI
import QuickLook
import ARKit

/// AR Quick Look for a USDZ file. Scaling is locked so the trophy shows at true size.
struct ARQuickLookView: UIViewControllerRepresentable {
    let url: URL
    let onDismiss: () -> Void

    func makeUIViewController(context: Context) -> UINavigationController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        controller.delegate = context.coordinator
        return UINavigationController(rootViewController: controller)
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, QLPreviewControllerDataSource, QLPreviewControllerDelegate {
        let parent: ARQuickLookView
        init(_ parent: ARQuickLookView) { self.parent = parent }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            let item = ARQuickLookPreviewItem(fileAt: parent.url)
            item.allowsContentScaling = false
            return item
        }

        func previewControllerDidDismiss(_ controller: QLPreviewController) {
            parent.onDismiss()
        }
    }
}
