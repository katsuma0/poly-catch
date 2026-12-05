import Foundation
import simd
import PolyCatchCore

/// Bends a template to your fish's outline, mirrors it, and scales it to real size.
///
/// - Body vertices: each station's cross section is shifted and stretched so
///   the top and bottom land on the measured outline.
/// - Fins ride along: dorsal fins move with the back, anal and pelvic fins
///   with the belly, the tail with the peduncle. They grow a little with deeper
///   fish but keep their shape.
public enum TemplateFitter {
    public struct Output: Sendable {
        /// Full, mirrored mesh in meters. Nose at x = 0, centerline at y = 0 near the head.
        public var mesh: FishMesh
        public var forkLengthMeters: Double
    }

    public static func fit(_ template: FishTemplate, to target: BodyProfile, totalLengthMeters: Double) -> Output {
        let half = deformHalf(template, to: target)
        let full = MeshMirror.mirrored(half)
        let forkLength = totalLengthMeters / (1 + template.tailExtension)
        let scale = Float(forkLength)
        let scaled = FishMesh(positions: full.positions.map { $0 * scale }, triangles: full.triangles)
        return Output(mesh: scaled, forkLengthMeters: forkLength)
    }

    /// One side, still in fork length units.
    public static func deformHalf(_ template: FishTemplate, to target: BodyProfile) -> FishMesh {
        let tmplMax = max(template.profile.maxDepth, 1e-4)
        let finScale = clamp(target.maxDepth / tmplMax, 0.7, 1.4)
        var out = template.positions
        for i in out.indices {
            let p = template.positions[i]
            let s = Double(template.stations[i])
            let tm = template.profile.sample(s)
            let tg = target.sample(s)
            let sy = clamp(tg.depth / max(tm.depth, 1e-4), 0.3, 3)
            let y = Double(p.y)
            var ny = y
            var nz = Double(p.z)
            switch template.parts[i] {
            case .body, .pectoralFin:
                ny = tg.center + (y - tm.center) * sy
                nz = nz * sy
            case .dorsalFin, .adiposeFin:
                ny = tg.top + (y - tm.top) * finScale
            case .analFin, .pelvicFin:
                ny = -tg.bottom + (y + tm.bottom) * finScale
            case .tailFin:
                let a = template.tailAttachStation
                ny = target.center(at: a) + (y - template.profile.center(at: a)) * finScale
            }
            out[i] = SIMD3(p.x, Float(ny), Float(nz))
        }
        var mesh = FishMesh(positions: out, triangles: template.triangles)
        orientOutward(&mesh, target: target)
        return mesh
    }

    /// Flips any triangle whose normal points into the fish, so flat shading
    /// never shows a dark inside out face.
    static func orientOutward(_ mesh: inout FishMesh, target: BodyProfile) {
        for i in mesh.triangles.indices {
            let c = mesh.centroid(i)
            let t = Double(min(max(c.x, 0), 1))
            let ref = SIMD3<Float>(c.x, Float(target.center(at: t)), 0)
            if simd_dot(mesh.faceNormal(i), c - ref) < 0 {
                mesh.triangles[i] = mesh.triangles[i].flipped
            }
        }
    }

    private static func clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double { min(max(x, lo), hi) }
}

/// Fish are close enough to symmetric: build one side, reflect it for the other.
public enum MeshMirror {
    public static func mirrored(_ half: FishMesh, planeTolerance: Float = 1e-5) -> FishMesh {
        var positions = half.positions
        var mirror = [Int](repeating: 0, count: half.positions.count)
        for (i, p) in half.positions.enumerated() {
            if abs(p.z) <= planeTolerance {
                positions[i].z = 0
                mirror[i] = i
            } else {
                mirror[i] = positions.count
                positions.append(SIMD3(p.x, p.y, -p.z))
            }
        }
        var triangles = half.triangles
        var colors = half.faceColors
        for (k, tri) in half.triangles.enumerated() {
            let m = FishMesh.Triangle(mirror[tri.a], mirror[tri.c], mirror[tri.b])
            // A triangle lying in the plane would just duplicate itself.
            if m.a == tri.a && m.b == tri.c && m.c == tri.b { continue }
            triangles.append(m)
            if k < half.faceColors.count { colors.append(half.faceColors[k]) }
        }
        return FishMesh(positions: positions, triangles: triangles,
                        faceColors: colors.count == triangles.count ? colors : [])
    }
}
