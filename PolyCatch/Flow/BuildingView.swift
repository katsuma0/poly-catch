import SwiftUI
import PolyCatchCore

/// Fun little wait screen while the trophy gets built.
struct BuildingView: View {
    let failed: Bool
    let onRetry: () -> Void
    @State private var index = 0
    @State private var spin = false

    var body: some View {
        ZStack {
            Theme.background
            VStack(spacing: 20) {
                if failed {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(.yellow)
                    Text(Copy.buildFailed)
                        .font(Theme.body())
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                    Button(Copy.back, action: onRetry)
                        .buttonStyle(ChunkyButtonStyle())
                        .frame(maxWidth: 220)
                } else {
                    Image(systemName: "hexagon.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(Theme.accent)
                        .rotationEffect(.degrees(spin ? 360 : 0))
                        .animation(.linear(duration: 1.2).repeatForever(autoreverses: false), value: spin)
                    Text(Copy.buildingSteps[index % Copy.buildingSteps.count])
                        .font(Theme.title(22))
                        .contentTransition(.opacity)
                }
            }
        }
        .onAppear { spin = true }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 700_000_000)
                withAnimation { index += 1 }
            }
        }
    }
}
