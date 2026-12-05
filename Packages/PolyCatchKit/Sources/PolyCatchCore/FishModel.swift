import Foundation
import simd

/// The five landmarks the fitter needs, in working image pixel coordinates.
public struct FishKeypoints: Codable, Equatable, Sendable {
    public var nose: Point2
    public var tailFork: Point2
    public var dorsalTop: Point2
    public var bellyBottom: Point2
    public var eye: Point2

    public init(nose: Point2, tailFork: Point2, dorsalTop: Point2, bellyBottom: Point2, eye: Point2) {
        self.nose = nose
        self.tailFork = tailFork
        self.dorsalTop = dorsalTop
        self.bellyBottom = bellyBottom
        self.eye = eye
    }

    public enum Kind: String, CaseIterable, Identifiable, Sendable {
        case nose, tailFork, dorsalTop, bellyBottom, eye
        public var id: String { rawValue }

        public var label: String {
            switch self {
            case .nose: return "Nose"
            case .tailFork: return "Tail fork"
            case .dorsalTop: return "Top of back"
            case .bellyBottom: return "Belly"
            case .eye: return "Eye"
            }
        }
    }

    public subscript(kind: Kind) -> Point2 {
        get {
            switch kind {
            case .nose: return nose
            case .tailFork: return tailFork
            case .dorsalTop: return dorsalTop
            case .bellyBottom: return bellyBottom
            case .eye: return eye
            }
        }
        set {
            switch kind {
            case .nose: nose = newValue
            case .tailFork: tailFork = newValue
            case .dorsalTop: dorsalTop = newValue
            case .bellyBottom: bellyBottom = newValue
            case .eye: eye = newValue
            }
        }
    }

    /// Nose to fork distance in pixels.
    public var forkLengthPixels: Double { nose.distance(to: tailFork) }

    /// Unit vector from nose to tail fork.
    public var axis: Point2 { (tailFork - nose).normalized }

    /// Unit vector perpendicular to the axis, pointing at the back of the fish.
    public var dorsalDirection: Point2 {
        let u = axis
        var v = Point2(-u.y, u.x)
        if (dorsalTop - nose).dot(v) < 0 { v = -v }
        return v
    }

    /// Expresses an image point as (t along the fork length, height toward the back),
    /// both as fractions of the fork length.
    public func normalizedCoordinates(of p: Point2) -> (t: Double, h: Double) {
        let l = max(forkLengthPixels, 1e-9)
        let d = p - nose
        return (d.dot(axis) / l, d.dot(dorsalDirection) / l)
    }

    /// Inverse of `normalizedCoordinates`.
    public func imagePoint(t: Double, h: Double) -> Point2 {
        let l = forkLengthPixels
        return nose + axis * (t * l) + dorsalDirection * (h * l)
    }
}

/// Body outline sampled along the spine. Heights are fractions of fork length,
/// measured from the nose to fork axis. `top` points at the back, `bottom` at the belly.
public struct BodyProfile: Codable, Equatable, Sendable {
    public struct Station: Codable, Equatable, Sendable {
        public var t: Double
        public var top: Double
        public var bottom: Double

        public init(t: Double, top: Double, bottom: Double) {
            self.t = t
            self.top = top
            self.bottom = bottom
        }

        public var depth: Double { top + bottom }
        public var center: Double { (top - bottom) / 2 }
    }

    public var stations: [Station]

    public init(stations: [Station]) {
        self.stations = stations.sorted { $0.t < $1.t }
    }

    public func top(at t: Double) -> Double { sample(t).top }
    public func bottom(at t: Double) -> Double { sample(t).bottom }
    public func depth(at t: Double) -> Double { sample(t).depth }
    public func center(at t: Double) -> Double { sample(t).center }

    public var maxDepth: Double { stations.map(\.depth).max() ?? 0 }

    /// Linear interpolation between stations, clamped at the ends.
    public func sample(_ t: Double) -> Station {
        guard let first = stations.first, let last = stations.last else {
            return Station(t: t, top: 0, bottom: 0)
        }
        if t <= first.t { return Station(t: t, top: first.top, bottom: first.bottom) }
        if t >= last.t { return Station(t: t, top: last.top, bottom: last.bottom) }
        var lo = 0
        var hi = stations.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if stations[mid].t <= t { lo = mid } else { hi = mid }
        }
        let a = stations[lo], b = stations[hi]
        let span = b.t - a.t
        let f = span > 0 ? (t - a.t) / span : 0
        return Station(t: t, top: a.top + (b.top - a.top) * f, bottom: a.bottom + (b.bottom - a.bottom) * f)
    }
}

/// A triangle mesh with one flat color per face. Units are meters once fitted.
/// Convention: x runs nose to tail, y is up, z is the fish's left/right.
public struct FishMesh: Codable, Equatable, Sendable {
    public struct Triangle: Codable, Equatable, Hashable, Sendable {
        public var a: Int
        public var b: Int
        public var c: Int

        public init(_ a: Int, _ b: Int, _ c: Int) {
            self.a = a
            self.b = b
            self.c = c
        }

        public var flipped: Triangle { Triangle(a, c, b) }
    }

    public var positions: [SIMD3<Float>]
    public var triangles: [Triangle]
    /// One per triangle once colored. Empty before coloring.
    public var faceColors: [RGB]

    public init(positions: [SIMD3<Float>], triangles: [Triangle], faceColors: [RGB] = []) {
        self.positions = positions
        self.triangles = triangles
        self.faceColors = faceColors
    }

    public var triangleCount: Int { triangles.count }

    public func vertices(of tri: Triangle) -> (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>) {
        (positions[tri.a], positions[tri.b], positions[tri.c])
    }

    public func faceNormal(_ index: Int) -> SIMD3<Float> {
        let (p0, p1, p2) = vertices(of: triangles[index])
        let n = simd_cross(p1 - p0, p2 - p0)
        let l = simd_length(n)
        return l > 0 ? n / l : SIMD3<Float>(0, 1, 0)
    }

    public func centroid(_ index: Int) -> SIMD3<Float> {
        let (p0, p1, p2) = vertices(of: triangles[index])
        return (p0 + p1 + p2) / 3
    }

    public func boundingBox() -> (min: SIMD3<Float>, max: SIMD3<Float>) {
        guard var lo = positions.first else { return (.zero, .zero) }
        var hi = lo
        for p in positions {
            lo = pointwiseMin(lo, p)
            hi = pointwiseMax(hi, p)
        }
        return (lo, hi)
    }

    public func encoded() throws -> Data {
        try JSONEncoder().encode(self)
    }

    public static func decoded(from data: Data) throws -> FishMesh {
        try JSONDecoder().decode(FishMesh.self, from: data)
    }
}
