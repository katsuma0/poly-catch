import XCTest
import simd
import PolyCatchCore
import FittingStage

final class TemplateDeformationTests: XCTestCase {
    private func flatProfile(top: Double, bottom: Double) -> BodyProfile {
        BodyProfile(stations: stride(from: 0.0, through: 1.0, by: 0.05).map {
            .init(t: $0, top: $0 == 0 ? 0 : top, bottom: $0 == 0 ? 0 : bottom)
        })
    }

    func testEveryTemplateIsLowPolyInBudget() {
        for species in Species.allCases {
            let template = ProceduralTemplates.make(species)
            XCTAssertTrue((300...800).contains(template.fullTriangleCount),
                          "\(species) has \(template.fullTriangleCount) triangles")
            XCTAssertTrue(template.positions.allSatisfy { $0.z >= 0 }, "\(species) template should be one sided")
            XCTAssertTrue(FishTemplate.Part.allCases.filter { $0 != .adiposeFin }.allSatisfy { template.parts.contains($0) },
                          "\(species) should have fins modeled in")
        }
    }

    func testFitScalesToMeasuredLength() {
        for species in Species.allCases {
            let template = ProceduralTemplates.make(species)
            let output = TemplateFitter.fit(template, to: template.profile, totalLengthMeters: 0.5)
            let box = output.mesh.boundingBox()
            XCTAssertEqual(Double(box.max.x - box.min.x), 0.5, accuracy: 0.005, "\(species) total length")
            XCTAssertEqual(output.forkLengthMeters, 0.5 / species.totalToForkRatio, accuracy: 1e-9)
        }
    }

    func testBodyMatchesTargetDepthAlongSpine() {
        let template = ProceduralTemplates.make(.largemouthBass)
        let target = flatProfile(top: 0.2, bottom: 0.1)
        let half = TemplateFitter.deformHalf(template, to: target)
        // Body vertices around the middle should top out at the target outline.
        var maxY = -Float.infinity, minY = Float.infinity
        for (i, p) in half.positions.enumerated() where template.parts[i] == .body && abs(p.x - 0.51) < 0.001 {
            maxY = max(maxY, p.y)
            minY = min(minY, p.y)
        }
        XCTAssertEqual(Double(maxY), 0.2, accuracy: 1e-4)
        XCTAssertEqual(Double(minY), -0.1, accuracy: 1e-4)
    }

    func testDeeperFishGetsDeeperModel() {
        let template = ProceduralTemplates.make(.walleye)
        let skinny = TemplateFitter.fit(template, to: flatProfile(top: 0.08, bottom: 0.06), totalLengthMeters: 0.5).mesh
        let chunky = TemplateFitter.fit(template, to: flatProfile(top: 0.16, bottom: 0.12), totalLengthMeters: 0.5).mesh
        let skinnyDepth = skinny.boundingBox().max.y - skinny.boundingBox().min.y
        let chunkyDepth = chunky.boundingBox().max.y - chunky.boundingBox().min.y
        XCTAssertGreaterThan(chunkyDepth, skinnyDepth * 1.4)
    }

    func testDorsalFinRidesOnTheBack() {
        let template = ProceduralTemplates.make(.rainbowTrout)
        let target = flatProfile(top: 0.25, bottom: 0.1)
        let half = TemplateFitter.deformHalf(template, to: target)
        for (i, p) in half.positions.enumerated() where template.parts[i] == .dorsalFin {
            XCTAssertGreaterThan(Double(p.y), 0.2, "dorsal fin vertex should sit on the raised back")
        }
    }

    func testMirrorDoublesAndIsSymmetric() {
        let template = ProceduralTemplates.make(.northernPike)
        let half = TemplateFitter.deformHalf(template, to: template.profile)
        let full = MeshMirror.mirrored(half)
        XCTAssertEqual(full.triangleCount, half.triangleCount * 2)
        let box = full.boundingBox()
        XCTAssertEqual(box.min.z, -box.max.z, accuracy: 1e-6)
        // Spine vertices are shared, not duplicated.
        let onPlane = half.positions.filter { abs($0.z) <= 1e-5 }.count
        XCTAssertEqual(full.positions.count, half.positions.count * 2 - onPlane)
    }

    func testFacesPointOutward() {
        let template = ProceduralTemplates.make(.largemouthBass)
        let mesh = TemplateFitter.fit(template, to: template.profile, totalLengthMeters: 1).mesh
        var outward = 0
        var bodyFaces = 0
        for i in mesh.triangles.indices {
            let c = mesh.centroid(i)
            guard c.x > 0.1, c.x < 0.8 else { continue }
            bodyFaces += 1
            let t = Double(c.x) / (1 / template.species.totalToForkRatio)
            let ref = SIMD3<Float>(c.x, Float(template.profile.center(at: t) / template.species.totalToForkRatio), 0)
            if simd_dot(mesh.faceNormal(i), c - ref) >= 0 { outward += 1 }
        }
        XCTAssertGreaterThan(bodyFaces, 100)
        XCTAssertEqual(outward, bodyFaces)
    }

    func testOBJTemplateDropIn() throws {
        let obj = """
        o body
        v 0 0 0
        v 0.5 0.1 0
        v 0.5 -0.1 0
        v 0.5 0 0.05
        v 1 0 0
        f 1 2 4
        f 1 4 3
        f 2 5 4
        f 4 5 3
        o tail
        v 1.05 0.08 0.004
        v 1.05 -0.08 0.004
        f 5 6 7
        """
        let template = try TemplateLoader.parseOBJ(obj, species: .walleye)
        XCTAssertEqual(template.triangles.count, 5)
        XCTAssertEqual(template.parts[5], .tailFin)
        XCTAssertEqual(template.tailExtension, 0.05, accuracy: 1e-6)
        XCTAssertEqual(template.profile.top(at: 0.5), 0.1, accuracy: 1e-6)
        let output = TemplateFitter.fit(template, to: template.profile, totalLengthMeters: 1.05)
        XCTAssertEqual(output.forkLengthMeters, 1.0, accuracy: 1e-6)
    }

    func testLibraryFallsBackToProcedural() {
        let library = TemplateLibrary(bundle: nil)
        let template = library.template(for: .walleye)
        XCTAssertEqual(template.species, .walleye)
        XCTAssertGreaterThan(template.triangles.count, 150)
    }
}
