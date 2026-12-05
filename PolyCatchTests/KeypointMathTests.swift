import XCTest
import PolyCatchCore
import KeypointStage

final class KeypointMathTests: XCTestCase {
    private func assertClose(_ a: Point2, _ b: Point2, within tolerance: Double, _ message: String,
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertLessThan(a.distance(to: b), tolerance, "\(message): got \(a), expected \(b)", file: file, line: line)
    }

    func testFindsNoseAndForkHeadLeft() throws {
        let fish = SyntheticFish(width: 400, height: 240, nose: Point2(60, 120), length: 260, angle: 0)
        let kp = try XCTUnwrap(KeypointDetector.detect(in: fish.render().mask))
        assertClose(kp.nose, fish.nose, within: 0.03 * fish.length, "nose")
        assertClose(kp.tailFork, fish.fork, within: 0.04 * fish.length, "fork")
        XCTAssertLessThan(kp.dorsalTop.y, kp.bellyBottom.y, "back should be above belly")
        XCTAssertLessThan(kp.eye.x, fish.nose.x + 0.2 * fish.length, "eye sits up front")
        XCTAssertLessThan(kp.eye.y, fish.nose.y + 1, "eye sits above the centerline")
    }

    func testFindsNoseWhenFishFacesRight() throws {
        // Same fish, pointing the other way.
        let fish = SyntheticFish(width: 400, height: 240, nose: Point2(340, 120), length: 260, angle: .pi)
        let kp = try XCTUnwrap(KeypointDetector.detect(in: fish.render().mask))
        assertClose(kp.nose, fish.nose, within: 0.03 * fish.length, "nose")
        assertClose(kp.tailFork, fish.fork, within: 0.04 * fish.length, "fork")
    }

    func testTiltedFish() throws {
        let fish = SyntheticFish(width: 420, height: 360, nose: Point2(80, 90), length: 260, angle: 0.5)
        let kp = try XCTUnwrap(KeypointDetector.detect(in: fish.render().mask))
        assertClose(kp.nose, fish.nose, within: 0.03 * fish.length, "nose")
        assertClose(kp.tailFork, fish.fork, within: 0.04 * fish.length, "fork")
    }

    func testNormalizedCoordinatesRoundTrip() {
        let kp = FishKeypoints(nose: Point2(10, 50), tailFork: Point2(110, 50),
                               dorsalTop: Point2(50, 20), bellyBottom: Point2(50, 70), eye: Point2(18, 45))
        XCTAssertEqual(kp.forkLengthPixels, 100, accuracy: 1e-9)
        let n = kp.normalizedCoordinates(of: kp.dorsalTop)
        XCTAssertEqual(n.t, 0.4, accuracy: 1e-9)
        XCTAssertEqual(n.h, 0.3, accuracy: 1e-9, "back is positive height")
        let back = kp.imagePoint(t: n.t, h: n.h)
        XCTAssertEqual(back.x, 50, accuracy: 1e-9)
        XCTAssertEqual(back.y, 20, accuracy: 1e-9)
        XCTAssertEqual(kp.normalizedCoordinates(of: kp.bellyBottom).h, -0.2, accuracy: 1e-9)
    }

    func testProfileMatchesSyntheticBody() throws {
        let fish = SyntheticFish(width: 400, height: 240, nose: Point2(60, 120), length: 260, angle: 0)
        let mask = fish.render().mask
        let kp = FishKeypoints(nose: fish.nose, tailFork: fish.fork,
                               dorsalTop: fish.nose + Point2(0.45 * 260, -0.2 * 260),
                               bellyBottom: fish.nose + Point2(0.45 * 260, 0.2 * 260),
                               eye: fish.nose + Point2(20, -5))
        let profile = ProfileExtractor.profile(mask: mask, keypoints: kp)
        let expected = SyntheticFish.halfHeightRange(0.45)!.upper
        XCTAssertEqual(profile.top(at: 0.45), expected, accuracy: 0.02)
        XCTAssertEqual(profile.bottom(at: 0.45), expected, accuracy: 0.02)
        XCTAssertLessThan(profile.depth(at: 0.85), profile.depth(at: 0.45), "peduncle is thinner than the belly")
        XCTAssertLessThan(profile.top(at: 0), 0.02)
    }

    func testDraggedDorsalDotDeepensProfile() {
        let fish = SyntheticFish(width: 400, height: 240, nose: Point2(60, 120), length: 260, angle: 0)
        let mask = fish.render().mask
        var kp = FishKeypoints(nose: fish.nose, tailFork: fish.fork,
                               dorsalTop: fish.nose + Point2(0.45 * 260, -0.2 * 260),
                               bellyBottom: fish.nose + Point2(0.45 * 260, 0.2 * 260),
                               eye: fish.nose + Point2(20, -5))
        let before = ProfileExtractor.profile(mask: mask, keypoints: kp).top(at: 0.45)
        kp.dorsalTop = fish.nose + Point2(0.45 * 260, -0.26 * 260)
        let after = ProfileExtractor.profile(mask: mask, keypoints: kp).top(at: 0.45)
        XCTAssertGreaterThan(after, before * 1.15)
    }

    func testContourOfSquare() {
        var mask = BinaryMask(width: 12, height: 12)
        for y in 3..<9 { for x in 3..<9 { mask[x, y] = true } }
        let outline = ContourTracer.outline(of: mask)
        XCTAssertEqual(outline.count, 20, "6x6 square has 20 border pixels")
        XCTAssertEqual(Set(outline).count, outline.count, "no repeats")
        let simple = ContourTracer.simplify(outline, epsilon: 0.5)
        XCTAssertEqual(simple.count, 4, "a square simplifies to its corners")
    }
}
