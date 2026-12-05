import SwiftUI
import UIKit
import PolyCatchCore

// MARK: - Haptics

/// Tiny wrapper so every tap, snap, and level up has a little thump.
enum Haptics {
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: "settings.haptics") as? Bool ?? true
    }

    static func tap() { impact(.light) }
    static func thud() { impact(.heavy) }
    static func soft() { impact(.soft, intensity: 0.7) }

    static func tick() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() { notify(.success) }
    static func warning() { notify(.warning) }

    private static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat = 1) {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
    }

    private static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}

// MARK: - Rarity look

extension Rarity {
    var color: Color {
        switch self {
        case .common: return Color(red: 0.62, green: 0.70, blue: 0.76)
        case .nice: return Color(red: 0.30, green: 0.85, blue: 0.45)
        case .trophy: return Color(red: 0.35, green: 0.62, blue: 1.0)
        case .legendary: return Color(red: 1.0, green: 0.74, blue: 0.18)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var symbol: String {
        switch self {
        case .common: return "circle.fill"
        case .nice: return "star.fill"
        case .trophy: return "trophy.fill"
        case .legendary: return "crown.fill"
        }
    }
}

extension CatchRecord {
    var summary: CatchSummary {
        CatchSummary(species: species, lengthMeters: lengthMeters, caughtAt: caughtAt)
    }

    var rarity: Rarity { Rarity.of(species: species, lengthMeters: lengthMeters) }
}

// MARK: - Text

/// Chunky arcade title: heavy rounded type with a dark outline and drop shadow.
struct GameTitle: ViewModifier {
    var size: CGFloat = 30
    var color: Color = .white

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: .black, design: .rounded))
            .foregroundStyle(color)
            .shadow(color: .black.opacity(0.85), radius: 0, x: 1.5, y: 1.5)
            .shadow(color: .black.opacity(0.85), radius: 0, x: -1, y: -1)
            .shadow(color: .black.opacity(0.4), radius: 0, x: 0, y: 4)
    }
}

extension View {
    func gameTitle(_ size: CGFloat = 30, color: Color = .white) -> some View {
        modifier(GameTitle(size: size, color: color))
    }

    /// Drops in with a little overshoot after `delay` seconds.
    func popIn(_ shown: Bool, delay: Double = 0) -> some View {
        self
            .scaleEffect(shown ? 1 : 0.3)
            .opacity(shown ? 1 : 0)
            .animation(.spring(response: 0.45, dampingFraction: 0.55).delay(delay), value: shown)
    }
}

// MARK: - Buttons

/// Cards squish when you press them.
struct SquishyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .brightness(configuration.isPressed ? 0.05 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Background

/// Slowly shifting low poly water with bubbles drifting up.
struct WaterBackground: View {
    var bubbles = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let top = Theme.shallowWater, bottom = Theme.deepWater
                context.fill(Path(CGRect(origin: .zero, size: size)),
                             with: .linearGradient(Gradient(colors: [top, bottom]),
                                                   startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

                // Facets: a grid of triangles whose brightness breathes.
                let cell: CGFloat = 90
                let cols = Int(size.width / cell) + 2
                let rows = Int(size.height / cell) + 2
                for r in 0..<rows {
                    for c in 0..<cols {
                        let x = CGFloat(c) * cell - CGFloat(r % 2) * cell / 2
                        let y = CGFloat(r) * cell
                        let seed = Double(r * 31 + c * 17)
                        let wave = sin(t * 0.6 + seed) * 0.5 + 0.5
                        let alpha = 0.015 + 0.05 * wave
                        var tri = Path()
                        tri.move(to: CGPoint(x: x, y: y))
                        tri.addLine(to: CGPoint(x: x + cell, y: y))
                        tri.addLine(to: CGPoint(x: x + cell / 2, y: y + cell))
                        tri.closeSubpath()
                        context.fill(tri, with: .color(.white.opacity(alpha)))
                    }
                }

                guard bubbles else { return }
                // Do the math in Double so the type checker never has to juggle CGFloat conversions.
                let width = Double(size.width), height = Double(size.height)
                for i in 0..<14 {
                    let seed = Double(i) * 12.9898
                    let speed: Double = 18 + (sin(seed) * 0.5 + 0.5) * 30
                    let x: Double = (sin(seed * 3.1) * 0.5 + 0.5) * width + sin(t * 1.3 + seed) * 8
                    let travel: Double = height + 40
                    let y: Double = height + 20 - (t * speed + seed * 40).truncatingRemainder(dividingBy: travel)
                    let radius: Double = 2 + (cos(seed) * 0.5 + 0.5) * 5
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.25)), lineWidth: 1.2)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Bars and badges

/// Rounded XP bar that animates when its value changes.
struct XPBar: View {
    var progress: Double
    var color: Color = Theme.accent
    var height: CGFloat = 14

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.35))
                Capsule()
                    .fill(LinearGradient(colors: [color, color.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    .frame(width: max(height, geo.size.width * CGFloat(min(max(progress, 0), 1))))
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(0.35)).frame(height: height * 0.3).padding(.horizontal, 4).padding(.top, 2)
                    }
            }
        }
        .frame(height: height)
        .overlay(Capsule().strokeBorder(.black.opacity(0.5), lineWidth: 1.5))
        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: progress)
    }
}

