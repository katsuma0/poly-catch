import Foundation
import PolyCatchCore

/// Traces the outer outline of a mask (Moore neighbor tracing) and simplifies it.
public enum ContourTracer {
    // W, NW, N, NE, E, SE, S, SW: clockwise on screen (y down).
    private static let offsets: [(Int, Int)] = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]

    private static func direction(dx: Int, dy: Int) -> Int {
        for (i, o) in offsets.enumerated() where o.0 == dx && o.1 == dy { return i }
        return 0
    }

    /// Outline of the first blob found in raster order, in pixel centers.
    public static func outline(of mask: BinaryMask) -> [Point2] {
        var start: (Int, Int)? = nil
        search: for y in 0..<mask.height {
            for x in 0..<mask.width where mask[x, y] {
                start = (x, y)
                break search
            }
        }
        guard let s = start else { return [] }

        var contour: [(Int, Int)] = [s]
        var current = s
        var backtrack = (s.0 - 1, s.1)
        let startBacktrack = backtrack
        let limit = 4 * mask.width * mask.height + 8

        for _ in 0..<limit {
            let k = direction(dx: backtrack.0 - current.0, dy: backtrack.1 - current.1)
            var found = false
            for i in 1...8 {
                let idx = (k + i) % 8
                let n = (current.0 + offsets[idx].0, current.1 + offsets[idx].1)
                if mask[n.0, n.1] {
                    let prev = (k + i + 7) % 8
                    backtrack = (current.0 + offsets[prev].0, current.1 + offsets[prev].1)
                    current = n
                    found = true
                    break
                }
            }
            if !found { break } // single pixel
            if current == s && backtrack == startBacktrack { break }
            if current == s && contour.count > 2 {
                // Jacob's criterion can miss on odd shapes; stop on the second visit anyway.
                break
            }
            contour.append(current)
        }
        return contour.map { Point2(Double($0.0) + 0.5, Double($0.1) + 0.5) }
    }

    /// Ramer Douglas Peucker simplification of a closed outline.
    public static func simplify(_ points: [Point2], epsilon: Double) -> [Point2] {
        guard points.count > 4 else { return points }
        // Split the loop at the farthest point from the first so both halves are open polylines.
        let first = points[0]
        var farIndex = 0
        var farDist = -1.0
        for (i, p) in points.enumerated() {
            let d = p.distance(to: first)
            if d > farDist { farDist = d; farIndex = i }
        }
        let a = Array(points[0...farIndex])
        let b = Array(points[farIndex...]) + [first]
        let sa = rdp(a, epsilon)
        let sb = rdp(b, epsilon)
        return Array(sa.dropLast()) + Array(sb.dropLast())
    }

    static func rdp(_ pts: [Point2], _ epsilon: Double) -> [Point2] {
        guard pts.count > 2, let first = pts.first, let last = pts.last else { return pts }
        var maxD = 0.0
        var index = 0
        let line = last - first
        let len = line.length
        for i in 1..<(pts.count - 1) {
            let d: Double
            if len < 1e-9 {
                d = pts[i].distance(to: first)
            } else {
                let w = pts[i] - first
                d = abs(line.x * w.y - line.y * w.x) / len
            }
            if d > maxD { maxD = d; index = i }
        }
        if maxD > epsilon {
            let left = rdp(Array(pts[0...index]), epsilon)
            let right = rdp(Array(pts[index...]), epsilon)
            return Array(left.dropLast()) + right
        }
        return [first, last]
    }
}
