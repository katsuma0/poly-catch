import Foundation
import PolyCatchCore
#if canImport(ModelIO)
import ModelIO
#endif

/// Turns a modeled half fish into a template.
///
/// Conventions for drop-in models (Blender: +X forward export is easiest):
/// - Nose at x = 0, tail fork at x = 1, tail tips past 1. y up.
/// - One side only, z >= 0. Median fins sit just off z = 0.
/// - Name objects or groups by part: body, dorsal, adipose, anal, tail (or caudal),
///   pectoral, pelvic. Anything else counts as body.
/// - 150 to 400 triangles on the half (300 to 800 once mirrored).
public enum TemplateLoader {
    public enum LoadError: Error {
        case empty
        case unreadable
    }

    /// Builds a template from raw triangles, each tagged with its group name.
    public static func template(species: Species, positions: [SIMD3<Float>],
                                faces: [(FishMesh.Triangle, String)]) throws -> FishTemplate {
        // Keep the +z half if someone exported a whole fish.
        let kept = faces.filter { face in
            [face.0.a, face.0.b, face.0.c].allSatisfy { positions[$0].z > -1e-4 }
        }
        guard !kept.isEmpty else { throw LoadError.empty }

        var parts = [FishTemplate.Part](repeating: .body, count: positions.count)
        var assigned = [Bool](repeating: false, count: positions.count)
        for (tri, name) in kept {
            let part = FishTemplate.Part(groupName: name)
            for idx in [tri.a, tri.b, tri.c] where !assigned[idx] {
                parts[idx] = part
                assigned[idx] = true
            }
        }

        // Outline from the body vertices.
        let bins = 24
        var tops = [Double](repeating: -.infinity, count: bins + 1)
        var bottoms = [Double](repeating: -.infinity, count: bins + 1)
        var maxX = 1.0
        for (i, p) in positions.enumerated() where assigned[i] {
            maxX = max(maxX, Double(p.x))
            guard parts[i] == .body, p.x >= 0, p.x <= 1 else { continue }
            let b = Int((Double(p.x) * Double(bins)).rounded())
            tops[b] = max(tops[b], Double(p.y))
            bottoms[b] = max(bottoms[b], -Double(p.y))
        }
        var stationsOut: [BodyProfile.Station] = []
        for b in 0...bins where tops[b].isFinite && bottoms[b].isFinite {
            stationsOut.append(.init(t: Double(b) / Double(bins), top: tops[b], bottom: bottoms[b]))
        }
        guard stationsOut.count >= 2 else { throw LoadError.empty }
        let profile = BodyProfile(stations: stationsOut)
        let bodyEnd = min(0.94, stationsOut.last?.t ?? 0.94)

        var stations = [Float](repeating: 0, count: positions.count)
        for i in positions.indices {
            stations[i] = parts[i] == .tailFin ? Float(bodyEnd) : min(max(positions[i].x, 0), 1)
        }
        return FishTemplate(species: species, positions: positions, triangles: kept.map { $0.0 }, parts: parts,
                            stations: stations, profile: profile, tailExtension: maxX - 1,
                            tailAttachStation: bodyEnd)
    }

