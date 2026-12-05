import XCTest
import PolyCatchCore
import FittingStage
import ExportStage

final class TrophyLayoutTests: XCTestCase {
    func testFishSitsOnTopOfPedestal() {
        let template = ProceduralTemplates.make(.largemouthBass)
        let fish = TemplateFitter.fit(template, to: template.profile, totalLengthMeters: 0.45).mesh
        let layout = TrophyLayout.place(fish)
        let pedestalTop = layout.pedestal.boundingBox().max.y
        let fishBottom = fish.boundingBox().min.y + layout.fishOffset.y
        XCTAssertGreaterThanOrEqual(fishBottom, pedestalTop - 0.45 * 0.03, "fish should rest on the rod")
        XCTAssertEqual(layout.pedestal.boundingBox().min.y, 0, accuracy: 1e-6, "pedestal stands on the table")
        XCTAssertEqual(layout.pedestal.faceColors.count, layout.pedestal.triangleCount)

        // Centered over the pedestal.
        let box = fish.boundingBox()
        XCTAssertEqual((box.min.x + box.max.x) / 2 + layout.fishOffset.x, 0, accuracy: 1e-5)
    }

    func testPedestalFacesPointOutward() {
        var mesh = FishMesh(positions: [], triangles: [])
        TrophyLayout.appendPrism(&mesh, radius: 1, bottom: 0, top: 1, segments: 8, side: .white, cap: .black)
        for i in mesh.triangles.indices {
            let n = mesh.faceNormal(i)
            let c = mesh.centroid(i) - SIMD3<Float>(0, 0.5, 0)
            XCTAssertGreaterThan((n * c).sum(), 0, "face \(i) points inward")
        }
    }
}
