import SwiftUI
import PolyCatchCore

/// Shelf tile with little fish swimming across it. Opens the full tank.
struct TankTile: View {
    let fishCount: Int
    let colors: [Color]
    let fed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .leading) {
                SwimmingSchool(colors: colors.isEmpty ? [Theme.accent] : colors)
                    .frame(height: 74)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Copy.tankTitle).gameTitle(20)
                        Text(fishCount > 0 ? Copy.tankCount(min(fishCount, AquariumView.capacity)) : Copy.tankOpen)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    Spacer()
                    if fishCount > 0 {
                        HungerChip(fed: fed)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.black))
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.horizontal)
            }
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.shallowWater, Theme.deepWater], startPoint: .top, endPoint: .bottom))
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.2), lineWidth: 1.5))
        }
        .buttonStyle(SquishyButtonStyle())
    }
}

/// Fish silhouettes drifting across, one per color.
struct SwimmingSchool: View {
    let colors: [Color]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let count = min(colors.count, 6)
                for i in 0..<count {
                    let seed = Double(i) * 1.7
                    let speed = 22.0 + Double(i % 3) * 9.0
                    let span = Double(size.width) + 80.0
                    let x = (t * speed + seed * 97.0).truncatingRemainder(dividingBy: span) - 40.0
                    let y = Double(size.height) * (0.25 + 0.5 * (sin(seed * 3.3) * 0.5 + 0.5)) + sin(t * 2.0 + seed) * 4.0
                    let scale = 0.7 + 0.3 * (cos(seed) * 0.5 + 0.5)
                    var fish = Path()
                    fish.move(to: CGPoint(x: 12, y: 0))
                    fish.addLine(to: CGPoint(x: 0, y: -6))
                    fish.addLine(to: CGPoint(x: -10, y: 0))
                    fish.addLine(to: CGPoint(x: 0, y: 6))
                    fish.closeSubpath()
                    let wag = sin(t * 9.0 + seed) * 2.0
                    fish.move(to: CGPoint(x: -9, y: 0))
                    fish.addLine(to: CGPoint(x: -17, y: -6 + wag))
                    fish.addLine(to: CGPoint(x: -17, y: 6 + wag))
                    fish.closeSubpath()
                    let transform = CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y)).scaledBy(x: CGFloat(scale), y: CGFloat(scale))
                    context.fill(fish.applying(transform), with: .color(colors[i % colors.count].opacity(0.55)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
