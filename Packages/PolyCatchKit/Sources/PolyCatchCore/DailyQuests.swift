import Foundation

/// A small goal for one day on the water. Everything is computed from your log,
/// so quests can't drift out of sync with what you actually caught.
public struct Quest: Equatable, Hashable, Identifiable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable {
        case landAny(count: Int)
        case landSpecies(Species)
        case lengthOver(inches: Int)
        case beforeHour(Int)
        case afterHour(Int)
        case rarityAtLeast(Rarity)
        case speciesCount(Int)
    }

    public let kind: Kind
    public let xp: Int

    public init(kind: Kind, xp: Int) {
        self.kind = kind
        self.xp = xp
    }

    public var id: String { title }

    public var title: String {
        switch kind {
        case .landAny(let n): return n == 1 ? "Land any fish" : "Land \(n) fish"
        case .landSpecies(let s): return "Land a \(s.displayName)"
        case .lengthOver(let inches): return "Catch one \(inches) inches or longer"
        case .beforeHour(let h): return "Get one in before \(DailyQuests.hourText(h))"
        case .afterHour(let h): return "Land one after \(DailyQuests.hourText(h))"
        case .rarityAtLeast(let r): return "Land a \(r.title) or better"
        case .speciesCount(let n): return "Land \(n) different species"
        }
    }

    public var symbol: String {
        switch kind {
        case .landAny: return "fish.fill"
        case .landSpecies: return "scope"
        case .lengthOver: return "ruler.fill"
        case .beforeHour: return "sunrise.fill"
        case .afterHour: return "sunset.fill"
        case .rarityAtLeast: return "sparkles"
        case .speciesCount: return "square.grid.2x2.fill"
        }
    }

    /// How far along you are, as (done, needed).
    public func progress(_ todays: [CatchSummary], calendar: Calendar = .current) -> (done: Int, needed: Int) {
        switch kind {
        case .landAny(let n):
            return (min(todays.count, n), n)
        case .landSpecies(let s):
            return (todays.contains { $0.species == s } ? 1 : 0, 1)
        case .lengthOver(let inches):
            let hit = todays.contains { UnitMath.inches(fromMeters: $0.lengthMeters) >= Double(inches) }
            return (hit ? 1 : 0, 1)
        case .beforeHour(let h):
            return (todays.contains { calendar.component(.hour, from: $0.caughtAt) < h } ? 1 : 0, 1)
        case .afterHour(let h):
            return (todays.contains { calendar.component(.hour, from: $0.caughtAt) >= h } ? 1 : 0, 1)
        case .rarityAtLeast(let r):
            return (todays.contains { $0.rarity >= r } ? 1 : 0, 1)
        case .speciesCount(let n):
            return (min(Set(todays.map(\.species)).count, n), n)
        }
    }

    public func isComplete(_ todays: [CatchSummary], calendar: Calendar = .current) -> Bool {
        let p = progress(todays, calendar: calendar)
        return p.done >= p.needed
    }
}

public enum DailyQuests {
    /// Three quests for the day containing `date`. Same day, same quests, on every device.
    public static func quests(for date: Date, calendar: Calendar = .current) -> [Quest] {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year: Int = parts.year ?? 0, month: Int = parts.month ?? 0, day: Int = parts.day ?? 0
        var rng = SeededRandom(seed: UInt64(year * 10_000 + month * 100 + day))

        let first = Quest(kind: .landAny(count: 1), xp: 50)

        let species = Species.allCases[rng.next(below: Species.allCases.count)]
        let middle: [Quest] = [
            Quest(kind: .landSpecies(species), xp: 100),
            Quest(kind: .beforeHour(8), xp: 100),
            Quest(kind: .afterHour(18), xp: 100),
        ]

        let inches = [14, 16, 18, 20][rng.next(below: 4)]
        let hard: [Quest] = [
            Quest(kind: .lengthOver(inches: inches), xp: 150),
            Quest(kind: .landAny(count: 3), xp: 150),
            Quest(kind: .rarityAtLeast(.nice), xp: 150),
            Quest(kind: .speciesCount(2), xp: 200),
        ]
        return [first, middle[rng.next(below: middle.count)], hard[rng.next(below: hard.count)]]
    }

    /// Catches that landed on the same calendar day as `date`.
    public static func catches(on date: Date, in log: [CatchSummary], calendar: Calendar = .current) -> [CatchSummary] {
        log.filter { calendar.isDate($0.caughtAt, inSameDayAs: date) }
    }

    /// Quest XP lines that `newCatch` unlocks, given everything logged before it.
    public static func completedLines(by newCatch: CatchSummary, previous: [CatchSummary],
                                      calendar: Calendar = .current) -> [XPLine] {
        let before = catches(on: newCatch.caughtAt, in: previous, calendar: calendar)
        let after = before + [newCatch]
        return quests(for: newCatch.caughtAt, calendar: calendar)
            .filter { !$0.isComplete(before, calendar: calendar) && $0.isComplete(after, calendar: calendar) }
            .map { XPLine(label: "Quest: \($0.title)", amount: $0.xp) }
    }

    /// Every quest title the generator can produce, for copy linting.
    public static var catalogTitles: [String] {
        var kinds: [Quest.Kind] = [.landAny(count: 1), .landAny(count: 3), .beforeHour(8), .afterHour(18),
                                   .rarityAtLeast(.nice), .speciesCount(2)]
        kinds += Species.allCases.map { Quest.Kind.landSpecies($0) }
        kinds += [14, 16, 18, 20].map { Quest.Kind.lengthOver(inches: $0) }
        return kinds.map { Quest(kind: $0, xp: 0).title }
    }

    static func hourText(_ hour: Int) -> String {
        let h = hour % 12 == 0 ? 12 : hour % 12
        return "\(h) \(hour < 12 ? "am" : "pm")"
    }
}

/// Your run of consecutive days with at least one fish logged.
public struct Streak: Equatable, Sendable {
    public let days: Int
    /// True once you've logged something today.
    public let loggedToday: Bool

    public static func compute(_ log: [CatchSummary], now: Date = .now, calendar: Calendar = .current) -> Streak {
        let days = Set(log.map { calendar.startOfDay(for: $0.caughtAt) })
        let today = calendar.startOfDay(for: now)
        let loggedToday = days.contains(today)
        var cursor = loggedToday ? today : (calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        var count = 0
        while days.contains(cursor) {
            count += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return Streak(days: count, loggedToday: loggedToday)
    }
}

extension Progression {
    /// Catch XP plus any daily quests this catch finished.
    public static func rewardLines(for newCatch: CatchSummary, previous: [CatchSummary],
                                   calendar: Calendar = .current) -> [XPLine] {
        xp(for: newCatch, previous: previous) + DailyQuests.completedLines(by: newCatch, previous: previous, calendar: calendar)
    }

    /// Total XP including quests, replayed in date order.
    public static func totalRewardXP(_ catches: [CatchSummary], calendar: Calendar = .current) -> Int {
        let ordered = catches.sorted { $0.caughtAt < $1.caughtAt }
        var total = 0
        for (i, c) in ordered.enumerated() {
            total += rewardLines(for: c, previous: Array(ordered[..<i]), calendar: calendar).reduce(0) { $0 + $1.amount }
        }
        return total
    }
}

/// Tiny deterministic generator (SplitMix64) so quests don't depend on the system RNG.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func next(below n: Int) -> Int {
        guard n > 0 else { return 0 }
        return Int(nextUInt64() % UInt64(n))
    }
}
