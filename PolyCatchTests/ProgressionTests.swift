import XCTest
import PolyCatchCore

final class ProgressionTests: XCTestCase {
    private func inches(_ i: Double) -> Double { UnitMath.meters(fromInches: i) }
    private let day = Date(timeIntervalSince1970: 1_800_000_000)

    func testRarityTiers() {
        XCTAssertEqual(Rarity.of(species: .largemouthBass, lengthMeters: inches(12)), .common)
        XCTAssertEqual(Rarity.of(species: .largemouthBass, lengthMeters: inches(15)), .nice)
        XCTAssertEqual(Rarity.of(species: .largemouthBass, lengthMeters: inches(19)), .trophy)
        XCTAssertEqual(Rarity.of(species: .largemouthBass, lengthMeters: inches(23)), .legendary)
        XCTAssertEqual(Rarity.of(species: .northernPike, lengthMeters: inches(23)), .common, "a 23 inch pike is just a hammer handle")
    }

    func testRarityProgress() {
        XCTAssertEqual(Rarity.progressToNext(species: .walleye, lengthMeters: inches(21)), 0.5, accuracy: 1e-6)
        XCTAssertEqual(Rarity.progressToNext(species: .walleye, lengthMeters: inches(30)), 1)
    }

    func testLevelCurveIsMonotonic() {
        XCTAssertEqual(Progression.level(forXP: 0), 1)
        var last = 0
        for level in 2...20 {
            let t = Progression.threshold(forLevel: level)
            XCTAssertGreaterThan(t, last)
            XCTAssertEqual(Progression.level(forXP: t), level)
            XCTAssertEqual(Progression.level(forXP: t - 1), level - 1)
            last = t
        }
        let p = Progression.levelProgress(forXP: Progression.threshold(forLevel: 3))
        XCTAssertEqual(p, 0, accuracy: 1e-9)
    }

    func testFirstCatchXP() {
        let c = CatchSummary(species: .walleye, lengthMeters: inches(20), caughtAt: day)
        let lines = Progression.xp(for: c, previous: [])
        let total = lines.reduce(0) { $0 + $1.amount }
        // 100 landed + 20 * 5 + 50 nice + 200 new species
        XCTAssertEqual(total, 450)
    }

    func testPersonalBestXP() {
        let a = CatchSummary(species: .walleye, lengthMeters: inches(16), caughtAt: day)
        let b = CatchSummary(species: .walleye, lengthMeters: inches(17), caughtAt: day.addingTimeInterval(60))
        XCTAssertTrue(Progression.isPersonalBest(b, previous: [a]))
        XCTAssertTrue(Progression.xp(for: b, previous: [a]).contains { $0.label == "Personal best" })
        XCTAssertFalse(Progression.xp(for: a, previous: [b]).contains { $0.label == "Personal best" })
    }

    func testTotalXPIsOrderIndependentOfInput() {
        let a = CatchSummary(species: .walleye, lengthMeters: inches(16), caughtAt: day)
        let b = CatchSummary(species: .walleye, lengthMeters: inches(19), caughtAt: day.addingTimeInterval(60))
        XCTAssertEqual(Progression.totalXP([a, b]), Progression.totalXP([b, a]))
    }

    func testAchievements() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let dawn = cal.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 5))!
        let catches = Species.allCases.map { CatchSummary(species: $0, lengthMeters: inches(30), caughtAt: dawn) }
        let unlocked = Achievement.unlocked(in: catches, calendar: cal)
        XCTAssertTrue(unlocked.contains(.firstCatch))
        XCTAssertTrue(unlocked.contains(.grandSlam))
        XCTAssertTrue(unlocked.contains(.trophyHunter))
        XCTAssertTrue(unlocked.contains(.legend))
        XCTAssertTrue(unlocked.contains(.earlyBird))
        XCTAssertFalse(unlocked.contains(.nightOwl))
        XCTAssertFalse(unlocked.contains(.tenCatches))
        XCTAssertTrue(Achievement.unlocked(in: []).isEmpty)
    }
}
