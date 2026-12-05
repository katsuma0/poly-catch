import Foundation
import simd
import PolyCatchCore

/// Turns a scanned, colored fish into a cute low poly toy without losing what
/// makes it yours: the colors and silhouette still come from the photo.
///
/// - Lifts and brightens the scanned palette so it reads like a toy.
/// - Puffs the body out a little in the middle.
/// - Adds big faceted eyes with a pupil and a highlight, on both sides.
/// - Blushes the cheek just behind and below the eye.
public enum CuteStyler {
    public struct Options: Sendable {
        public var chubbiness: Float = 0.22
        public var eyeSize: Float = 0.06
        public var blush = RGB(r: 1.0, g: 0.52, b: 0.58)
        public var blushStrength = 0.6
        public var lift = 0.16
        public var saturation = 1.12
        public init() {}
    }

    public static let eyeWhite = RGB(r: 0.98, g: 0.98, b: 0.96)
    public static let pupil = RGB(r: 0.07, g: 0.07, b: 0.1)

    public static func stylize(_ mesh: FishMesh, forkLengthMeters: Double, keypoints: FishKeypoints,
                               options: Options = Options()) -> FishMesh {
        let fork = Float(max(forkLengthMeters, 1e-6))
        var out = mesh

        // 1. Chubby: puff the sides out most around mid body, a touch taller too.
        for i in out.positions.indices {
            let p = out.positions[i]
            let t = min(max((p.x / fork - 0.04) / 0.8, 0), 1)
            let bump = sin(Float.pi * t)
            out.positions[i] = SIMD3(p.x, p.y * (1 + options.chubbiness * 0.3 * bump), p.z * (1 + options.chubbiness * bump))
        }

        // 2. Toy palette: lift shadows and add a little pop.
        if out.faceColors.count == out.triangles.count {
            out.faceColors = out.faceColors.map { lifted($0, lift: options.lift, saturation: options.saturation) }
        } else {
            out.faceColors = Array(repeating: RGB(r: 0.6, g: 0.6, b: 0.6), count: out.triangles.count)
        }

        // Where the eye sits on the body, in mesh space.
        let n = keypoints.normalizedCoordinates(of: keypoints.eye)
        let eyeX = Float(n.t) * fork
        let eyeY = Float(n.h) * fork
        let surfaceZ = sideSurfaceZ(out, x: eyeX, y: eyeY, radius: 0.08 * fork) ?? 0.03 * fork

        // 3. Blush on the cheek, both sides.
        let cheek = SIMD2(eyeX + 0.075 * fork, eyeY - 0.06 * fork)
        let cheekRadius = 0.05 * fork
        for i in out.triangles.indices {
            let normal = out.faceNormal(i)
            guard abs(normal.z) > 0.4 else { continue }
            let c = mirrorStableCentroidXY(out, face: i)
            let d = simd_distance(c, cheek)
            guard d < cheekRadius else { continue }
            let falloff = Double(1 - d / cheekRadius)
            out.faceColors[i] = mix(out.faceColors[i], options.blush, options.blushStrength * (0.5 + 0.5 * falloff))
        }

        // 4. Eyes: white, pupil looking a little forward, sparkle highlight.
        let r = options.eyeSize * fork
        let base = surfaceZ + r * 0.1
        let parts: [(center: SIMD3<Float>, radii: SIMD3<Float>, color: RGB)] = [
            (SIMD3<Float>(eyeX, eyeY, base), SIMD3<Float>(r, r, r * 0.55), eyeWhite),
            (SIMD3<Float>(eyeX - 0.14 * r, eyeY - 0.02 * r, base + 0.36 * r),
             SIMD3<Float>(0.62 * r, 0.62 * r, 0.32 * r), pupil),
            (SIMD3<Float>(eyeX - 0.32 * r, eyeY + 0.3 * r, base + 0.62 * r),
             SIMD3<Float>(0.22 * r, 0.22 * r, 0.12 * r), eyeWhite),
        ]
        for part in parts {
            // Build the +z eye, then reflect it exactly so both sides are true mirror images.
            let piece = ellipsoid(center: part.center, radii: part.radii)
            append(piece, color: part.color, to: &out)
            append(mirroredZ(piece), color: part.color, to: &out)
        }
        return out
    }

    /// Reflects a part through the z = 0 plane, flipping winding so faces still point out.
    /// Swapping the first two corners (rather than the last two) keeps the centroid sum in the
    /// same order, so mirrored centroids match bit for bit.
    static func mirroredZ(_ part: (positions: [SIMD3<Float>], triangles: [FishMesh.Triangle]))
        -> (positions: [SIMD3<Float>], triangles: [FishMesh.Triangle]) {
        let positions = part.positions.map { SIMD3<Float>($0.x, $0.y, -$0.z) }
        let triangles = part.triangles.map { FishMesh.Triangle($0.b, $0.a, $0.c) }
        return (positions, triangles)
    }

