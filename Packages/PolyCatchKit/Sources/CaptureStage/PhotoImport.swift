#if canImport(UIKit)
import UIKit
import PolyCatchCore

/// Turns any picked photo into an upright CGImage. No depth, so length is manual.
public enum PhotoImport {
    public static func capture(from data: Data) -> CaptureResult? {
        guard let image = UIImage(data: data) else { return nil }
        return capture(from: image)
    }

    public static func capture(from image: UIImage) -> CaptureResult? {
        guard let cg = upright(image) else { return nil }
        return CaptureResult(image: cg, depth: nil, capturedAt: Date())
    }

    /// Bakes the UIImage orientation into the pixels.
    public static func upright(_ image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cg = image.cgImage { return cg }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let redrawn = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: image.size)) }
        return redrawn.cgImage
    }
}
#endif
