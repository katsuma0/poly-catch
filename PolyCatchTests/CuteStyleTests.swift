import XCTest
import simd
import PolyCatchCore
import ColoringStage
import TrophyPipeline

final class CuteStyleTests: XCTestCase {
    private let fish = SyntheticFish(width: 400, height: 240, nose: Point2(60, 120), length: 260, angle: 0)

    private var keypoints: FishKeypoints {
        FishKeypoints(nose: fish.nose, tailFork: fish.fork,
                      dorsalTop: fish.nose + Point2(0.45 * 260, -0.2 * 260),
                      bellyBottom: fish.nose + Point2(0.45 * 260, 0.2 * 260),
                      eye: fish.nose + Point2(20, -6))
    }

    private func build(_ style: TrophyStyle) -> TrophyBuild {
        let (image, mask) = fish.render()
        return TrophyBuilder.build(TrophyInput(image: image, mask: mask, keypoints: keypoints,
                                               species: .largemouthBass, totalLengthMeters: 0.45, style: style))
    }

    func testCuteAddsEyesOnBothSides() {
        let natural = build(.natural).mesh
        let cute = build(.cute).mesh
        XCTAssertGreaterThan(cute.triangleCount, natural.triangleCount)
        XCTAssertEqual(cute.faceColors.count, cute.triangleCount)

        let pupils = cute.triangles.indices.filter { cute.faceColors[$0] == CuteStyler.pupil }
        let left = pupils.filter { cute.centroid($0).z > 0 }.count
        let right = pupils.filter { cute.centroid($0).z < 0 }.count
        XCTAssertGreaterThan(left, 0)
        XCTAssertEqual(left, right)
    }

    func testEyesSitNearTheEyeDotAndStickOut() {
        let b = build(.cute)
        let fork = Float(b.forkLengthMeters)
        let n = keypoints.normalizedCoordinates(of: keypoints.eye)
        let pupils = b.mesh.triangles.indices.filter { b.mesh.faceColors[$0] == CuteStyler.pupil }
        let maxBodyZ = b.mesh.triangles.indices
            .filter { b.mesh.faceColors[$0] != CuteStyler.pupil && b.mesh.faceColors[$0] != CuteStyler.eyeWhite }
            .map { b.mesh.centroid($0).z }.max() ?? 0
        for i in pupils where b.mesh.centroid(i).z > 0 {
            let c = b.mesh.centroid(i)
            XCTAssertEqual(c.x / fork, Float(n.t), accuracy: 0.08)
            XCTAssertEqual(c.y / fork, Float(n.h), accuracy: 0.08)
        }
        let pupilZ = pupils.map { b.mesh.centroid($0).z }.max() ?? 0
        XCTAssertGreaterThan(pupilZ, maxBodyZ * 0.5, "eyes should pop off the body")
    }

    func testCuteIsChubbierAndBrighter() {
        let natural = build(.natural).mesh
        let cute = build(.cute).mesh
        let naturalWidth = natural.boundingBox().max.z
        let cuteBody = cute.positions.prefix(natural.positions.count)
        XCTAssertGreaterThan(cuteBody.map(\.z).max() ?? 0, naturalWidth * 1.1)

        func meanLuma(_ m: FishMesh, count: Int) -> Double {
            m.faceColors.prefix(count).reduce(0) { $0 + $1.luminance } / Double(count)
        }
        XCTAssertGreaterThan(meanLuma(cute, count: natural.triangleCount), meanLuma(natural, count: natural.triangleCount))
    }

    func testEllipsoidFacesPointOut() {
        let center = SIMD3<Float>(1, 2, 3)
        let e = CuteStyler.ellipsoidForTesting(center: center, radii: SIMD3(1, 1, 0.5))
        for tri in e.triangles {
            let p0 = e.positions[tri.a], p1 = e.positions[tri.b], p2 = e.positions[tri.c]
            let normal = simd_cross(p1 - p0, p2 - p0)
            XCTAssertGreaterThan(simd_dot(normal, (p0 + p1 + p2) / 3 - center), 0)
        }
    }
}
