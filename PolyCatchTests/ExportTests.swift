import XCTest
import PolyCatchCore
import FittingStage
import ExportStage

final class ExportTests: XCTestCase {
    private func fish() -> FishMesh {
        let template = ProceduralTemplates.make(.walleye)
        return TemplateFitter.fit(template, to: template.profile, totalLengthMeters: 0.5).mesh
    }

    func testBinarySTLLayout() {
        let mesh = fish()
        let data = STLWriter.binary(mesh)
        XCTAssertEqual(data.count, 84 + 50 * mesh.triangleCount)
        let count = data.subdata(in: 80..<84).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
        XCTAssertEqual(Int(UInt32(littleEndian: count)), mesh.triangleCount)
    }

    func testSTLIsInMillimeters() {
        let mesh = FishMesh(positions: [SIMD3(0, 0, 0), SIMD3(0.1, 0, 0), SIMD3(0, 0.1, 0)], triangles: [.init(0, 1, 2)])
        let data = STLWriter.binary(mesh)
        // First vertex x of the second vertex sits after header, count, normal, first vertex.
        let offset = 84 + 12 + 12
        let bits = data.subdata(in: offset..<(offset + 4)).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
        XCTAssertEqual(Float(bitPattern: UInt32(littleEndian: bits)), 100, accuracy: 1e-3)
    }

    func testTrophySTLIncludesPedestal() {
        let mesh = fish()
        let merged = STLWriter.trophy(mesh)
        XCTAssertGreaterThan(merged.triangleCount, mesh.triangleCount)
        XCTAssertEqual(merged.boundingBox().min.y, 0, accuracy: 1e-5)
    }

    func testOBJHasEveryFace() {
        var mesh = fish()
        mesh.faceColors = mesh.triangles.indices.map { $0 % 2 == 0 ? RGB.white : RGB.black }
        let out = OBJWriter.write(mesh)
        XCTAssertEqual(out.obj.components(separatedBy: "\nf ").count - 1, mesh.triangleCount)
        XCTAssertEqual(out.mtl.components(separatedBy: "newmtl").count - 1, 2)
    }
}
