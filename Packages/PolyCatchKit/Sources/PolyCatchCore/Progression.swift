import Foundation

/// How special a fish is for its species. Drives card frames, sparkle, and XP.
public enum Rarity: Int, CaseIterable, Codable, Comparable, Sendable {
    case common, nice, trophy, legendary

    public static func < (a: Rarity, b: Rarity) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .common: return "Keeper"
        case .nice: return "Nice One"
        case .trophy: return "Trophy"
        case .legendary: return "Legendary"
        }
    }

    public var xpBonus: Int {
        switch self {
        case .common: return 0
        case .nice: return 50
        case .trophy: return 150
        case .legendary: return 400
        }
    }

    /// Length cutoffs in inches for nice, trophy, legendary.
    static func cutoffs(_ species: Species) -> (Double, Double, Double) {
        switch species {
        case .largemouthBass: return (14, 18, 22)
        case .northernPike: return (24, 32, 40)
        case .walleye: return (18, 24, 28)
        case .rainbowTrout: return (14, 20, 26)
        }
    }

    public static func of(species: Species, lengthMeters: Double) -> Rarity {
        let inches = UnitMath.inches(fromMeters: lengthMeters)
        let c = cutoffs(species)
        if inches >= c.2 { return .legendary }
        if inches >= c.1 { return .trophy }
        if inches >= c.0 { return .nice }
        return .common
    }

    /// How far you are toward the next tier, 0...1. Legendary is always 1.
    public static func progressToNext(species: Species, lengthMeters: Double) -> Double {
        let inches = UnitMath.inches(fromMeters: lengthMeters)
        let c = cutoffs(species)
        let steps = [0, c.0, c.1, c.2]
        let tier = of(species: species, lengthMeters: lengthMeters).rawValue
        guard tier < 3 else { return 1 }
        let lo = steps[tier], hi = steps[tier + 1]
        return min(max((inches - lo) / (hi - lo), 0), 1)
    }
}

/// The bits of a catch the progression math cares about.
public struct CatchSummary: Equatable, Sendable {
    public var species: Species
    public var lengthMeters: Double
    public var caughtAt: Date

    public init(species: Species, lengthMeters: Double, caughtAt: Date) {
        self.species = species
        self.lengthMeters = lengthMeters
        self.caughtAt = caughtAt
    }

    public var rarity: Rarity { Rarity.of(species: species, lengthMeters: lengthMeters) }
}

/// One line on the "you earned" screen.
public struct XPLine: Equatable, Identifiable, Sendable {
    public var label: String
    public var amount: Int
    public var id: String { label }

    public init(label: String, amount: Int) {
        self.label = label
        self.amount = amount
    }
}

public enum Progression {
    /// XP needed to reach a level. Level 1 starts at 0.
    public static func threshold(forLevel level: Int) -> Int {
        guard level > 1 else { return 0 }
        let n = Double(level - 1)
        return Int((200 * pow(n, 1.5)).rounded())
    }

    public static func level(forXP xp: Int) -> Int {
        var level = 1
        while threshold(forLevel: level + 1) <= xp { level += 1 }
        return level
    }

    /// 0...1 through the current level.
    public static func levelProgress(forXP xp: Int) -> Double {
        let l = level(forXP: xp)
        let lo = threshold(forLevel: l), hi = threshold(forLevel: l + 1)
        return Double(xp - lo) / Double(max(hi - lo, 1))
    }

    public static func title(forLevel level: Int) -> String {
        let titles = [
            "Dock Rookie", "Bait Wrangler", "Bobber Watcher", "Line Tamer", "Weed Line Wizard",
            "Drop Off Detective", "Hook Set Hero", "Lake Legend", "Water Whisperer", "Grand Master Angler",
        ]
        return titles[min(max(level - 1, 0), titles.count - 1)]
    }

