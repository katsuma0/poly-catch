import SwiftUI
import PolyCatchCore

/// Everything the reveal screen needs, computed once when the catch is saved.
struct RevealInfo {
    let mesh: FishMesh
    let catchSummary: CatchSummary
    let lines: [XPLine]
    let xpBefore: Int
    let xpAfter: Int
    let newBadges: [Achievement]
    let isPersonalBest: Bool

    init(mesh: FishMesh, catchSummary: CatchSummary, previous: [CatchSummary]) {
        self.mesh = mesh
        self.catchSummary = catchSummary
        self.lines = Progression.xp(for: catchSummary, previous: previous)
        self.xpBefore = Progression.totalXP(previous)
        self.xpAfter = Progression.totalXP(previous + [catchSummary])
        let before = Achievement.unlocked(in: previous)
        let after = Achievement.unlocked(in: previous + [catchSummary])
        self.newBadges = Achievement.allCases.filter { after.contains($0) && !before.contains($0) }
        self.isPersonalBest = Progression.isPersonalBest(catchSummary, previous: previous)
    }

    var levelBefore: Int { Progression.level(forXP: xpBefore) }
    var levelAfter: Int { Progression.level(forXP: xpAfter) }
    var rarity: Rarity { catchSummary.rarity }
}

/// The payoff: trophy spins in, rarity stamps down, XP ticks up, confetti flies.
struct CatchRevealView: View {
    let info: RevealInfo
    let onDone: () -> Void

    @State private var phase = 0
    @State private var shownLines = 0
    @State private var xpShown = 0
    @State private var barProgress = 0.0
    @State private var confettiStart: Date?
    @State private var levelUp = false
    @State private var showNewLevel = false

    var body: some View {
        ZStack {
            WaterBackground()
            RadialGradient(colors: [info.rarity.color.opacity(0.35), .clear], center: .center, startRadius: 20, endRadius: 380)
                .ignoresSafeArea()
                .opacity(phase >= 1 ? 1 : 0)
                .animation(.easeOut(duration: 0.8), value: phase)

            ScrollView {
                VStack(spacing: 14) {
                    Text(Copy.revealBanner)
                        .gameTitle(40, color: Theme.accent)
                        .rotationEffect(.degrees(phase >= 1 ? -3 : -20))
                        .popIn(phase >= 1)

                    TrophyViewer(mesh: info.mesh)
                        .frame(height: 280)
                        .scaleEffect(phase >= 1 ? 1 : 0.2)
                        .rotation3DEffect(.degrees(phase >= 1 ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                        .opacity(phase >= 1 ? 1 : 0)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7), value: phase)

                    HStack(spacing: 10) {
                        RarityBadge(rarity: info.rarity)
                            .scaleEffect(phase >= 2 ? 1 : 3)
                            .opacity(phase >= 2 ? 1 : 0)
                            .animation(.spring(response: 0.35, dampingFraction: 0.5), value: phase)
                        if info.isPersonalBest {
                            Text(Copy.revealPB)
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Capsule().fill(Color.pink))
                                .popIn(phase >= 2, delay: 0.2)
                        }
                    }

                    VStack(spacing: 4) {
                        Text(info.catchSummary.species.displayName).gameTitle(24)
                        Text("\(UnitMath.inchesString(fromMeters: info.catchSummary.lengthMeters))  \u{2022}  \(UnitMath.poundsOunces(fromKilograms: WeightEstimator.estimatedKilograms(species: info.catchSummary.species, lengthMeters: info.catchSummary.lengthMeters)))")
                            .font(Theme.body(17))
                            .foregroundStyle(.secondary)
                    }
                    .popIn(phase >= 2, delay: 0.1)

                    xpCard
                        .opacity(phase >= 3 ? 1 : 0)
                        .offset(y: phase >= 3 ? 0 : 30)
                        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: phase)

                    ForEach(Array(info.newBadges.enumerated()), id: \.element.id) { index, badge in
                        badgeRow(badge)
                            .popIn(phase >= 4, delay: Double(index) * 0.25)
                    }

                    Button(Copy.revealDone) {
                        Haptics.tap()
                        onDone()
                    }
                    .buttonStyle(ChunkyButtonStyle())
                    .padding(.top, 6)
                    .opacity(phase >= 4 ? 1 : 0)
                    .animation(.easeIn(duration: 0.3).delay(0.4), value: phase)
                }
                .padding()
                .padding(.top, 30)
            }

            if levelUp {
                Text(Copy.revealLevelUp)
                    .gameTitle(54, color: .yellow)
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
                    .zIndex(3)
            }

            if let confettiStart {
                ConfettiBurst(start: confettiStart, count: info.rarity >= .trophy ? 110 : 60)
            }
        }
        .task { await play() }
    }

    private var xpCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(Copy.revealXP).font(Theme.body(15)).foregroundStyle(.secondary)
                Spacer()
                Text("+\(xpShown)")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText(value: Double(xpShown)))
            }
            ForEach(Array(info.lines.prefix(shownLines))) { line in
                HStack {
                    Text(line.label)
                    Spacer()
                    Text("+\(line.amount)").monospacedDigit().foregroundStyle(Theme.accent)
                }
                .font(Theme.body(14))
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
            HStack {
                Text("\(Copy.anglerLevel) \(showNewLevel ? info.levelAfter : info.levelBefore)")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .contentTransition(.numericText())
                Text(Progression.title(forLevel: showNewLevel ? info.levelAfter : info.levelBefore))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 4)
            XPBar(progress: barProgress)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.black.opacity(0.35)))
    }

    private func badgeRow(_ badge: Achievement) -> some View {
        HStack(spacing: 12) {
            Image(systemName: badge.symbol)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Rarity.legendary.gradient))
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.revealBadge).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                Text(badge.title).font(Theme.body(17))
                Text(badge.detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shimmer(true)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func sleep(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    /// The reveal sequence, beat by beat.
    private func play() async {
        barProgress = Progression.levelProgress(forXP: info.xpBefore)
        await sleep(0.15)
        phase = 1
        Haptics.thud()
        SoundFX.whoosh.play()
        await sleep(0.7)
        phase = 2
        Haptics.thud()
        SoundFX.stamp.play()
        if info.rarity >= .trophy { SoundFX.fanfare.play() }
        if info.rarity >= .nice || info.isPersonalBest { confettiStart = Date() }
        await sleep(0.5)
        phase = 3
        for i in info.lines.indices {
            await sleep(0.35)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                shownLines = i + 1
                xpShown += info.lines[i].amount
            }
            Haptics.tick()
            SoundFX.coin.play(volume: 0.5)
        }
        await sleep(0.3)
        if info.levelAfter > info.levelBefore {
            barProgress = 1
            await sleep(0.7)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                levelUp = true
                showNewLevel = true
            }
            Haptics.success()
            SoundFX.levelup.play()
            confettiStart = Date()
            barProgress = 0
            await sleep(0.1)
            barProgress = Progression.levelProgress(forXP: info.xpAfter)
            await sleep(1.4)
            withAnimation(.easeOut(duration: 0.3)) { levelUp = false }
        } else {
            barProgress = Progression.levelProgress(forXP: info.xpAfter)
        }
        await sleep(0.4)
        phase = 4
        if !info.newBadges.isEmpty {
            Haptics.success()
            SoundFX.fanfare.play(volume: 0.5)
        }
    }
}
