import XCTest
import PolyCatchCore

final class QuestTests: XCTestCase {
    private var utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        utc.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func fish(_ s: Species, inches: Double, _ date: Date) -> CatchSummary {
        CatchSummary(species: s, lengthMeters: UnitMath.meters(fromInches: inches), caughtAt: date)
    }

    func testQuestsAreStableForADay() {
        let morning = DailyQuests.quests(for: at(2026, 6, 1, 7), calendar: utc)
        let evening = DailyQuests.quests(for: at(2026, 6, 1, 21), calendar: utc)
        XCTAssertEqual(morning, evening)
        XCTAssertEqual(morning.count, 3)
        XCTAssertEqual(morning.first?.kind, .landAny(count: 1))
        XCTAssertEqual(Set(morning.map(\.id)).count, 3, "no duplicate quests")
    }

    func testQuestsVaryAcrossDays() {
        var seen = Set<[Quest]>()
        for day in 1...28 { seen.insert(DailyQuests.quests(for: at(2026, 2, day), calendar: utc)) }
        XCTAssertGreaterThan(seen.count, 4)
    }

    func testFirstCatchOfTheDayFinishesTheEasyQuest() {
        let c = fish(.walleye, inches: 10, at(2026, 6, 1))
        let lines = DailyQuests.completedLines(by: c, previous: [], calendar: utc)
        XCTAssertTrue(lines.contains { $0.label == "Quest: Land any fish" })
        // A second catch the same day doesn't pay that quest twice.
        let again = DailyQuests.completedLines(by: fish(.walleye, inches: 10, at(2026, 6, 1, 13)), previous: [c], calendar: utc)
        XCTAssertFalse(again.contains { $0.label == "Quest: Land any fish" })
    }

    func testProgressCounts() {
        let day = at(2026, 6, 1)
        let todays = [fish(.walleye, inches: 19, day), fish(.northernPike, inches: 20, day)]
        XCTAssertEqual(Quest(kind: .landAny(count: 3), xp: 0).progress(todays, calendar: utc).done, 2)
        XCTAssertTrue(Quest(kind: .speciesCount(2), xp: 0).isComplete(todays, calendar: utc))
        XCTAssertTrue(Quest(kind: .lengthOver(inches: 18), xp: 0).isComplete(todays, calendar: utc))
        XCTAssertFalse(Quest(kind: .beforeHour(8), xp: 0).isComplete(todays, calendar: utc))
        XCTAssertTrue(Quest(kind: .rarityAtLeast(.nice), xp: 0).isComplete(todays, calendar: utc))
    }

    func testRewardXPIncludesQuests() {
        let c = fish(.largemouthBass, inches: 12, at(2026, 6, 1))
        XCTAssertGreaterThan(Progression.totalRewardXP([c], calendar: utc), Progression.totalXP([c]))
    }

    func testStreak() {
        let now = at(2026, 6, 10, 15)
        let log = [fish(.walleye, inches: 12, at(2026, 6, 8)), fish(.walleye, inches: 12, at(2026, 6, 9))]
        let s = Streak.compute(log, now: now, calendar: utc)
        XCTAssertEqual(s.days, 2, "yesterday still counts until today ends")
        XCTAssertFalse(s.loggedToday)

        let withToday = Streak.compute(log + [fish(.walleye, inches: 12, at(2026, 6, 10, 9))], now: now, calendar: utc)
        XCTAssertEqual(withToday.days, 3)
        XCTAssertTrue(withToday.loggedToday)

        XCTAssertEqual(Streak.compute([fish(.walleye, inches: 12, at(2026, 6, 1))], now: now, calendar: utc).days, 0)
    }
}
