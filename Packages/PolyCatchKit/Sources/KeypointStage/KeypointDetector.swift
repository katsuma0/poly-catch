import Foundation
import PolyCatchCore

/// Finds nose, tail fork, top of back, belly, and eye from the fish mask.
///
/// The idea: the fish's long axis is the mask's principal axis. Slice the
/// mask across that axis and you get a width profile. The tail end has a
/// narrow peduncle followed by a wide fin, the head end just tapers. That
/// tells you which way the fish faces. The back is whichever side points up
/// in the photo.
public enum KeypointDetector {
    public static let binCount = 48

    struct Slice {
        var minW = Double.infinity
        var maxW = -Double.infinity
        var count = 0
        var width: Double { count > 0 ? maxW - minW : 0 }
        var center: Double { count > 0 ? (minW + maxW) / 2 : 0 }
    }

    struct Frame {
        var c: Point2
        var u: Point2
        var v: Point2
        var sMin: Double
        var sMax: Double
        var slices: [Slice]

        var span: Double { max(sMax - sMin, 1e-9) }

        func binIndex(_ s: Double) -> Int {
            min(slices.count - 1, max(0, Int((s - sMin) / span * Double(slices.count))))
        }

        func binCenter(_ i: Int) -> Double {
            sMin + (Double(i) + 0.5) / Double(slices.count) * span
        }

        func point(s: Double, w: Double) -> Point2 { c + u * s + v * w }
    }

    public static func detect(in mask: BinaryMask) -> FishKeypoints? {
        let points = samplePoints(mask)
        guard points.count >= 30 else { return nil }

        // Principal axis.
        var cx = 0.0, cy = 0.0
        for p in points { cx += p.x; cy += p.y }
        let n = Double(points.count)
        let c = Point2(cx / n, cy / n)
        var sxx = 0.0, syy = 0.0, sxy = 0.0
        for p in points {
            let d = p - c
            sxx += d.x * d.x; syy += d.y * d.y; sxy += d.x * d.y
        }
        let theta = 0.5 * atan2(2 * sxy, sxx - syy)
        var u = Point2(cos(theta), sin(theta))

        var frame = makeFrame(points: points, c: c, u: u)
        if tailIsAtStart(frame) {
            u = -u
            frame = makeFrame(points: points, c: c, u: u)
        }
        return keypoints(from: frame, points: points)
    }

    static func samplePoints(_ mask: BinaryMask) -> [Point2] {
        let total = mask.count
        let step = max(1, Int((Double(total) / 40000).squareRoot()))
        var pts: [Point2] = []
        pts.reserveCapacity(total / (step * step) + 1)
        for y in stride(from: 0, to: mask.height, by: step) {
            for x in stride(from: 0, to: mask.width, by: step) where mask[x, y] {
                pts.append(Point2(Double(x) + 0.5, Double(y) + 0.5))
            }
        }
        return pts
    }

    static func makeFrame(points: [Point2], c: Point2, u: Point2) -> Frame {
        var v = Point2(-u.y, u.x)
        if v.y > 0 { v = -v } // back points up in the photo
        var sMin = Double.infinity, sMax = -Double.infinity
        for p in points {
            let s = (p - c).dot(u)
            sMin = min(sMin, s); sMax = max(sMax, s)
        }
        var frame = Frame(c: c, u: u, v: v, sMin: sMin, sMax: sMax,
                          slices: [Slice](repeating: Slice(), count: binCount))
        for p in points {
            let d = p - c
            let i = frame.binIndex(d.dot(u))
            let w = d.dot(v)
            frame.slices[i].minW = min(frame.slices[i].minW, w)
            frame.slices[i].maxW = max(frame.slices[i].maxW, w)
            frame.slices[i].count += 1
        }
        return frame
    }

