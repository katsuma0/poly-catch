import Foundation
import PolyCatchCore

/// Placeholder templates built in code. Each one is a lofted body plus flat
/// fins, about 400 to 600 triangles once mirrored. Drop a real model in the
/// app bundle (see TemplateLibrary) and it takes over.
public enum ProceduralTemplates {
    struct FinSpec {
        var start: Double
        var end: Double
        var height: Double
        var segments: Int
        /// 0 = smooth edge, 1 = very spiky.
        var spikiness: Double
    }

    struct Spec {
        /// (t, top, bottom) keyframes in fork length units.
        var profile: [(Double, Double, Double)]
        /// Half width as a fraction of half depth.
        var widthRatio: Double
        var dorsal: [FinSpec]
        var adipose: FinSpec?
        var anal: FinSpec
        var pelvicStation: Double
        var tailLobe: Double
    }

    static func spec(for species: Species) -> Spec {
        switch species {
        case .largemouthBass:
            return Spec(
                profile: [(0, 0, 0), (0.05, 0.07, 0.06), (0.15, 0.13, 0.11), (0.3, 0.17, 0.14), (0.45, 0.175, 0.15),
                          (0.6, 0.15, 0.13), (0.75, 0.09, 0.08), (0.85, 0.055, 0.05), (0.94, 0.05, 0.045)],
                widthRatio: 0.5,
                dorsal: [FinSpec(start: 0.33, end: 0.52, height: 0.075, segments: 4, spikiness: 0.35),
                         FinSpec(start: 0.53, end: 0.72, height: 0.085, segments: 3, spikiness: 0)],
                adipose: nil,
                anal: FinSpec(start: 0.66, end: 0.79, height: 0.065, segments: 2, spikiness: 0),
                pelvicStation: 0.3,
                tailLobe: 0.13)
        case .northernPike:
            return Spec(
                profile: [(0, 0, 0), (0.05, 0.03, 0.025), (0.15, 0.06, 0.05), (0.3, 0.075, 0.07), (0.5, 0.085, 0.08),
                          (0.65, 0.08, 0.075), (0.8, 0.06, 0.055), (0.9, 0.04, 0.035), (0.94, 0.035, 0.03)],
                widthRatio: 0.7,
                dorsal: [FinSpec(start: 0.73, end: 0.87, height: 0.07, segments: 3, spikiness: 0)],
                adipose: nil,
                anal: FinSpec(start: 0.74, end: 0.87, height: 0.065, segments: 3, spikiness: 0),
                pelvicStation: 0.5,
                tailLobe: 0.1)
        case .walleye:
            return Spec(
                profile: [(0, 0, 0), (0.05, 0.05, 0.04), (0.15, 0.09, 0.07), (0.3, 0.115, 0.09), (0.45, 0.12, 0.095),
                          (0.6, 0.105, 0.085), (0.75, 0.07, 0.06), (0.88, 0.045, 0.04), (0.94, 0.04, 0.035)],
                widthRatio: 0.55,
                dorsal: [FinSpec(start: 0.3, end: 0.5, height: 0.08, segments: 5, spikiness: 0.45),
                         FinSpec(start: 0.55, end: 0.72, height: 0.07, segments: 3, spikiness: 0)],
                adipose: nil,
                anal: FinSpec(start: 0.68, end: 0.8, height: 0.06, segments: 2, spikiness: 0),
                pelvicStation: 0.32,
                tailLobe: 0.11)
        case .rainbowTrout:
            return Spec(
                profile: [(0, 0, 0), (0.05, 0.05, 0.045), (0.15, 0.1, 0.08), (0.3, 0.13, 0.11), (0.45, 0.135, 0.115),
                          (0.6, 0.115, 0.1), (0.75, 0.075, 0.065), (0.88, 0.05, 0.045), (0.94, 0.045, 0.04)],
                widthRatio: 0.5,
                dorsal: [FinSpec(start: 0.4, end: 0.55, height: 0.08, segments: 3, spikiness: 0)],
                adipose: FinSpec(start: 0.76, end: 0.81, height: 0.025, segments: 1, spikiness: 0),
                anal: FinSpec(start: 0.65, end: 0.76, height: 0.06, segments: 2, spikiness: 0),
                pelvicStation: 0.5,
                tailLobe: 0.11)
        }
    }