    /// Minimal OBJ reader: v, f (any polygon, fan triangulated), o and g names.
    public static func parseOBJ(_ text: String, species: Species) throws -> FishTemplate {
        var positions: [SIMD3<Float>] = []
        var faces: [(FishMesh.Triangle, String)] = []
        var group = "body"
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let parts = rawLine.split(separator: " ", omittingEmptySubsequences: true)
            guard let head = parts.first else { continue }
            switch head {
            case "v":
                guard parts.count >= 4, let x = Float(parts[1]), let y = Float(parts[2]), let z = Float(parts[3]) else {
                    throw LoadError.unreadable
                }
                positions.append(SIMD3(x, y, z))
            case "o", "g":
                group = parts.dropFirst().joined(separator: " ")
            case "f":
                var idx: [Int] = []
                for token in parts.dropFirst() {
                    guard let first = token.split(separator: "/", omittingEmptySubsequences: false).first,
                          let n = Int(first) else { throw LoadError.unreadable }
                    let resolved = n > 0 ? n - 1 : positions.count + n
                    guard resolved >= 0 && resolved < positions.count else { throw LoadError.unreadable }
                    idx.append(resolved)
                }
                guard idx.count >= 3 else { continue }
                for k in 1..<(idx.count - 1) {
                    faces.append((FishMesh.Triangle(idx[0], idx[k], idx[k + 1]), group))
                }
            default:
                continue
            }
        }
        return try template(species: species, positions: positions, faces: faces)
    }

    #if canImport(ModelIO)
    /// Reads USDZ (or anything Model I/O opens). Submesh or mesh names pick the part.
    public static func loadModel(at url: URL, species: Species) throws -> FishTemplate {
        let asset = MDLAsset(url: url)
        guard let meshes = asset.childObjects(of: MDLMesh.self) as? [MDLMesh], !meshes.isEmpty else {
            throw LoadError.empty
        }
        var positions: [SIMD3<Float>] = []
        var faces: [(FishMesh.Triangle, String)] = []
        for mesh in meshes {
            guard let attr = mesh.vertexAttributeData(forAttributeNamed: MDLVertexAttributePosition, as: .float3) else {
                continue
            }
            let base = positions.count
            for v in 0..<mesh.vertexCount {
                let ptr = attr.dataStart.advanced(by: v * attr.stride).assumingMemoryBound(to: Float.self)
                positions.append(SIMD3(ptr[0], ptr[1], ptr[2]))
            }
            let submeshes = (mesh.submeshes as? [MDLSubmesh]) ?? []
            for sub in submeshes where sub.geometryType == .triangles {
                let name = sub.name.isEmpty ? mesh.name : sub.name
                let map = sub.indexBuffer.map()
                var idx: [Int] = []
                for k in 0..<sub.indexCount {
                    switch sub.indexType {
                    case .uInt8: idx.append(Int(map.bytes.load(fromByteOffset: k, as: UInt8.self)))
                    case .uInt16: idx.append(Int(map.bytes.load(fromByteOffset: k * 2, as: UInt16.self)))
                    default: idx.append(Int(map.bytes.load(fromByteOffset: k * 4, as: UInt32.self)))
                    }
                }
                var k = 0
                while k + 2 < idx.count {
                    faces.append((FishMesh.Triangle(base + idx[k], base + idx[k + 1], base + idx[k + 2]), name))
                    k += 3
                }
            }
        }
        return try template(species: species, positions: positions, faces: faces)
    }
    #endif
}

/// Picks the template for a species: a bundled model if you've dropped one in,
/// otherwise the procedural placeholder.
///
/// To swap in a real model, add `template_<species rawValue>.obj` or `.usdz`
/// to the app target, for example `template_largemouthBass.usdz`.
public final class TemplateLibrary: @unchecked Sendable {
    public static let shared = TemplateLibrary()

    private let bundle: Bundle?
    private var cache: [Species: FishTemplate] = [:]
    private let lock = NSLock()

    public init(bundle: Bundle? = .main) {
        self.bundle = bundle
    }

    public func template(for species: Species) -> FishTemplate {
        lock.lock()
        defer { lock.unlock() }
        if let hit = cache[species] { return hit }
        let made = bundled(species) ?? ProceduralTemplates.make(species)
        cache[species] = made
        return made
    }

    private func bundled(_ species: Species) -> FishTemplate? {
        guard let bundle else { return nil }
        let name = "template_\(species.rawValue)"
        if let url = bundle.url(forResource: name, withExtension: "obj"),
           let text = try? String(contentsOf: url, encoding: .utf8),
           let t = try? TemplateLoader.parseOBJ(text, species: species) {
            return t
        }
        #if canImport(ModelIO)
        if let url = bundle.url(forResource: name, withExtension: "usdz"),
           let t = try? TemplateLoader.loadModel(at: url, species: species) {
            return t
        }
        #endif
        return nil
    }
}
