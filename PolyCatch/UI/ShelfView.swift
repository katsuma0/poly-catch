import SwiftUI
import SwiftData
import PolyCatchCore

/// Home screen: your angler card up top, every trophy you've landed below.
struct ShelfView: View {
    @Query private var records: [CatchRecord]
    @AppStorage("shelfSort") private var sortRaw = ShelfSort.date.rawValue
    @AppStorage("settings.metric") private var metric = false
    @State private var showingNewCatch = false
    @State private var showingTestTank = false
    @State private var showingBadges = false
    @State private var showingSettings = false
    @State private var showingTank = false
    @AppStorage("tank.lastFed") private var lastFed: Double = 0
    @State private var appeared = false

    private var sort: ShelfSort { ShelfSort(rawValue: sortRaw) ?? .date }

    /// Where you last logged a fish, for sunrise and sunset times.
    private var lastSpot: (latitude: Double, longitude: Double)? {
        records
            .filter { $0.latitude != nil && $0.longitude != nil }
            .max { $0.caughtAt < $1.caughtAt }
            .map { (latitude: $0.latitude!, longitude: $0.longitude!) }
    }

    private var fedToday: Bool {
        lastFed > 0 && Calendar.current.isDateInToday(Date(timeIntervalSince1970: lastFed))
    }

    /// The longest fish of each species you've logged.
    private var personalBestIDs: Set<UUID> {
        var best: [Species: CatchRecord] = [:]
        for record in records where (best[record.species]?.lengthMeters ?? 0) < record.lengthMeters {
            best[record.species] = record
        }
        return Set(best.values.map { $0.id })
    }
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        NavigationStack {
            ZStack {
                WaterBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        AnglerCard(summaries: records.map(\.summary)) {
                            Haptics.tap()
                            showingBadges = true
                        }
                        .popIn(appeared)

                        TodayCard(summaries: records.map(\.summary),
                                  latitude: lastSpot?.latitude, longitude: lastSpot?.longitude)
                            .popIn(appeared, delay: 0.05)

                        TankTile(fishCount: records.count,
                                 colors: records.prefix(6).map { $0.species.swimColor },
                                 fed: fedToday) {
                            Haptics.thud()
                            SoundFX.whoosh.play(volume: 0.5)
                            showingTank = true
                        }
                        .popIn(appeared, delay: 0.1)

                        if records.isEmpty {
                            EmptyShelf()
                                .padding(.top, 40)
                        } else {
                            let bests = personalBestIDs
                            LazyVGrid(columns: columns, spacing: 14) {
                                ForEach(Array(sort.sorted(records).enumerated()), id: \.element.id) { index, record in
                                    NavigationLink(value: record.id) {
                                        TrophyCard(record: record, isPersonalBest: bests.contains(record.id))
                                    }
                                    .buttonStyle(SquishyButtonStyle())
                                    .simultaneousGesture(TapGesture().onEnded { Haptics.tap() })
                                    .popIn(appeared, delay: 0.05 * Double(min(index, 12)))
                                }
                            }
                        }
                    }
                    .padding()
                    .padding(.bottom, 100)
                    .id(metric)
                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: sortRaw)
                }

                VStack {
                    Spacer()
                    LogCatchButton {
                        Haptics.thud()
                        showingNewCatch = true
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
                }
            }
            .navigationTitle(Copy.shelfTitle)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Label(Copy.settingsTitle, systemImage: "gearshape.fill")
                    }
                    Button {
                        showingTestTank = true
                    } label: {
                        Label(Copy.testTank, systemImage: "ladybug")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker(Copy.sortMenu, selection: $sortRaw) {
                            ForEach(ShelfSort.allCases) { option in
                                Text(option.title).tag(option.rawValue)
                            }
                        }
                    } label: {
                        Label(Copy.sortMenu, systemImage: "arrow.up.arrow.down")
                    }
                    .onChange(of: sortRaw) { Haptics.tick() }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let record = records.first(where: { $0.id == id }) {
                    CatchDetailView(record: record)
                }
            }
            .fullScreenCover(isPresented: $showingNewCatch) {
                NewCatchFlowView()
            }
            .fullScreenCover(isPresented: $showingTank) {
                AquariumView()
            }
            .sheet(isPresented: $showingTestTank) {
                TestTankView()
            }
            .sheet(isPresented: $showingBadges) {
                BadgesView(summaries: records.map(\.summary))
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
                    .presentationDetents([.medium])
            }
            .onAppear { appeared = true }
        }
        .preferredColorScheme(.dark)
    }
}

/// Your level, title, XP bar, and quick stats. Tap for badges.
struct AnglerCard: View {
    let summaries: [CatchSummary]
    let onTap: () -> Void