    static let bodyStations: [Double] = [0, 0.03, 0.07, 0.12, 0.18, 0.25, 0.33, 0.42, 0.51, 0.6, 0.68, 0.75, 0.81, 0.86, 0.9, 0.94]
    static let ringSegments = 8 // ring has segments + 1 points, top to bottom
    static let medianFinOffset: Float = 0.004

    public static func make(_ species: Species) -> FishTemplate {
        let spec = Self.spec(for: species)
        let profile = BodyProfile(stations: spec.profile.map { .init(t: $0.0, top: $0.1, bottom: $0.2) })
        var b = MeshBuilder()
        let tailExtension = species.totalToForkRatio - 1

        // Body: lofted rings, nose fan, end cap.
        let ringCount = ringSegments + 1
        func ringPoint(_ t: Double, _ j: Int) -> SIMD3<Float> {
            let s = profile.sample(t)
            let phi = Double.pi / 2 - Double.pi * Double(j) / Double(ringSegments)
            let halfDepth = s.depth / 2
            let y = s.center + halfDepth * sin(phi)
            var z = spec.widthRatio * halfDepth * cos(phi)
            if abs(z) < 1e-6 { z = 0 }
            return SIMD3(Float(t), Float(y), Float(z))
        }

        let nose = b.add(SIMD3(0, Float(profile.center(at: 0)), 0), .body, 0)
        var rings: [[Int]] = []
        for t in bodyStations.dropFirst() {
            rings.append((0..<ringCount).map { j in b.add(ringPoint(t, j), .body, Float(t)) })
        }
        for j in 0..<ringSegments {
            b.tri(nose, rings[0][j + 1], rings[0][j])
        }
        for i in 0..<(rings.count - 1) {
            for j in 0..<ringSegments {
                let a = rings[i][j], c = rings[i][j + 1], d = rings[i + 1][j + 1], e = rings[i + 1][j]
                b.tri(a, c, d)
                b.tri(a, d, e)
            }
        }
        let endT = bodyStations.last!
        let cap = b.add(SIMD3(Float(endT), Float(profile.center(at: endT)), 0), .body, Float(endT))
        for j in 0..<ringSegments {
            b.tri(cap, rings[rings.count - 1][j], rings[rings.count - 1][j + 1])
        }

        // Median fins sit just off the center plane; the mirror makes them two sided.
        for fin in spec.dorsal {
            addMedianFin(&b, fin, profile: profile, part: .dorsalFin, up: true)
        }
        if let adipose = spec.adipose {
            addMedianFin(&b, adipose, profile: profile, part: .adiposeFin, up: true)
        }
        addMedianFin(&b, spec.anal, profile: profile, part: .analFin, up: false)
        addTail(&b, profile: profile, attach: endT, lobe: spec.tailLobe, extensionLength: tailExtension)
        addPectoral(&b, profile: profile, widthRatio: spec.widthRatio)
        addPelvic(&b, profile: profile, at: spec.pelvicStation)

        return FishTemplate(species: species, positions: b.positions, triangles: b.triangles, parts: b.parts,
                            stations: b.stations, profile: profile, tailExtension: tailExtension,
                            tailAttachStation: endT)
    }

