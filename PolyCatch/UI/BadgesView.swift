import SwiftUI
import PolyCatchCore

/// Every badge, unlocked ones glowing, locked ones waiting.
struct BadgesView: View {
    let summaries: [CatchSummary]
    @State private var appeared = false

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 12)]

    var body: some View {
        let unlocked = Achievement.unlocked(in: summaries)
        ZStack {
            WaterBackground(bubbles: false)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Copy.badgesTitle).gameTitle(28)
                    Text("\(unlocked.count) / \(Achievement.allCases.count)")
                        .font(Theme.body())
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(Array(Achievement.allCases.enumerated()), id: \.element.id) { index, badge in
                            tile(badge, unlocked: unlocked.contains(badge))
                                .popIn(appeared, delay: 0.04 * Double(index))
                        }
                    }
                }
                .padding()
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { appeared = true }
    }

    private func tile(_ badge: Achievement, unlocked: Bool) -> some View {
        VStack(spacing: 8) {
            Image(systemName: unlocked ? badge.symbol : "lock.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(unlocked ? Color.black : Color.white.opacity(0.4))
                .frame(width: 58, height: 58)
                .background(Circle().fill(unlocked ? AnyShapeStyle(Rarity.legendary.gradient) : AnyShapeStyle(Color.white.opacity(0.08))))
            Text(badge.title).font(Theme.body(15))
            Text(unlocked ? badge.detail : Copy.badgesLocked)
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
        .shimmer(unlocked)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .saturation(unlocked ? 1 : 0)
    }
}