    var body: some View {
        let xp = Progression.totalRewardXP(summaries)
        let level = Progression.level(forXP: xp)
        let badges = Achievement.unlocked(in: summaries)
        let biggest = summaries.max { $0.lengthMeters < $1.lengthMeters }

        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        Image(systemName: "hexagon.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(Theme.accent)
                        Text("\(level)")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundStyle(.black)
                            .contentTransition(.numericText(value: Double(level)))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Progression.title(forLevel: level)).gameTitle(20)
                        Text("\(xp) XP")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText(value: Double(xp)))
                    }
                    Spacer()
                    HStack(spacing: -6) {
                        ForEach(Achievement.allCases.filter { badges.contains($0) }.prefix(4)) { badge in
                            Image(systemName: badge.symbol)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(width: 26, height: 26)
                                .background(Circle().fill(Rarity.legendary.gradient))
                                .overlay(Circle().strokeBorder(Theme.deepWater, lineWidth: 2))
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 10)
                    }
                }
                XPBar(progress: Progression.levelProgress(forXP: xp))
                HStack {
                    stat(Copy.statCatches, "\(summaries.count)")
                    Spacer()
                    stat(Copy.statSpecies, "\(Set(summaries.map(\.species)).count)/\(Species.allCases.count)")
                    Spacer()
                    stat(Copy.statBiggest, biggest.map { Units.length($0.lengthMeters) } ?? "-")
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.15)))
            )
        }
        .buttonStyle(SquishyButtonStyle())
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            Text(value).font(.system(size: 18, weight: .black, design: .rounded))
            Text(title).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
        }
    }
}

/// A fish bobbing on the line while your shelf is empty.
struct EmptyShelf: View {
    @State private var bob = false

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "fish.fill")
                .font(.system(size: 64, weight: .bold))
                .foregroundStyle(Theme.accent)
                .rotationEffect(.degrees(bob ? 8 : -8))
                .offset(y: bob ? -8 : 8)
                .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: bob)
            Text(Copy.shelfEmptyTitle).gameTitle(24)
            Text(Copy.shelfEmptyBody)
                .font(Theme.body())
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 30)
        }
        .onAppear { bob = true }
    }
}

/// Big glowing "Log a Catch" button that breathes so you can't miss it.
struct LogCatchButton: View {
    let action: () -> Void
    @State private var glow = false

    var body: some View {
        Button(action: action) {
            Label(Copy.logCatchButton, systemImage: "camera.fill")
        }
        .buttonStyle(ChunkyButtonStyle())
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.accent)
                .blur(radius: glow ? 18 : 8)
                .opacity(glow ? 0.7 : 0.3)
                .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: glow)
        )
        .onAppear { glow = true }
    }
}

/// Trophy card with a rarity frame. Legendary ones shimmer.
struct TrophyCard: View {
    let record: CatchRecord
    var isPersonalBest = false

    var body: some View {
        let rarity = record.rarity
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(RadialGradient(colors: [rarity.color.opacity(0.35), Color.black.opacity(0.3)],
                                         center: .center, startRadius: 5, endRadius: 110))
                Group {
                    if let data = record.thumbnailData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                    } else if let data = record.photoData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    } else {
                        Image(systemName: "fish.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(Theme.accent)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                RarityBadge(rarity: rarity, compact: true)
                    .padding(6)
            }
            .overlay(alignment: .topTrailing) {
                if isPersonalBest {
                    PBRibbon().padding(6)
                }
            }
            .frame(height: 130)
            .clipped()

            Text(record.species.displayName)
                .font(Theme.body(15))
                .lineLimit(1)
            HStack {
                Text(Units.length(record.lengthMeters))
                    .foregroundStyle(rarity.color)
                Spacer()
                Text(Units.weight(record.estimatedWeightKg))
            }
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundStyle(.secondary)
            Text(record.caughtAt, style: .date)
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(rarity.gradient, lineWidth: rarity == .common ? 1 : 2.5)
        )
        .shimmer(rarity == .legendary)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: rarity >= .trophy ? rarity.color.opacity(0.45) : .clear, radius: 10)
    }
}

/// Gold "PB" tag that wiggles once in a while.
struct PBRibbon: View {
    @State private var wiggle = false

    var body: some View {
        Text(Copy.pbRibbon)
            .font(.system(size: 11, weight: .black, design: .rounded))
            .foregroundStyle(.black.opacity(0.8))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Capsule().fill(Rarity.legendary.gradient))
            .overlay(Capsule().strokeBorder(.white.opacity(0.7), lineWidth: 1))
            .rotationEffect(.degrees(wiggle ? 8 : -8))
            .animation(.easeInOut(duration: 0.18).repeatCount(5, autoreverses: true).delay(0.6), value: wiggle)
            .onAppear { wiggle = true }
    }
}

extension Species {
    /// Tint for the little fish on the tank tile.
    var swimColor: Color {
        let c = fallbackColor
        return Color(red: min(1, c.r * 1.5 + 0.2), green: min(1, c.g * 1.5 + 0.2), blue: min(1, c.b * 1.5 + 0.2))
    }
}
