import Foundation

/// A 2D point in image pixel space (x right, y down) unless noted otherwise.
public struct Point2: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public static let zero = Point2(0, 0)

    public static func + (a: Point2, b: Point2) -> Point2 { Point2(a.x + b.x, a.y + b.y) }
    public static func - (a: Point2, b: Point2) -> Point2 { Point2(a.x - b.x, a.y - b.y) }
    public static func * (a: Point2, s: Double) -> Point2 { Point2(a.x * s, a.y * s) }
    public static prefix func - (a: Point2) -> Point2 { Point2(-a.x, -a.y) }

    public func dot(_ o: Point2) -> Double { x * o.x + y * o.y }
    public var length: Double { (x * x + y * y).squareRoot() }

    public var normalized: Point2 {
        let l = length
        return l > 0 ? self * (1.0 / l) : .zero
    }

    /// Rotated 90 degrees counter clockwise in a y-up frame.
    public var perpendicular: Point2 { Point2(-y, x) }

    public func distance(to o: Point2) -> Double { (self - o).length }

    public static func lerp(_ a: Point2, _ b: Point2, _ t: Double) -> Point2 {
        a + (b - a) * t
    }
}

public enum Polygon2 {
    /// Even-odd point in polygon test.
    public static func contains(_ polygon: [Point2], _ p: Point2) -> Bool {
        guard polygon.count >= 3 else { return false }
        var inside = false
        var j = polygon.count - 1
        for i in 0..<polygon.count {
            let a = polygon[i]
            let b = polygon[j]
            if (a.y > p.y) != (b.y > p.y) {
                let xCross = (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x
                if p.x < xCross { inside.toggle() }
            }
            j = i
        }
        return inside
    }

    /// Andrew's monotone chain convex hull. Returns counter clockwise points.
    public static func convexHull(_ points: [Point2]) -> [Point2] {
        let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard sorted.count >= 3 else { return sorted }

        func cross(_ o: Point2, _ a: Point2, _ b: Point2) -> Double {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }

        var lower: [Point2] = []
        for p in sorted {
            while lower.count >= 2 && cross(lower[lower.count - 2], lower[lower.count - 1], p) <= 0 {
                lower.removeLast()
            }
            lower.append(p)
        }
        var upper: [Point2] = []
        for p in sorted.reversed() {
            while upper.count >= 2 && cross(upper[upper.count - 2], upper[upper.count - 1], p) <= 0 {
                upper.removeLast()
            }
            upper.append(p)
        }
        lower.removeLast()
        upper.removeLast()
        return lower + upper
    }

    /// Grows a polygon away from its centroid by a factor plus a fixed padding.
    public static func expanded(_ polygon: [Point2], scale: Double, padding: Double) -> [Point2] {
        guard !polygon.isEmpty else { return [] }
        let c = centroid(polygon)
        return polygon.map { p in
            let d = p - c
            let l = d.length
            guard l > 0 else { return p }
            return c + d.normalized * (l * scale + padding)
        }
    }

    public static func centroid(_ polygon: [Point2]) -> Point2 {
        guard !polygon.isEmpty else { return .zero }
        var sx = 0.0, sy = 0.0
        for p in polygon { sx += p.x; sy += p.y }
        return Point2(sx / Double(polygon.count), sy / Double(polygon.count))
    }

    public static func area(_ polygon: [Point2]) -> Double {
        guard polygon.count >= 3 else { return 0 }
        var a = 0.0
        var j = polygon.count - 1
        for i in 0..<polygon.count {
            a += (polygon[j].x + polygon[i].x) * (polygon[j].y - polygon[i].y)
            j = i
        }
        return abs(a) / 2
    }
}
