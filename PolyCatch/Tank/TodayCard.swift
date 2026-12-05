import SwiftUI
import PolyCatchCore

/// Streak, bite forecast, and daily quests. The reason to open the app at the ramp.
struct TodayCard: View {
    let summaries: [CatchSummary]
    /// Last place you logged a fish, for sunrise and sunset.
    let latitude: Double?
    let longitude: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let streak = Streak.compute(summaries, now: now)
            let forecast = BiteForecast.forecast(at: now, latitude: latitude, longitude: longitude)
            let todays = DailyQuests.catches(on: now, in: summaries)
            let quests = DailyQuests.quests(for: now)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(Copy.todayTitle).gameTitle(18)
                    Spacer()
                    StreakFlame(streak: streak)
                }
                ForecastRow(forecast: forecast)
                Divider().overlay(Color.white.opacity(0.15))
                HStack {
                    Text(Copy.questsTitle)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if quests.allSatisfy({ $0.isComplete(todays) }) {
                        Text(Copy.questsAllDone)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Rarity.legendary.color)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                ForEach(quests) { quest in
                    QuestRow(quest: quest, progress: quest.progress(todays))
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.15)))
            )
        }
    }
}

/// Flame that grows with your streak and flickers.
struct StreakFlame: View {
    let streak: Streak
    @State private var flicker = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.system(size: streak.days > 0 ? 18 : 14, weight: .bold))
                .foregroundStyle(streak.days > 0
                                 ? LinearGradient(colors: [.yellow, Theme.accent, .red], startPoint: .top, endPoint: .bottom)
                                 : LinearGradient(colors: [.gray, .gray], startPoint: .top, endPoint: .bottom))
                .scaleEffect(flicker && streak.days > 0 ? 1.12 : 0.95, anchor: .bottom)
                .animation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true), value: flicker)
            VStack(alignment: .trailing, spacing: 0) {
                Text(streak.days > 0 ? Copy.streakDays(streak.days) : Copy.streakNone)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                if streak.days > 0 {
                    Text(streak.loggedToday ? Copy.streakSafe : Copy.streakAtRisk)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(streak.loggedToday ? Color.green : Theme.accent)
                }
            }
        }
        .onAppear { flicker = true }
    }
}

/// Score ring, rating, moon, and the next dawn or dusk window.
struct ForecastRow: View {
    let forecast: BiteForecast
    @State private var shown = false

    private var color: Color {
        switch forecast.rating {
        case .slow: return Rarity.common.color
        case .fair: return Rarity.nice.color
        case .good: return Rarity.trophy.color
        case .hot: return Rarity.legendary.color
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(.black.opacity(0.35), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: shown ? CGFloat(forecast.score) / 100 : 0)
                    .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: color.opacity(0.6), radius: forecast.rating == .hot ? 6 : 0)
                Text("\(shown ? forecast.score : 0)")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .contentTransition(.numericText(value: Double(shown ? forecast.score : 0)))
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(Copy.forecastTitle)
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text(forecast.rating.title)
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(.black.opacity(0.8))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(color))
                }
                Text(forecast.rating.blurb)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Label(forecast.moonName, systemImage: forecast.moonSymbol)
                    if forecast.inPrimeWindow {
                        Text(Copy.forecastNow).foregroundStyle(Rarity.legendary.color)
                    } else if let next = forecast.nextPrimeWindow {
                        Text(Copy.forecastNext(next.formatted(date: .omitted, time: .shortened)))
                    }
                }
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 1.0, dampingFraction: 0.8).delay(0.2)) { shown = true }
        }
    }
}

/// One quest with its progress bar. Ticks over with a stamp when done.
struct QuestRow: View {
    let quest: Quest
    let progress: (done: Int, needed: Int)

    private var complete: Bool { progress.done >= progress.needed }

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(complete ? Rarity.nice.color : Color.white.opacity(0.12))
                Image(systemName: complete ? "checkmark" : quest.symbol)
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(complete ? Color.black : Color.white)
            }
            .frame(width: 28, height: 28)
            .scaleEffect(complete ? 1.0 : 0.92)
            .animation(.spring(response: 0.35, dampingFraction: 0.5), value: complete)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(quest.title)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .strikethrough(complete, color: .white.opacity(0.5))
                        .foregroundStyle(complete ? .secondary : .primary)
                    Spacer()
                    Text("+\(quest.xp) XP")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(complete ? Rarity.nice.color : Theme.accent)
                }
                if progress.needed > 1 {
                    XPBar(progress: Double(progress.done) / Double(progress.needed),
                          color: complete ? Rarity.nice.color : Theme.accent, height: 6)
                }
            }
        }
    }
}
