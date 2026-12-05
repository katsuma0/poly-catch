import XCTest
import PolyCatchCore
import MaskingStage

final class MaskingTests: XCTestCase {
    /// 20 x 10 map: label 1 on the left (fish), label 2 on the right (hand).
    private func twoRegionMap() -> LabelMap {
        var labels = [UInt8](repeating: 0, count: 200)
        for y in 2..<8 {
            for x in 1..<12 { labels[y * 20 + x] = 1 }
            for x in 12..<18 { labels[y * 20 + x] = 2 }
        }
        return LabelMap(width: 20, height: 10, labels: labels)
    }

    func testTapTogglesRegionAndUndo() throws {
        let regions = MaskRegions(labels: twoRegionMap(), handPolygons: [])
        var selection = MaskSelection()
        XCTAssertEqual(MaskComposer.compose(regions, selection: selection).count, 17 * 6)

        let hand = try XCTUnwrap(MaskComposer.region(at: Point2(15, 5), in: regions))
        XCTAssertEqual(hand, .instance(2))
        selection.toggle(hand)
        XCTAssertEqual(MaskComposer.compose(regions, selection: selection).count, 11 * 6)

        selection.toggle(hand)
        XCTAssertEqual(MaskComposer.compose(regions, selection: selection).count, 17 * 6)
    }

    func testTapOnBackgroundDoesNothing() {
        let regions = MaskRegions(labels: twoRegionMap(), handPolygons: [])
        XCTAssertNil(MaskComposer.region(at: Point2(0, 0), in: regions))
    }

    func testHandPolygonCarvesOutOfMergedInstance() {
        // One instance covering fish and hand, hand polygon over the right side.
        var map = twoRegionMap()
        map.labels = map.labels.map { $0 == 0 ? 0 : 1 }
        let polygon = [Point2(12, 0), Point2(20, 0), Point2(20, 10), Point2(12, 10)]
        let regions = MaskRegions(labels: map, handPolygons: [polygon])
        let suggested = MaskComposer.suggestedSelection(for: regions, image: nil)
        XCTAssertTrue(suggested.isExcluded(.hand(0)))
        XCTAssertFalse(suggested.isExcluded(.instance(1)))
        let mask = MaskComposer.compose(regions, selection: suggested)
        XCTAssertEqual(mask.count, 11 * 6)
        XCTAssertFalse(mask[15, 5])

        // The hand polygon is smaller than the instance, so a tap there picks the hand.
        XCTAssertEqual(MaskComposer.region(at: Point2(15, 5), in: regions), .hand(0))
    }

    func testSuggestionNeverWipesEverything() {
        let map = twoRegionMap()
        let polygon = [Point2(0, 0), Point2(20, 0), Point2(20, 10), Point2(0, 10)]
        let regions = MaskRegions(labels: map, handPolygons: [polygon])
        let suggested = MaskComposer.suggestedSelection(for: regions, image: nil)
        XCTAssertFalse(MaskComposer.compose(regions, selection: suggested).isEmpty)
    }

    func testLargestComponentDropsSpecks() {
        var mask = BinaryMask(width: 10, height: 10)
        for y in 0..<5 { for x in 0..<5 { mask[x, y] = true } }
        mask[9, 9] = true
        let cleaned = mask.largestComponent()
        XCTAssertEqual(cleaned.count, 25)
        XCTAssertFalse(cleaned[9, 9])
    }

    func testFillingHolesClosesTheEye() {
        var mask = BinaryMask(width: 9, height: 9)
        for y in 1..<8 { for x in 1..<8 { mask[x, y] = true } }
        mask[4, 4] = false
        XCTAssertTrue(mask.fillingHoles()[4, 4])
        XCTAssertFalse(mask.fillingHoles()[0, 0])
    }

    func testFallbackSegmenterSplitsHandFromFish() {
        let fish = SyntheticFish(width: 240, height: 140, nose: Point2(30, 70), length: 160, angle: 0, withHand: true)
        let (image, truth) = fish.render()
        let result = MaskingPipeline.prepare(working: image)
        XCTAssertGreaterThanOrEqual(result.regions.labels.instanceLabels.count, 2)

        let mask = result.initialMask
        // The suggestion should hide the skin colored hand.
        let handCenter = fish.nose + fish.axis * (fish.length * 0.35) - fish.up * (fish.length * 0.2)
        XCTAssertFalse(mask[Int(handCenter.x), Int(handCenter.y)], "hand should be excluded by default")

        // Most of the true fish should survive.
        var hit = 0, total = 0
        for i in 0..<truth.bits.count where truth.bits[i] {
            total += 1
            if mask.bits[i] { hit += 1 }
        }
        XCTAssertGreaterThan(Double(hit) / Double(total), 0.8)
    }

    func testHandPolygonPadsJoints() throws {
        let joints = [Point2(10, 10), Point2(20, 10), Point2(20, 20), Point2(10, 20), Point2(15, 15)]
        let hull = Polygon2.convexHull(joints)
        XCTAssertEqual(hull.count, 4)
        let padded = Polygon2.expanded(hull, scale: 1.25, padding: 2)
        XCTAssertGreaterThan(Polygon2.area(padded), Polygon2.area(hull))
        XCTAssertTrue(Polygon2.contains(padded, Point2(9, 9)))
    }
}
