import SwiftUI

/// The Poly Catch mascot: a chubby low poly fish that bobs, wags, and blinks.
/// Same shape as the app icon (scripts/make_icon.py), so they always match.
struct Mascot: View {
    var size: CGFloat = 120
    var animated = true
    var color: Color = Color(red: 1.0, green: 0.62, blue: 0.27)

    private static let center = CGPoint(x: 0.50, y: 0.53)
    private static let outline: [CGPoint] = [
        .init(x: 0.15, y: 0.53), .init(x: 0.20, y: 0.38), .init(x: 0.33, y: 0.27), .init(x: 0.50, y: 0.24),
        .init(x: 0.65, y: 0.29), .init(x: 0.75, y: 0.40), .init(x: 0.77, y: 0.53), .init(x: 0.75, y: 0.66),
        .init(x: 0.65, y: 0.76), .init(x: 0.50, y: 0.81), .init(x: 0.33, y: 0.78), .init(x: 0.20, y: 0.68),
    ]
    private static let topShades: [Double] = [0.0, -0.06, 0.08, -0.1, -0.02, 0.12]
    private static let bellyShades: [Double] = [0.3, 0.24, 0.38, 0.27, 0.33, 0.22]

    var body: some View {
        Group {
            if animated {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    canvas(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            } else {
                // No TimelineView here, so ImageRenderer (brag card) gets a plain static Canvas.
                canvas(time: 0)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func canvas(time t: Double) -> some View {
        Canvas { context, canvasSize in
            draw(in: &context, size: canvasSize, time: t)
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, time t: Double) {
        let s = Double(size.width)
        let bob = sin(t * 2.2) * s * 0.03
        let tilt = sin(t * 1.1) * 0.05
        context.translateBy(x: s / 2, y: s / 2 + bob)
        context.rotate(by: .radians(tilt))
        context.translateBy(x: -s / 2, y: -s / 2)

        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        func pt(_ q: CGPoint) -> CGPoint { CGPoint(x: Double(q.x) * s, y: Double(q.y) * s) }
        func tri(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Path {
            var path = Path()
            path.move(to: a); path.addLine(to: b); path.addLine(to: c); path.closeSubpath()
            return path
        }

        // Dorsal fin
        context.fill(tri(p(0.40, 0.27), p(0.50, 0.11), p(0.60, 0.26)), with: .color(shade(-0.12)))

        // Tail, wagging around its joint
        let wag = sin(t * 6) * 0.05
        context.fill(tri(p(0.73, 0.53), p(0.91, 0.33 + wag), p(0.86, 0.53 + wag * 0.4)), with: .color(shade(-0.1)))
        context.fill(tri(p(0.73, 0.53), p(0.86, 0.53 + wag * 0.4), p(0.91, 0.73 + wag)), with: .color(shade(0.12)))

        // Body fan: warm on top, creamy belly
        let pts = Self.outline
        for i in pts.indices {
            let a = pts[i], b = pts[(i + 1) % pts.count]
            let below = (a.y + b.y) / 2 > Self.center.y + 0.02
            let amount = below ? Self.bellyShades[i % 6] : Self.topShades[i % 6]
            context.fill(tri(pt(Self.center), pt(a), pt(b)), with: .color(shade(amount)))
        }

        // Side fin flaps a little
        let flap = sin(t * 4 + 1) * 0.02
        context.fill(tri(p(0.46, 0.62), p(0.58, 0.60 + flap), p(0.53, 0.72 + flap)), with: .color(shade(-0.05)))

        // Blush
        var blush = context
        blush.addFilter(.blur(radius: s * 0.012))
        blush.fill(Path(ellipseIn: CGRect(x: (0.37 - 0.055) * s, y: (0.62 - 0.032) * s, width: 0.11 * s, height: 0.064 * s)),
                   with: .color(Color(red: 1, green: 0.45, blue: 0.52).opacity(0.6)))

        // Eye with a blink every few seconds
        let cycle = t.truncatingRemainder(dividingBy: 3.7)
        let blink = cycle < 0.12 ? max(0.08, abs(cycle - 0.06) / 0.06) : 1
        func ellipse(_ x: Double, _ y: Double, _ r: Double, _ color: Color) {
            let h = r * blink
            context.fill(Path(ellipseIn: CGRect(x: (x - r) * s, y: (y - h) * s, width: 2 * r * s, height: 2 * h * s)),
                         with: .color(color))
        }
        ellipse(0.32, 0.46, 0.095, Color(white: 0.99))
        ellipse(0.305, 0.47, 0.058, Color(red: 0.09, green: 0.1, blue: 0.14))
        if blink > 0.5 {
            ellipse(0.283, 0.438, 0.022, .white)
            ellipse(0.33, 0.495, 0.010, .white)
        }

        // Smile
        var smile = Path()
        smile.addArc(center: p(0.205, 0.555), radius: 0.035 * s, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
        context.stroke(smile, with: .color(Color(red: 0.47, green: 0.2, blue: 0.12)), lineWidth: s * 0.008)
    }

    /// Lighter for positive amounts, darker for negative.
    private func shade(_ amount: Double) -> Color {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        let k = CGFloat(amount)
        func f(_ c: CGFloat) -> Double { Double(k >= 0 ? c + (1 - c) * k : c * (1 + k)) }
        return Color(red: f(r), green: f(g), blue: f(b))
    }
}