    /// Face centroid in x and y, summed in a fixed corner order so a face and its z mirror
    /// give bit-identical results no matter how their corners are wound.
    static func mirrorStableCentroidXY(_ mesh: FishMesh, face: Int) -> SIMD2<Float> {
        let t = mesh.triangles[face]
        let corners = [mesh.positions[t.a], mesh.positions[t.b], mesh.positions[t.c]].sorted {
            ($0.x, $0.y, abs($0.z)) < ($1.x, $1.y, abs($1.z))
        }
        let sum = (corners[0] + corners[1]) + corners[2]
        return SIMD2(sum.x / 3, sum.y / 3)
    }

    /// Outermost side-facing surface near (x, y), on the +z side.
    static func sideSurfaceZ(_ mesh: FishMesh, x: Float, y: Float, radius: Float) -> Float? {
        var best: (distance: Float, z: Float)?
        for i in mesh.triangles.indices {
            let normal = mesh.faceNormal(i)
            guard normal.z > 0.5 else { continue }
            let c = mesh.centroid(i)
            let d = simd_distance(SIMD2(c.x, c.y), SIMD2(x, y))
            guard d < radius else { continue }
            if best == nil || d < best!.distance { best = (d, c.z) }
        }
        return best?.z
    }

    static func lifted(_ c: RGB, lift: Double, saturation: Double) -> RGB {
        let l = c.luminance
        let s = RGB(r: l + (c.r - l) * saturation, g: l + (c.g - l) * saturation, b: l + (c.b - l) * saturation)
        return RGB(r: s.r * (1 - lift) + lift, g: s.g * (1 - lift) + lift, b: s.b * (1 - lift) + lift).clamped
    }

    static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        let k = min(max(t, 0), 1)
        return RGB(r: a.r + (b.r - a.r) * k, g: a.g + (b.g - a.g) * k, b: a.b + (b.b - a.b) * k)
    }

    /// Low poly ellipsoid: 4 rings by 7 segments, faces wound outward.
    static func ellipsoid(center: SIMD3<Float>, radii: SIMD3<Float>, rings: Int = 4, segments: Int = 7)
        -> (positions: [SIMD3<Float>], triangles: [FishMesh.Triangle]) {
        var positions: [SIMD3<Float>] = [center + SIMD3(0, radii.y, 0)]
        for ring in 1..<rings {
            let phi = Float.pi * Float(ring) / Float(rings)
            for s in 0..<segments {
                let theta = 2 * Float.pi * Float(s) / Float(segments)
                let unit = SIMD3<Float>(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
                positions.append(center + unit * radii)
            }
        }
        positions.append(center - SIMD3(0, radii.y, 0))
        let bottom = positions.count - 1

        func ringIndex(_ ring: Int, _ s: Int) -> Int { 1 + (ring - 1) * segments + (s % segments) }

        var triangles: [FishMesh.Triangle] = []
        for s in 0..<segments {
            triangles.append(.init(0, ringIndex(1, s), ringIndex(1, s + 1)))
            triangles.append(.init(bottom, ringIndex(rings - 1, s + 1), ringIndex(rings - 1, s)))
        }
        if rings > 2 {
            for ring in 1..<(rings - 1) {
                for s in 0..<segments {
                    let a = ringIndex(ring, s), b = ringIndex(ring, s + 1)
                    let c = ringIndex(ring + 1, s), d = ringIndex(ring + 1, s + 1)
                    triangles.append(.init(a, c, b))
                    triangles.append(.init(b, c, d))
                }
            }
        }
        // Make every face point away from the center, whatever the winding above.
        triangles = triangles.map { tri in
            let p0 = positions[tri.a], p1 = positions[tri.b], p2 = positions[tri.c]
            let normal = simd_cross(p1 - p0, p2 - p0)
            let outward = (p0 + p1 + p2) / 3 - center
            return simd_dot(normal, outward) < 0 ? tri.flipped : tri
        }
        return (positions, triangles)
    }

    static func append(_ part: (positions: [SIMD3<Float>], triangles: [FishMesh.Triangle]), color: RGB,
                       to mesh: inout FishMesh) {
        let offset = mesh.positions.count
        mesh.positions += part.positions
        for tri in part.triangles {
            mesh.triangles.append(.init(tri.a + offset, tri.b + offset, tri.c + offset))
            mesh.faceColors.append(color)
        }
    }
}

extension CuteStyler {
    /// Exposed for tests.
    public static func ellipsoidForTesting(center: SIMD3<Float>, radii: SIMD3<Float>)
        -> (positions: [SIMD3<Float>], triangles: [FishMesh.Triangle]) {
        ellipsoid(center: center, radii: radii)
    }
}
