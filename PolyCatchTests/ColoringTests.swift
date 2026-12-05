import XCTest
import PolyCatchCore
import KeypointStage
import FittingStage
import ColoringStage
import TrophyPipeline

final class ColoringTests: XCTestCase {
    private let fish = SyntheticFish(width: 400, height: 240, nose: Point2(60, 120), length: 260, angle: 0)

    private var keypoints: FishKeypoints {
        FishKeypoints(nose: fish.nose, tailFork: fish.fork,
                      dorsalTop: fish.nose + Point2(0.45 * 260, -0.2 * 260),
                      bellyBottom: fish.nose + Point2(0.45 * 260, 0.2 * 260),
                      eye: fish.nose + Point2(20, -6))
    }

    func testEveryFaceGetsOneColorFromThePhoto() {
        let (image, mask) = fish.render()
        let build = TrophyBuilder.build(TrophyInput(image: image, mask: mask, keypoints: keypoints,
                                                    species: .largemouthBass, totalLengthMeters: 0.45,
                                                    style: .natural))
        XCTAssertEqual(build.mesh.faceColors.count, build.mesh.triangleCount)
        XCTAssertLessThanOrEqual(PaletteQuantizer.distinctCount(build.mesh.faceColors), 25, "palette plus the eye")

        // Upper side faces should be green like the back, lower ones pale like the belly.
        var backGreen = 0, backTotal = 0, bellyPale = 0, bellyTotal = 0
        let fork = Float(build.forkLengthMeters)
        for i in build.mesh.triangles.indices {
            let c = build.mesh.centroid(i)
            let t = c.x / fork
            guard t > 0.25, t < 0.7 else { continue }
            let color = build.mesh.faceColors[i]
            if c.y > 0.06 * fork {
                backTotal += 1
                if color.g > color.r && color.g > color.b { backGreen += 1 }
            } else if c.y < -0.06 * fork {
                bellyTotal += 1
                if color.luminance > 0.6 { bellyPale += 1 }
            }
        }
        XCTAssertGreaterThan(backTotal, 10)
        XCTAssertGreaterThan(bellyTotal, 10)
        XCTAssertGreaterThan(Double(backGreen) / Double(backTotal), 0.8)
        XCTAssertGreaterThan(Double(bellyPale) / Double(bellyTotal), 0.8)
    }

    func testBothSidesMatch() {
        let (image, mask) = fish.render()
        let build = TrophyBuilder.build(TrophyInput(image: image, mask: mask, keypoints: keypoints,
                                                    species: .walleye, totalLengthMeters: 0.5))
        let mesh = build.mesh
        // Index faces by their centroid with z folded, then compare sides.
        var bySpot: [String: [RGB]] = [:]
        for i in mesh.triangles.indices {
            let c = mesh.centroid(i)
            guard abs(c.z) > 1e-4 else { continue }
            let key = String(format: "%.4f,%.4f,%.4f", c.x, c.y, abs(c.z))
            bySpot[key, default: []].append(mesh.faceColors[i])
        }
        let pairs = bySpot.values.filter { $0.count == 2 }
        XCTAssertGreaterThan(pairs.count, 100)
        XCTAssertTrue(pairs.allSatisfy { $0[0] == $0[1] })
    }

    func testQuantizerCapsPalette() {
        var colors: [RGB] = []
        for i in 0..<500 {
            let f = Double(i) / 500
            colors.append(RGB(r: f, g: 1 - f, b: (f * 7).truncatingRemainder(dividingBy: 1)))
        }
        let q = PaletteQuantizer.quantize(colors, maxColors: 12)
        XCTAssertEqual(q.count, colors.count)
        XCTAssertLessThanOrEqual(PaletteQuantizer.distinctCount(q), 12)
    }

    func testFacesOutsideTheMaskBorrowNearbyColor() {
        // A mask that only covers the left half still colors the whole fish.
        let (image, fullMask) = fish.render()
        var mask = fullMask
        for y in 0..<mask.height { for x in 200..<mask.width { mask[x, y] = false } }
        let template = ProceduralTemplates.make(.rainbowTrout)
        let fit = TemplateFitter.fit(template, to: template.profile, totalLengthMeters: 0.4)
        let colored = FaceColorSampler.colorize(fit.mesh, forkLengthMeters: fit.forkLengthMeters, image: image,
                                                mask: mask, keypoints: keypoints, fallback: .white)
        XCTAssertEqual(colored.faceColors.count, colored.triangleCount)
        XCTAssertFalse(colored.faceColors.contains(SyntheticFish.background))
    }
}
