import Foundation
import simd
import PolyCatchCore

/// Projects the photo onto the fitted mesh and gives every triangle one flat
/// color: the average of the photo under that face. Both sides of the fish
/// get the same paint job, since you only photographed one.
public enum FaceColorSampler {
    public struct Options: Sendable {
        public var paletteSize: Int = 24
        public var saturationBoost: Double = 1.2
        public var contrast: Double = 1.08
        public var paintEye = true

        public init() {}
    }

    public static func colorize(_ mesh: FishMesh, forkLengthMeters: Double, image: RGBAImage, mask: BinaryMask,
                                keypoints: FishKeypoints, fallback: RGB, options: Options = Options()) -> FishMesh {
        let fork = max(forkLengthMeters, 1e-6)
        func project(_ p: SIMD3<Float>) -> Point2 {
            keypoints.imagePoint(t: Double(p.x) / fork, h: Double(p.y) / fork)
        }

        let weights: [(Double, Double, Double)] = [
            (1.0 / 3, 1.0 / 3, 1.0 / 3),
            (0.6, 0.2, 0.2), (0.2, 0.6, 0.2), (0.2, 0.2, 0.6),
            (0.45, 0.45, 0.1), (0.1, 0.45, 0.45), (0.45, 0.1, 0.45),
        ]
        let fishMean = meanColor(image: image, mask: mask) ?? fallback

        var colors: [RGB] = []
        colors.reserveCapacity(mesh.triangles.count)
        for tri in mesh.triangles {
            let a = project(mesh.positions[tri.a])
            let b = project(mesh.positions[tri.b])
            let c = project(mesh.positions[tri.c])
            var sum = RGB.black
            var n = 0.0
            for w in weights {
                let p = a * w.0 + b * w.1 + c * w.2
                let x = Int(p.x), y = Int(p.y)
                guard mask[x, y] else { continue }
                let s = boxSample(image, x: x, y: y, mask: mask)
                sum = RGB(r: sum.r + s.r, g: sum.g + s.g, b: sum.b + s.b)
                n += 1
            }
            if n > 0 {
                colors.append(RGB(r: sum.r / n, g: sum.g / n, b: sum.b / n))
            } else {
                let centroid = (a + b + c) * (1.0 / 3)
                colors.append(nearestMaskedColor(image: image, mask: mask, near: centroid) ?? fishMean)
            }
        }

        var styled = colors.map { stylize($0, saturation: options.saturationBoost, contrast: options.contrast) }
        styled = PaletteQuantizer.quantize(styled, maxColors: options.paletteSize)

        var out = mesh
        out.faceColors = styled
        if options.paintEye {
            paintEye(&out, keypoints: keypoints, fork: fork, project: project)
        }
        return out
    }

    /// Average of a 3x3 window, using only fish pixels.
    static func boxSample(_ image: RGBAImage, x: Int, y: Int, mask: BinaryMask) -> RGB {
        var r = 0.0, g = 0.0, b = 0.0, n = 0.0
        for dy in -1...1 {
            for dx in -1...1 where mask[x + dx, y + dy] {
                let c = image.color(x: x + dx, y: y + dy)
                r += c.r; g += c.g; b += c.b; n += 1
            }
        }
        guard n > 0 else { return image.color(x: x, y: y) }
        return RGB(r: r / n, g: g / n, b: b / n)
    }

    static func meanColor(image: RGBAImage, mask: BinaryMask) -> RGB? {
        var r = 0.0, g = 0.0, b = 0.0, n = 0.0
        let step = 2
        for y in stride(from: 0, to: mask.height, by: step) {
            for x in stride(from: 0, to: mask.width, by: step) where mask[x, y] {
                let c = image.color(x: x, y: y)
                r += c.r; g += c.g; b += c.b; n += 1
            }
        }
        return n > 0 ? RGB(r: r / n, g: g / n, b: b / n) : nil
    }

