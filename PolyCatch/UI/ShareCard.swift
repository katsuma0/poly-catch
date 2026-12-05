import SwiftUI
import PolyCatchCore

/// A bright, square-ish brag card for group chats. Rendered to an image.
struct ShareCard: View {
    let record: CatchRecord

    var body: some View {
        let rarity = record.rarity
        VStack(spacing: 18) {
            HStack {
                RarityBadge(rarity: rarity)
                    .scaleEffect(1.6, anchor: .leading)
                Spacer()
                Text(record.caughtAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
            }
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [rarity.color.opacity(0.55), .clear], center: .center, startRadius: 20, endRadius: 420))
                if let data = record.thumbnailData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .shadow(color: .black.opacity(0.25), radius: 20, y: 16)
                } else {
                    Mascot(size: 420, animated: false)
                }
            }
            .frame(height: 640)

            Text(record.species.displayName).gameTitle(84)
            HStack(spacing: 40) {
                statBlock(Units.length(record.lengthMeters), Copy.lengthLabel)
                statBlock(Units.weight(record.estimatedWeightKg), Copy.weightLabel)
            }
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                Mascot(size: 72, animated: false)
                Text(Copy.appName).gameTitle(40)
            }
        }
        .padding(56)
        .frame(width: 1080, height: 1350)
        .background(
            ZStack {
                LinearGradient(colors: [Theme.lagoon, Theme.shallowWater, Theme.deepWater], startPoint: .top, endPoint: .bottom)
                FacetPattern().opacity(0.35)
            }
        )
        .environment(\.colorScheme, .dark)
    }

    private func statBlock(_ value: String, _ title: String) -> some View {
        VStack(spacing: 4) {
            Text(value).gameTitle(56, color: Theme.accent)
            Text(title)
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    /// Renders the card at full size for sharing.
    @MainActor
    static func render(_ record: CatchRecord) -> UIImage? {
        let renderer = ImageRenderer(content: ShareCard(record: record))
        renderer.scale = 1
        return renderer.uiImage
    }
}

/// Static low poly triangle pattern, for backgrounds that get rendered to images.
struct FacetPattern: View {
    var body: some View {
        Canvas { context, size in
            let cell: CGFloat = 120
            let cols = Int(size.width / cell) + 2
            let rows = Int(size.height / cell) + 2
            for r in 0..<rows {
                for c in 0..<cols {
                    let x = CGFloat(c) * cell - CGFloat(r % 2) * cell / 2
                    let y = CGFloat(r) * cell
                    let wave = sin(Double(r * 31 + c * 17)) * 0.5 + 0.5
                    var tri = Path()
                    tri.move(to: CGPoint(x: x, y: y))
                    tri.addLine(to: CGPoint(x: x + cell, y: y))
                    tri.addLine(to: CGPoint(x: x + cell / 2, y: y + cell))
                    tri.closeSubpath()
                    context.fill(tri, with: .color(.white.opacity(0.03 + 0.08 * wave)))
                }
            }
        }
    }
}
