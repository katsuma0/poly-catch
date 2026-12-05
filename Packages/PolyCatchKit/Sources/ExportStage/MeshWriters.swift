import Foundation
import simd
import PolyCatchCore

/// Binary STL for 3D printing. STL has no color, and printers expect
/// millimeters, so the default scale converts from meters.
public enum STLWriter {
    public static func binary(_ mesh: FishMesh, scale: Float = 1000, header: String = "Poly Catch trophy") -> Data {
        var data = Data(capacity: 84 + mesh.triangleCount * 50)
        var headerBytes = Array(header.utf8.prefix(80))
        headerBytes += [UInt8](repeating: 0, count: 80 - headerBytes.count)
        data.append(contentsOf: headerBytes)
        append(UInt32(mesh.triangleCount), to: &data)
        for i in mesh.triangles.indices {
            let tri = mesh.triangles[i]
            let n = mesh.faceNormal(i)
            for v in [n, mesh.positions[tri.a] * scale, mesh.positions[tri.b] * scale, mesh.positions[tri.c] * scale] {
                append(v.x, to: &data)
                append(v.y, to: &data)
                append(v.z, to: &data)
            }
            append(UInt16(0), to: &data)
        }
        return data
    }

    /// Trophy with pedestal merged into one printable mesh.
    public static func trophy(_ fish: FishMesh) -> FishMesh {
        let layout = TrophyLayout.place(fish)
        var merged = layout.pedestal
        let base = merged.positions.count
        merged.positions += fish.positions.map { $0 + layout.fishOffset }
        merged.triangles += fish.triangles.map { .init($0.a + base, $0.b + base, $0.c + base) }
        merged.faceColors = []
        return merged
    }

    private static func append(_ value: UInt32, to data: inout Data) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }

    private static func append(_ value: UInt16, to data: inout Data) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }

    private static func append(_ value: Float, to data: inout Data) {
        var v = value.bitPattern.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }
}

/// Plain OBJ with per face colors in a companion MTL. Handy for Blender.
public enum OBJWriter {
    public static func write(_ mesh: FishMesh, name: String = "trophy") -> (obj: String, mtl: String) {
        var obj = "# Poly Catch\nmtllib \(name).mtl\no \(name)\n"
        for p in mesh.positions {
            obj += String(format: "v %.5f %.5f %.5f\n", p.x, p.y, p.z)
        }
        var palette: [RGB] = []
        var mtl = "# Poly Catch\n"
        var current = -1
        for (i, tri) in mesh.triangles.enumerated() {
            let color = i < mesh.faceColors.count ? mesh.faceColors[i] : RGB(r: 0.6, g: 0.6, b: 0.6)
            let index: Int
            if let found = palette.firstIndex(of: color) {
                index = found
            } else {
                palette.append(color)
                index = palette.count - 1
                mtl += String(format: "newmtl c%d\nKd %.4f %.4f %.4f\n\n", index, color.r, color.g, color.b)
            }
            if index != current {
                obj += "usemtl c\(index)\n"
                current = index
            }
            obj += "f \(tri.a + 1) \(tri.b + 1) \(tri.c + 1)\n"
        }
        return (obj, mtl)
    }
}
