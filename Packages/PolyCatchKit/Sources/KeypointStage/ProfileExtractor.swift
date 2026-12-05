import Foundation
import PolyCatchCore

/// Samples the body outline along the nose to fork axis. This is what the
/// template fitter bends the mesh to match.
public enum ProfileExtractor {
    public static func profile(mask: BinaryMask, keypoints kp: FishKeypoints, stations: Int = 24) -> BodyProfile {
        let length = kp.forkLengthPixels
        guard length > 2, stations >= 3 else {
            return BodyProfile(stations: [.init(t: 0, top: 0, bottom: 0), .init(t: 1, top: 0, bottom: 0)])
        }
        let step = 0.5 / length
        var out: [BodyProfile.Station] = []
        for i in 0..<stations {
            let t = Double(i) / Double(stations - 1)
            let (top, bottom) = extent(mask: mask, kp: kp, t: t, step: step)
            out.append(.init(t: t, top: top, bottom: bottom))
        }

        // Let your dragged keypoints win: scale the outline so the back and belly
        // pass through the dots.
        let dorsal = kp.normalizedCoordinates(of: kp.dorsalTop)
        let belly = kp.normalizedCoordinates(of: kp.bellyBottom)
        let probe = BodyProfile(stations: out)
        let topAtDot = probe.top(at: dorsal.t)
        let bottomAtDot = probe.bottom(at: belly.t)
        let topScale = topAtDot > 0.01 ? clamp(dorsal.h / topAtDot, 0.6, 1.6) : 1
        let bottomScale = bottomAtDot > 0.01 ? clamp(-belly.h / bottomAtDot, 0.6, 1.6) : 1

        var smoothed = out
        for i in out.indices {
            let a = out[max(0, i - 1)], b = out[i], c = out[min(out.count - 1, i + 1)]
            smoothed[i].top = (a.top + 2 * b.top + c.top) / 4 * topScale
            smoothed[i].bottom = (a.bottom + 2 * b.bottom + c.bottom) / 4 * bottomScale
        }
        // The nose is a point, and nothing can be inside out.
        smoothed[0].top = min(smoothed[0].top, 0.015)
        smoothed[0].bottom = min(smoothed[0].bottom, 0.015)
        for i in smoothed.indices where smoothed[i].top + smoothed[i].bottom < 0.01 {
            smoothed[i].top = max(smoothed[i].top, 0.005)
            smoothed[i].bottom = max(smoothed[i].bottom, 0.005)
        }
        return BodyProfile(stations: smoothed)
    }

    /// Height above and below the axis of the mask run nearest the axis at station t.
    static func extent(mask: BinaryMask, kp: FishKeypoints, t: Double, step: Double) -> (Double, Double) {
        var runs: [(lo: Double, hi: Double)] = []
        var runStart: Double? = nil
        var h = -0.6
        var last = h
        while h <= 0.6 {
            let p = kp.imagePoint(t: t, h: h)
            let inside = mask[Int(p.x), Int(p.y)]
            if inside && runStart == nil { runStart = h }
            if !inside, let s = runStart { runs.append((s, last)); runStart = nil }
            last = h
            h += step
        }
        if let s = runStart { runs.append((s, last)) }
        guard !runs.isEmpty else { return (0, 0) }
        let best = runs.min { distance(0, $0) < distance(0, $1) }!
        return (best.hi, -best.lo)
    }

    private static func distance(_ x: Double, _ run: (lo: Double, hi: Double)) -> Double {
        if x >= run.lo && x <= run.hi { return 0 }
        return min(abs(x - run.lo), abs(x - run.hi))
    }

    private static func clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double { min(max(x, lo), hi) }
}
