import SwiftUI

/// Expanding ring where you tapped. Removes itself.
struct Ripple: Identifiable {
    let id = UUID()
    let point: CGPoint
    let color: Color
}

struct RippleView: View {
    let ripple: Ripple
    @State private var expanded = false

    var body: some View {
        Circle()
            .strokeBorder(ripple.color, lineWidth: expanded ? 1 : 5)
            .frame(width: expanded ? 90 : 10, height: expanded ? 90 : 10)
            .opacity(expanded ? 0 : 1)
            .position(ripple.point)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 0.55)) { expanded = true }
            }
    }
}

/// A speech bubble hint that bobs until you do the thing once.
struct CoachBubble: View {
    let text: String
    @State private var bob = false

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .foregroundStyle(.black)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.yellow))
            .overlay(Capsule().strokeBorder(.black.opacity(0.6), lineWidth: 2))
            .offset(y: bob ? -4 : 4)
            .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: bob)
            .onAppear { bob = true }
            .allowsHitTesting(false)
            .transition(.scale.combined(with: .opacity))
    }
}

/// Zoomed view of the photo around a point, for precise dot placement.
struct Loupe: View {
    let image: CGImage
    /// Point in image pixels.
    let center: CGPoint
    var zoom: CGFloat = 3
    var size: CGFloat = 110

    var body: some View {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        Image(decorative: image, scale: 1)
            .resizable()
            .interpolation(.none)
            .frame(width: w * zoom, height: h * zoom)
            .offset(x: (w / 2 - center.x) * zoom, y: (h / 2 - center.y) * zoom)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(.white, lineWidth: 3))
            .overlay {
                // Crosshair
                ZStack {
                    Rectangle().fill(.white).frame(width: 1.5, height: 18)
                    Rectangle().fill(.white).frame(width: 18, height: 1.5)
                }
                .shadow(color: .black, radius: 1)
            }
            .shadow(color: .black.opacity(0.5), radius: 8, y: 4)
            .allowsHitTesting(false)
    }
}