    /// Searches outward in square rings for the closest fish pixel.
    static func nearestMaskedColor(image: RGBAImage, mask: BinaryMask, near p: Point2, maxRadius: Int = 60) -> RGB? {
        let cx = Int(p.x), cy = Int(p.y)
        if mask[cx, cy] { return image.color(x: cx, y: cy) }
        for r in 1...maxRadius {
            for d in -r...r {
                for (x, y) in [(cx + d, cy - r), (cx + d, cy + r), (cx - r, cy + d), (cx + r, cy + d)] where mask[x, y] {
                    return boxSample(image, x: x, y: y, mask: mask)
                }
            }
        }
        return nil
    }

    static func stylize(_ c: RGB, saturation: Double, contrast: Double) -> RGB {
        let l = c.luminance
        var r = l + (c.r - l) * saturation
        var g = l + (c.g - l) * saturation
        var b = l + (c.b - l) * saturation
        r = 0.5 + (r - 0.5) * contrast
        g = 0.5 + (g - 0.5) * contrast
        b = 0.5 + (b - 0.5) * contrast
        return RGB(r: r, g: g, b: b).clamped
    }

    /// Gives each side one dark eye facet: the side facing triangle closest to your eye dot.
    static func paintEye(_ mesh: inout FishMesh, keypoints: FishKeypoints, fork: Double,
                         project: (SIMD3<Float>) -> Point2) {
        let limit = 0.06 * keypoints.forkLengthPixels
        var best: [Bool: (index: Int, distance: Double)] = [:]
        for i in mesh.triangles.indices {
            let n = mesh.faceNormal(i)
            guard abs(n.z) > 0.6 else { continue }
            let c = mesh.centroid(i)
            guard Double(c.x) / fork < 0.25 else { continue }
            let d = project(c).distance(to: keypoints.eye)
            let side = n.z > 0
            if d < limit && d < (best[side]?.distance ?? .infinity) {
                best[side] = (i, d)
            }
        }
        for (_, hit) in best {
            mesh.faceColors[hit.index] = RGB(r: 0.05, g: 0.05, b: 0.06)
        }
    }
}

/// Snaps face colors to a small palette. Fewer distinct colors reads as a
/// game asset, and it keeps the exported model to a handful of materials.
public enum PaletteQuantizer {
    public static func quantize(_ colors: [RGB], maxColors: Int, levels: Int = 6) -> [RGB] {
        guard !colors.isEmpty, maxColors > 0 else { return colors }
        let step = 1.0 / Double(levels - 1)
        func bucket(_ c: RGB) -> RGB {
            RGB(r: (c.r / step).rounded() * step, g: (c.g / step).rounded() * step, b: (c.b / step).rounded() * step)
        }

        // Average the true colors that land in each bucket so the palette isn't washed out.
        var sums: [RGB: (RGB, Int)] = [:]
        for c in colors {
            let k = bucket(c)
            let e = sums[k] ?? (RGB.black, 0)
            sums[k] = (RGB(r: e.0.r + c.r, g: e.0.g + c.g, b: e.0.b + c.b), e.1 + 1)
        }
        var palette: [(key: RGB, color: RGB, count: Int)] = []
        for (key, value) in sums {
            let n = Double(value.1)
            palette.append((key: key, color: RGB(r: value.0.r / n, g: value.0.g / n, b: value.0.b / n), count: value.1))
        }
        palette.sort { $0.count == $1.count ? $0.key.luminance < $1.key.luminance : $0.count > $1.count }

        // Keep the most common buckets, fold the rest into their nearest neighbor.
        let kept = Array(palette.prefix(maxColors))
        var lookup: [RGB: RGB] = [:]
        for entry in palette {
            if let same = kept.first(where: { $0.key == entry.key }) {
                lookup[entry.key] = same.color
            } else {
                let nearest = kept.min { $0.color.distance(to: entry.color) < $1.color.distance(to: entry.color) }!
                lookup[entry.key] = nearest.color
            }
        }
        return colors.map { lookup[bucket($0)] ?? $0 }
    }

    public static func distinctCount(_ colors: [RGB]) -> Int { Set(colors).count }
}