    /// How much a fin flares beyond a narrow waist near one end. Tails score high.
    static func tailScore(_ widths: [Double]) -> Double {
        let lo = 2
        let hi = max(lo + 1, Int(Double(widths.count) * 0.35))
        guard hi < widths.count else { return 0 }
        var minIndex = lo
        for i in lo...hi where widths[i] > 0 && (widths[minIndex] <= 0 || widths[i] < widths[minIndex]) {
            minIndex = i
        }
        let waist = widths[minIndex]
        guard waist > 0, minIndex > 0 else { return 0 }
        let flare = widths[0..<minIndex].max() ?? 0
        return flare / waist
    }

    static func tailIsAtStart(_ frame: Frame) -> Bool {
        let widths = frame.slices.map(\.width)
        let startScore = tailScore(widths)
        let endScore = tailScore(Array(widths.reversed()))
        if max(startScore, endScore) > 1.15 && abs(startScore - endScore) > 0.1 {
            return startScore > endScore
        }
        // No clear tail fin: the head end is the chunkier one.
        let quarter = max(1, widths.count / 4)
        let startMean = widths.prefix(quarter).reduce(0, +)
        let endMean = widths.suffix(quarter).reduce(0, +)
        return startMean < endMean
    }

    static func keypoints(from f: Frame, points: [Point2]) -> FishKeypoints {
        let total = f.span
        let maxWidth = f.slices.map(\.width).max() ?? 1

        // Nose: the very tip, centered on the points there.
        var noseW = 0.0, noseCount = 0.0
        for p in points {
            let d = p - f.c
            if d.dot(f.u) < f.sMin + 0.015 * total { noseW += d.dot(f.v); noseCount += 1 }
        }
        let nose = f.point(s: f.sMin, w: noseCount > 0 ? noseW / noseCount : f.slices[0].center)

        // Peduncle centerline, from the slices around 75 to 85 percent.
        let lo = f.binIndex(f.sMin + 0.72 * total), hi = f.binIndex(f.sMin + 0.85 * total)
        var centerSum = 0.0, centerCount = 0.0
        for i in lo...max(lo, hi) where f.slices[i].count > 0 {
            centerSum += f.slices[i].center; centerCount += 1
        }
        let tailCenter = centerCount > 0 ? centerSum / centerCount : 0

        // Fork: deepest point of the notch along the centerline.
        let band = max(1.5, 0.04 * maxWidth)
        var notchS = -Double.infinity
        for p in points {
            let d = p - f.c
            let s = d.dot(f.u)
            if s > f.sMin + 0.8 * total && abs(d.dot(f.v) - tailCenter) < band {
                notchS = max(notchS, s)
            }
        }
        if !notchS.isFinite { notchS = f.sMax }
        let fork = f.point(s: notchS, w: tailCenter)
        let forkLength = max(notchS - f.sMin, 1)

        // Back and belly: extremes of the body, ignoring the tail fin.
        let bodyEnd = f.binIndex(f.sMin + 0.8 * total)
        var topIndex = 0, bottomIndex = 0
        for i in 0...bodyEnd where f.slices[i].count > 0 {
            if f.slices[topIndex].count == 0 || f.slices[i].maxW > f.slices[topIndex].maxW { topIndex = i }
            if f.slices[bottomIndex].count == 0 || f.slices[i].minW < f.slices[bottomIndex].minW { bottomIndex = i }
        }
        let dorsal = f.point(s: f.binCenter(topIndex), w: f.slices[topIndex].maxW)
        let belly = f.point(s: f.binCenter(bottomIndex), w: f.slices[bottomIndex].minW)

        // Eye: a bit behind the nose, above the centerline.
        let eyeS = f.sMin + 0.08 * forkLength
        let eyeSlice = f.slices[f.binIndex(eyeS)]
        let eyeW = eyeSlice.count > 0 ? eyeSlice.center + 0.4 * (eyeSlice.maxW - eyeSlice.center) : 0
        let eye = f.point(s: eyeS, w: eyeW)

        return FishKeypoints(nose: nose, tailFork: fork, dorsalTop: dorsal, bellyBottom: belly, eye: eye)
    }
}
