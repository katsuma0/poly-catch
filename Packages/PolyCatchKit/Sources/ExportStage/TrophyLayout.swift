import Foundation
import simd
import PolyCatchCore

/// Pure geometry for the trophy display: a chunky low poly pedestal and a
/// mounting rod, plus where the fish sits on top. No SceneKit, so it's testable.
public enum TrophyLayout {
    public struct Placement: Sendable {
        /// Add this to every fish vertex to mount it.
        public var fishOffset: SIMD3<Float>
        public var pedestal: FishMesh
        /// Height of the top of the fish above the table.
        public var totalHeight: Float
    }

    public static let woodDark = RGB(r: 0.30, g: 0.18, b: 0.10)
    public static let woodLight = RGB(r: 0.45, g: 0.28, b: 0.15)
    public static let brass = RGB(r: 0.85, g: 0.66, b: 0.25)

    public static func place(_ fish: FishMesh) -> Placement {
        let box = fish.boundingBox()
        let length = max(box.max.x - box.min.x, 0.05)
        let baseRadius = length * 0.24
        let baseHeight = length * 0.06
        let plateRadius = length * 0.19
        let plateHeight = length * 0.03
        let rodHeight = length * 0.09
        let rodRadius = length * 0.012

        var pedestal = FishMesh(positions: [], triangles: [])
        appendPrism(&pedestal, radius: baseRadius, bottom: 0, top: baseHeight, segments: 8, side: woodDark, cap: woodLight)
        appendPrism(&pedestal, radius: plateRadius, bottom: baseHeight, top: baseHeight + plateHeight,
                    segments: 8, side: woodLight, cap: woodDark)
        let rodBottom = baseHeight + plateHeight
        appendPrism(&pedestal, radius: rodRadius, bottom: rodBottom, top: rodBottom + rodHeight + length * 0.02,
                    segments: 6, side: brass, cap: brass)

        let center = (box.min + box.max) / 2
        // Rest the belly on the rod, centered over the pedestal.
        let offset = SIMD3<Float>(-center.x, rodBottom + rodHeight - box.min.y, -center.z)
        return Placement(fishOffset: offset, pedestal: pedestal, totalHeight: rodBottom + rodHeight + (box.max.y - box.min.y))
    }

    /// Flat shaded n-gon prism around the y axis.
    public static func appendPrism(_ mesh: inout FishMesh, radius: Float, bottom: Float, top: Float,
                                   segments: Int, side: RGB, cap: RGB) {
        let start = mesh.positions.count
        for i in 0..<segments {
            let a = Float(i) / Float(segments) * 2 * .pi + .pi / Float(segments)
            let x = cos(a) * radius, z = sin(a) * radius
            mesh.positions.append(SIMD3(x, bottom, z))
            mesh.positions.append(SIMD3(x, top, z))
        }
        let topCenter = mesh.positions.count
        mesh.positions.append(SIMD3(0, top, 0))
        let bottomCenter = mesh.positions.count
        mesh.positions.append(SIMD3(0, bottom, 0))
        for i in 0..<segments {
            let j = (i + 1) % segments
            let b0 = start + 2 * i, t0 = b0 + 1
            let b1 = start + 2 * j, t1 = b1 + 1
            // Side quad, counter clockwise seen from outside.
            mesh.triangles.append(.init(b0, t1, b1))
            mesh.triangles.append(.init(b0, t0, t1))
            mesh.faceColors.append(side)
            mesh.faceColors.append(side)
            mesh.triangles.append(.init(topCenter, t1, t0))
            mesh.faceColors.append(cap)
            mesh.triangles.append(.init(bottomCenter, b0, b1))
            mesh.faceColors.append(side)
        }
    }
}