struct RarityBadge: View {
    let rarity: Rarity
    var compact = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: rarity.symbol)
            if !compact { Text(rarity.title) }
        }
        .font(.system(size: compact ? 11 : 13, weight: .black, design: .rounded))
        .foregroundStyle(.black.opacity(0.8))
        .padding(.horizontal, compact ? 6 : 10)
        .padding(.vertical, 4)
        .background(Capsule().fill(rarity.gradient))
        .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 1))
    }
}

/// Diagonal light sweep for legendary cards.
struct Shimmer: ViewModifier {
    var active: Bool
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                if active {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: geo.size.width * 0.4)
                            .rotationEffect(.degrees(20))
                            .offset(x: phase * geo.size.width * 1.4)
                            .blendMode(.plusLighter)
                    }
                    .allowsHitTesting(false)
                    .onAppear {
                        withAnimation(.linear(duration: 2.2).delay(0.4).repeatForever(autoreverses: false)) { phase = 1 }
                    }
                }
            }
    }
}

extension View {
    func shimmer(_ active: Bool) -> some View { modifier(Shimmer(active: active)) }
}

// MARK: - Confetti

/// A burst of low poly confetti. Runs once from `start`.
struct ConfettiBurst: View {
    let start: Date
    var count = 70
    var colors: [Color] = [Theme.accent, .yellow, .green, .cyan, .pink, .white]

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                guard elapsed >= 0, elapsed < 4 else { return }
                for i in 0..<count {
                    let seed = Double(i) * 7.31
                    let angle = -Double.pi / 2 + (sin(seed) * 0.9)
                    let speed = 380 + (cos(seed * 1.7) * 0.5 + 0.5) * 420
                    let vx: Double = cos(angle) * speed
                    let vy: Double = sin(angle) * speed
                    let fall: Double = 0.5 * 900 * elapsed * elapsed
                    let x = CGFloat(Double(size.width) / 2 + vx * elapsed)
                    let y = CGFloat(Double(size.height) * 0.55 + vy * elapsed + fall)
                    let spin = CGFloat(elapsed * (4 + seed.truncatingRemainder(dividingBy: 5)))
                    let s = CGFloat(6 + (sin(seed * 2.3) * 0.5 + 0.5) * 6)
                    var tri = Path()
                    tri.move(to: CGPoint(x: 0, y: -s))
                    tri.addLine(to: CGPoint(x: s, y: s))
                    tri.addLine(to: CGPoint(x: -s, y: s * 0.6))
                    tri.closeSubpath()
                    let transform = CGAffineTransform(translationX: x, y: y).rotated(by: spin)
                    let fade = max(0, 1 - elapsed / 4)
                    context.fill(tri.applying(transform), with: .color(colors[i % colors.count].opacity(fade)))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}

// MARK: - Step pips

/// Level select style progress dots for the catch flow.
struct StepPips: View {
    let current: Int
    let labels: [String]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(labels.indices, id: \.self) { i in
                VStack(spacing: 2) {
                    ZStack {
                        Circle()
                            .fill(i < current ? Theme.accent : (i == current ? Color.white : Color.white.opacity(0.2)))
                            .frame(width: i == current ? 14 : 10, height: i == current ? 14 : 10)
                        if i < current {
                            Image(systemName: "checkmark")
                                .font(.system(size: 6, weight: .black))
                                .foregroundStyle(.black)
                        }
                    }
                    .frame(height: 14)
                    Text(labels[i])
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(i == current ? Color.white : Color.white.opacity(0.5))
                }
                if i < labels.count - 1 {
                    Capsule()
                        .fill(i < current ? Theme.accent : Color.white.opacity(0.2))
                        .frame(width: 14, height: 3)
                        .offset(y: -6)
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: current)
    }
}
