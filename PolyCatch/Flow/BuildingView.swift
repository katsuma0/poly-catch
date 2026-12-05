import SwiftUI
import PolyCatchCore

/// Wait screen: low poly shards fly in and snap together into a fish.
struct BuildingView: View {
    let failed: Bool
    let onRetry: () -> Void
    @State private var index = 0
    @State private var start = Date()
    @State private var progress = 0.0

    var body: some View {
        ZStack {
            WaterBackground()
            VStack(spacing: 24) {
                if failed {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(.yellow)
                        .transition(.scale)
                    Text(Copy.buildFailed)
                        .font(Theme.body())
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                    Button(Copy.back, action: onRetry)
                        .buttonStyle(ChunkyButtonStyle())
                        .frame(maxWidth: 220)
                } else {
                    TimelineView(.animation) { timeline in
                        ShardFish(t: timeline.date.timeIntervalSince(start))
                    }
                    .frame(width: 260, height: 150)

                    Text(Copy.buildingSteps[index % Copy.buildingSteps.count])
                        .gameTitle(22)
                        .id(index)
                        .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity),
                                                removal: .move(edge: .top).combined(with: .opacity)))
                    XPBar(progress: progress, height: 12)
                        .frame(width: 220)
                }
            }
        }
        .onAppear {
            start = Date()
            withAnimation(.easeInOut(duration: 1.6)) { progress = 0.92 }
        }
        .task(id: failed) {
            // Only tick while building. Restarts (and stops) when `failed` flips.
            guard !failed else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 650_000_000) } catch { break }
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { index += 1 }
                Haptics.tick()
                SoundFX.tick.play(volume: 0.3)
            }
        }
    }
}

/// Triangles that tumble in from the edges and lock into a fish shape.
struct ShardFish: View {
    let t: Double

    // Fish made of triangles in a 0...1 box: body fan, tail, fin.
    static let shards: [[CGPoint]] = {
        let c = CGPoint(x: 0.45, y: 0.5)
        let rim: [CGPoint] = [
            CGPoint(x: 0.05, y: 0.5), CGPoint(x: 0.18, y: 0.28), CGPoint(x: 0.4, y: 0.18), CGPoint(x: 0.62, y: 0.24),
            CGPoint(x: 0.78, y: 0.42), CGPoint(x: 0.78, y: 0.58), CGPoint(x: 0.62, y: 0.76), CGPoint(x: 0.4, y: 0.82),
            CGPoint(x: 0.18, y: 0.72),
        ]
        var out: [[CGPoint]] = []
        for i in rim.indices { out.append([c, rim[i], rim[(i + 1) % rim.count]]) }
        out.append([CGPoint(x: 0.76, y: 0.5), CGPoint(x: 0.97, y: 0.2), CGPoint(x: 0.88, y: 0.5)])
        out.append([CGPoint(x: 0.76, y: 0.5), CGPoint(x: 0.88, y: 0.5), CGPoint(x: 0.97, y: 0.8)])
        out.append([CGPoint(x: 0.35, y: 0.2), CGPoint(x: 0.45, y: 0.02), CGPoint(x: 0.6, y: 0.23)])
        return out
    }()

    static let palette: [Color] = [
        Color(red: 1.0, green: 0.6, blue: 0.25), Color(red: 0.95, green: 0.48, blue: 0.18),
        Color(red: 1.0, green: 0.72, blue: 0.36), Color(red: 0.88, green: 0.4, blue: 0.15),
    ]

    var body: some View {
        Canvas { context, size in
            let cycle = 2.6
            let local = t.truncatingRemainder(dividingBy: cycle)
            for (i, shard) in Self.shards.enumerated() {
                let delay = Double(i) * 0.07
                let raw = min(max((local - delay) / 0.6, 0), 1)
                // Ease out back for a little snap.
                let s = 1.70158
                let k = raw - 1
                let eased = 1 + (s + 1) * k * k * k + s * k * k
                let exit = local > 2.2 ? (local - 2.2) / 0.4 : 0
                let angle = Double(i) * 2.1
                let fromX = cos(angle) * 220, fromY = sin(angle) * 160
                let dx = fromX * (1 - eased), dy = fromY * (1 - eased) - exit * 40
                let spin = (1 - eased) * (Double(i % 2 == 0 ? 1 : -1) * 3)
                var path = Path()
                let pts = shard.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                path.move(to: pts[0])
                path.addLine(to: pts[1])
                path.addLine(to: pts[2])
                path.closeSubpath()
                let center = CGPoint(x: (pts[0].x + pts[1].x + pts[2].x) / 3, y: (pts[0].y + pts[1].y + pts[2].y) / 3)
                let transform = CGAffineTransform(translationX: center.x + CGFloat(dx), y: center.y + CGFloat(dy))
                    .rotated(by: CGFloat(spin))
                    .translatedBy(x: -center.x, y: -center.y)
                let alpha = raw * max(0, 1 - exit)
                context.fill(path.applying(transform), with: .color(Self.palette[i % Self.palette.count].opacity(alpha)))
                context.stroke(path.applying(transform), with: .color(.black.opacity(0.35 * alpha)), lineWidth: 1)
            }
            // Eye pops in last.
            if local > 1.3 && local < 2.4 {
                let r: CGFloat = 6
                let eye = CGRect(x: size.width * 0.2 - r, y: size.height * 0.44 - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: eye), with: .color(.black))
            }
        }
    }
}
