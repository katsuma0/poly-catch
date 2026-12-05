import SwiftUI

enum Theme {
    static let accent = Color(red: 1.0, green: 0.56, blue: 0.2)
    // Bright lagoon palette that matches the icon. Cute, not dark and moody.
    static let deepWater = Color(red: 0.10, green: 0.27, blue: 0.48)
    static let shallowWater = Color(red: 0.20, green: 0.52, blue: 0.70)
    static let lagoon = Color(red: 0.45, green: 0.80, blue: 0.86)
    static let blush = Color(red: 1.0, green: 0.55, blue: 0.62)
    static let card = Color.white.opacity(0.08)

    static var background: some View {
        LinearGradient(colors: [shallowWater, deepWater], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    static func title(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }

    static func body(_ size: CGFloat = 16) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }
}

/// Chunky game style button.
struct ChunkyButtonStyle: ButtonStyle {
    var color: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.body(18))
            .foregroundStyle(.white)
            .padding(.vertical, 14)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(color)
                    .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: configuration.isPressed ? 1 : 5)
            )
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.spring(response: 0.2), value: configuration.isPressed)
    }
}