    static func addMedianFin(_ b: inout MeshBuilder, _ fin: FinSpec, profile: BodyProfile,
                             part: FishTemplate.Part, up: Bool) {
        let z = medianFinOffset
        var base: [Int] = []
        var tips: [Int] = []
        for i in 0...fin.segments {
            let f = Double(i) / Double(fin.segments)
            let t = fin.start + (fin.end - fin.start) * f
            let edge = up ? profile.top(at: t) : -profile.bottom(at: t)
            let sign = up ? 1.0 : -1.0
            // Front rays are tallest; spiny fins alternate.
            var h = fin.height * (1.0 - 0.45 * f)
            if fin.spikiness > 0 && i % 2 == 1 { h *= 1 - fin.spikiness }
            let sunk = edge - sign * 0.012
            base.append(b.add(SIMD3(Float(t), Float(sunk), z), part, Float(t)))
            tips.append(b.add(SIMD3(Float(t + 0.035), Float(edge + sign * h), z), part, Float(t)))
        }
        for i in 0..<fin.segments {
            b.tri(base[i], base[i + 1], tips[i + 1])
            b.tri(base[i], tips[i + 1], tips[i])
        }
    }

    static func addTail(_ b: inout MeshBuilder, profile: BodyProfile, attach: Double, lobe: Double, extensionLength: Double) {
        let z = medianFinOffset
        let s = profile.sample(attach)
        let c = s.center
        let pd = s.depth / 2
        let tip = 1 + extensionLength
        func v(_ x: Double, _ y: Double) -> Int {
            b.add(SIMD3(Float(x), Float(y), z), .tailFin, Float(attach))
        }
        let center = v(attach - 0.01, c)
        let ring = [
            v(attach - 0.02, c + pd * 0.9),
            v(1 - 0.01 + extensionLength * 0.5, c + lobe * 0.72),
            v(tip, c + lobe),
            v(1.0, c),
            v(tip, c - lobe),
            v(1 - 0.01 + extensionLength * 0.5, c - lobe * 0.72),
            v(attach - 0.02, c - pd * 0.9),
        ]
        for i in 0..<(ring.count - 1) {
            b.tri(center, ring[i], ring[i + 1])
        }
    }

    static func addPectoral(_ b: inout MeshBuilder, profile: BodyProfile, widthRatio: Double) {
        let t = 0.22
        let s = profile.sample(t)
        let y = s.center - 0.3 * s.depth / 2
        let z = widthRatio * s.depth / 2 * 0.9
        let a = b.add(SIMD3(Float(t), Float(y), Float(z)), .pectoralFin, Float(t))
        let c = b.add(SIMD3(Float(t + 0.04), Float(y - 0.015), Float(z)), .pectoralFin, Float(t))
        let tip1 = b.add(SIMD3(Float(t + 0.13), Float(y - 0.035), Float(z + 0.04)), .pectoralFin, Float(t))
        let tip2 = b.add(SIMD3(Float(t + 0.1), Float(y - 0.065), Float(z + 0.03)), .pectoralFin, Float(t))
        b.tri(a, c, tip1)
        b.tri(c, tip2, tip1)
    }

    static func addPelvic(_ b: inout MeshBuilder, profile: BodyProfile, at t: Double) {
        let bottom = -profile.bottom(at: t)
        let z: Float = 0.012
        let a = b.add(SIMD3(Float(t), Float(bottom + 0.008), z), .pelvicFin, Float(t))
        let c = b.add(SIMD3(Float(t + 0.05), Float(bottom + 0.006), z), .pelvicFin, Float(t))
        let tip = b.add(SIMD3(Float(t + 0.1), Float(bottom - 0.045), z + 0.02), .pelvicFin, Float(t))
        let tip2 = b.add(SIMD3(Float(t + 0.06), Float(bottom - 0.05), z + 0.025), .pelvicFin, Float(t))
        b.tri(a, c, tip)
        b.tri(a, tip, tip2)
    }
}

/// Accumulates vertices and triangles for a template.
struct MeshBuilder {
    var positions: [SIMD3<Float>] = []
    var parts: [FishTemplate.Part] = []
    var stations: [Float] = []
    var triangles: [FishMesh.Triangle] = []

    mutating func add(_ p: SIMD3<Float>, _ part: FishTemplate.Part, _ station: Float) -> Int {
        positions.append(p)
        parts.append(part)
        stations.append(station)
        return positions.count - 1
    }

    mutating func tri(_ a: Int, _ b: Int, _ c: Int) {
        triangles.append(FishMesh.Triangle(a, b, c))
    }
}
