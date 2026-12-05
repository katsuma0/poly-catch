import Foundation
import PolyCatchCore

/// Pictures for the masking screen. Pure pixel work so it's cheap to redo on every tap.
public enum MaskRendering {
    /// Translucent overlay: excluded regions in red, kept ones lightly tinted.
    /// Premultiplied RGBA, ready for `makeCGImage()`.
    public static func overlay(_ regions: MaskRegions, selection: MaskSelection, mask: BinaryMask) -> RGBAImage {
        let w = regions.width, h = regions.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        func put(_ idx: Int, _ r: Double, _ g: Double, _ b: Double, _ a: Double) {
            px[idx * 4] = UInt8(r * a * 255)
            px[idx * 4 + 1] = UInt8(g * a * 255)
            px[idx * 4 + 2] = UInt8(b * a * 255)
            px[idx * 4 + 3] = UInt8(a * 255)
        }
        var excludedLabel = [Bool](repeating: false, count: 256)
        for case .instance(let l) in selection.excluded { excludedLabel[Int(l)] = true }
        let excludedHands = regions.handMasks.enumerated().filter { selection.isExcluded(.hand($0.offset)) }.map(\.element)

        for idx in 0..<(w * h) {
            let label = regions.labels.labels[idx]
            let inExcludedHand = excludedHands.contains { $0.bits[idx] }
            if inExcludedHand || (label != 0 && excludedLabel[Int(label)]) {
                put(idx, 0.95, 0.2, 0.2, 0.55)
            } else if mask.bits[idx] {
                put(idx, 1.0, 0.6, 0.2, 0.18)
            } else if label != 0 {
                put(idx, 0.4, 0.7, 1.0, 0.25)
            }
        }
        // Outline the final fish so you can see the edge.
        for y in 0..<h {
            for x in 0..<w where mask[x, y] {
                if !mask[x - 1, y] || !mask[x + 1, y] || !mask[x, y - 1] || !mask[x, y + 1] {
                    put(y * w + x, 1, 0.85, 0.3, 1)
                }
            }
        }
        return RGBAImage(width: w, height: h, pixels: px)
    }

    /// The fish on a transparent background, cropped to its bounding box.
    public static func cutout(_ image: RGBAImage, mask: BinaryMask, padding: Int = 6) -> RGBAImage? {
        guard let box = mask.boundingBox() else { return nil }
        let x0 = max(0, box.minX - padding), y0 = max(0, box.minY - padding)
        let x1 = min(image.width - 1, box.maxX + padding), y1 = min(image.height - 1, box.maxY + padding)
        let w = x1 - x0 + 1, h = y1 - y0 + 1
        var px = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w where mask[x + x0, y + y0] {
                let src = ((y + y0) * image.width + (x + x0)) * 4
                let dst = (y * w + x) * 4
                px[dst] = image.pixels[src]
                px[dst + 1] = image.pixels[src + 1]
                px[dst + 2] = image.pixels[src + 2]
                px[dst + 3] = 255
            }
        }
        return RGBAImage(width: w, height: h, pixels: px)
    }
}
