import Foundation
import PolyCatchCore

/// A low poly fish, one side only (z >= 0). The fitter bends it and mirrors it.
///
/// Template space: x runs from the nose (0) to the tail fork (1), with the tail
/// lobes reaching past 1. y is up, z points out of the fish's side. Units are
/// fractions of fork length.
public struct FishTemplate: Sendable {
    public enum Part: String, Codable, Sendable, CaseIterable {
        case body, dorsalFin, adiposeFin, analFin, tailFin, pectoralFin, pelvicFin

        /// Matches a group or object name from a modeling tool.
        public init(groupName: String) {
            let n = groupName.lowercased()
            if n.contains("adipose") { self = .adiposeFin }
            else if n.contains("dorsal") { self = .dorsalFin }
            else if n.contains("anal") { self = .analFin }
            else if n.contains("tail") || n.contains("caudal") { self = .tailFin }
            else if n.contains("pectoral") { self = .pectoralFin }
            else if n.contains("pelvic") || n.contains("ventral") { self = .pelvicFin }
            else { self = .body }
        }
    }

    public var species: Species
    public var positions: [SIMD3<Float>]
    public var triangles: [FishMesh.Triangle]
    /// One per vertex.
    public var parts: [Part]
    /// One per vertex: the body station (0...1) this vertex rides on.
    public var stations: [Float]
    /// The template's own body outline.
    public var profile: BodyProfile
    /// How far the tail tips reach past the fork, as a fraction of fork length.
    public var tailExtension: Double
    /// Where on the spine the tail fin hangs off the body.
    public var tailAttachStation: Double

    public init(species: Species, positions: [SIMD3<Float>], triangles: [FishMesh.Triangle], parts: [Part],
                stations: [Float], profile: BodyProfile, tailExtension: Double, tailAttachStation: Double = 0.94) {
        precondition(positions.count == parts.count && positions.count == stations.count, "Per vertex arrays must match")
        self.species = species
        self.positions = positions
        self.triangles = triangles
        self.parts = parts
        self.stations = stations
        self.profile = profile
        self.tailExtension = tailExtension
        self.tailAttachStation = tailAttachStation
    }

    /// Triangles after mirroring to a full fish.
    public var fullTriangleCount: Int { triangles.count * 2 }
}
