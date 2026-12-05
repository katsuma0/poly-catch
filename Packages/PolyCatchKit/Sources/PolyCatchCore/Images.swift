import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Linear-ish sRGB color with components in 0...1.
public struct RGB: Codable, Hashable, Sendable {
    public var r: Double
    public var g: Double
    public var b: Double

    public init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    public init(bytes r: UInt8, _ g: UInt8, _ b: UInt8) {
        self.init(r: Double(r) / 255, g: Double(g) / 255, b: Double(b) / 255)
    }

    public static let black = RGB(r: 0, g: 0, b: 0)
    public static let white = RGB(r: 1, g: 1, b: 1)

    public func distance(to o: RGB) -> Double {
        let dr = r - o.r, dg = g - o.g, db = b - o.b
        return (dr * dr + dg * dg + db * db).squareRoot()
    }

    public var clamped: RGB {
        RGB(r: min(max(r, 0), 1), g: min(max(g, 0), 1), b: min(max(b, 0), 1))
    }

    public var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }
}

/// A plain RGBA8 bitmap. Every pipeline stage reads pixels through this so
/// the math stays testable without UIKit.
public struct RGBAImage: Sendable {
    public let width: Int
    public let height: Int
    public var pixels: [UInt8]

    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height * 4, "Pixel buffer size mismatch")
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    public init(width: Int, height: Int, fill: RGB) {
        self.width = width
        self.height = height
        var px = [UInt8](repeating: 255, count: width * height * 4)
        let r = UInt8(fill.clamped.r * 255), g = UInt8(fill.clamped.g * 255), b = UInt8(fill.clamped.b * 255)
        var i = 0
        while i < px.count {
            px[i] = r; px[i + 1] = g; px[i + 2] = b
            i += 4
        }
        self.pixels = px
    }

    public func contains(x: Int, y: Int) -> Bool {
        x >= 0 && y >= 0 && x < width && y < height
    }

    public func color(x: Int, y: Int) -> RGB {
        let cx = min(max(x, 0), width - 1)
        let cy = min(max(y, 0), height - 1)
        let i = (cy * width + cx) * 4
        return RGB(bytes: pixels[i], pixels[i + 1], pixels[i + 2])
    }

    public mutating func setColor(x: Int, y: Int, _ c: RGB) {
        guard contains(x: x, y: y) else { return }
        let i = (y * width + x) * 4
        let cc = c.clamped
        pixels[i] = UInt8((cc.r * 255).rounded())
        pixels[i + 1] = UInt8((cc.g * 255).rounded())
        pixels[i + 2] = UInt8((cc.b * 255).rounded())
        pixels[i + 3] = 255
    }
}

#if canImport(CoreGraphics)
extension RGBAImage {
    /// Draws a CGImage into an RGBA8 buffer, shrinking it so the long side
    /// is at most `maxDimension`. Working at a small size keeps every stage fast.
    public init?(cgImage: CGImage, maxDimension: Int = 768) {
        let longSide = max(cgImage.width, cgImage.height)
        guard longSide > 0 else { return nil }
        let scale = min(1.0, Double(maxDimension) / Double(longSide))
        let w = max(1, Int((Double(cgImage.width) * scale).rounded()))
        let h = max(1, Int((Double(cgImage.height) * scale).rounded()))
        var buffer = [UInt8](repeating: 0, count: w * h * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let ok: Bool = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(
                data: raw.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w * 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        self.init(width: w, height: h, pixels: buffer)
    }

    public func makeCGImage() -> CGImage? {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }
}
#endif