    /// XP earned for `newCatch`, given everything you'd caught before it.
    public static func xp(for newCatch: CatchSummary, previous: [CatchSummary]) -> [XPLine] {
        var lines = [XPLine(label: "Landed a \(newCatch.species.displayName)", amount: 100)]
        let inches = Int(UnitMath.inches(fromMeters: newCatch.lengthMeters).rounded())
        lines.append(XPLine(label: "\(inches) inches of fish", amount: inches * 5))
        let rarity = newCatch.rarity
        if rarity.xpBonus > 0 {
            lines.append(XPLine(label: "\(rarity.title) bonus", amount: rarity.xpBonus))
        }
        let sameSpecies = previous.filter { $0.species == newCatch.species }
        if sameSpecies.isEmpty {
            lines.append(XPLine(label: "New species", amount: 200))
        } else if let best = sameSpecies.map(\.lengthMeters).max(), newCatch.lengthMeters > best {
            lines.append(XPLine(label: "Personal best", amount: 150))
        }
        return lines
    }

    /// Total XP for a whole log, replayed in date order.
    public static func totalXP(_ catches: [CatchSummary]) -> Int {
        let ordered = catches.sorted { $0.caughtAt < $1.caughtAt }
        var total = 0
        for (i, c) in ordered.enumerated() {
            total += xp(for: c, previous: Array(ordered[..<i])).reduce(0) { $0 + $1.amount }
        }
        return total
    }

    /// True if this catch beat every earlier fish of its species.
    public static func isPersonalBest(_ c: CatchSummary, previous: [CatchSummary]) -> Bool {
        let same = previous.filter { $0.species == c.species }
        guard let best = same.map(\.lengthMeters).max() else { return false }
        return c.lengthMeters > best
    }
}

/// Badges you can unlock. All computed from your log, so they never drift.
public enum Achievement: String, CaseIterable, Identifiable, Sendable {
    case firstCatch, grandSlam, trophyHunter, legend, tenCatches, earlyBird, nightOwl, bigPike

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .firstCatch: return "First Splash"
        case .grandSlam: return "Grand Slam"
        case .trophyHunter: return "Trophy Hunter"
        case .legend: return "Legend Hunter"
        case .tenCatches: return "Ten Down"
        case .earlyBird: return "Early Bird"
        case .nightOwl: return "Night Owl"
        case .bigPike: return "Gator Wrangler"
        }
    }

    public var detail: String {
        switch self {
        case .firstCatch: return "Log your first fish."
        case .grandSlam: return "Land all four species."
        case .trophyHunter: return "Land a trophy size fish."
        case .legend: return "Land a legendary fish. Good luck."
        case .tenCatches: return "Log ten catches."
        case .earlyBird: return "Land one before 7 in the morning."
        case .nightOwl: return "Land one after 9 at night."
        case .bigPike: return "Land a pike over 36 inches."
        }
    }

    public var symbol: String {
        switch self {
        case .firstCatch: return "drop.fill"
        case .grandSlam: return "square.grid.2x2.fill"
        case .trophyHunter: return "trophy.fill"
        case .legend: return "crown.fill"
        case .tenCatches: return "10.circle.fill"
        case .earlyBird: return "sunrise.fill"
        case .nightOwl: return "moon.stars.fill"
        case .bigPike: return "bolt.fill"
        }
    }

    public static func unlocked(in catches: [CatchSummary], calendar: Calendar = .current) -> Set<Achievement> {
        var out = Set<Achievement>()
        if !catches.isEmpty { out.insert(.firstCatch) }
        if Set(catches.map(\.species)).count == Species.allCases.count { out.insert(.grandSlam) }
        if catches.contains(where: { $0.rarity >= .trophy }) { out.insert(.trophyHunter) }
        if catches.contains(where: { $0.rarity == .legendary }) { out.insert(.legend) }
        if catches.count >= 10 { out.insert(.tenCatches) }
        for c in catches {
            let hour = calendar.component(.hour, from: c.caughtAt)
            if hour < 7 { out.insert(.earlyBird) }
            if hour >= 21 { out.insert(.nightOwl) }
            if c.species == .northernPike && UnitMath.inches(fromMeters: c.lengthMeters) > 36 { out.insert(.bigPike) }
        }
        return out
    }
}
