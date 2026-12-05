import SwiftUI
import PolyCatchCore
import MaskingStage

/// Tap anything that isn't fish. Tap again to bring it back.
struct MaskEditorView: View {
    @ObservedObject var draft: CatchDraft
    let onNext: () -> Void
    @AppStorage("hint.maskTap") private var hasTapped = false
    @State private var ripples: [Ripple] = []
    @State private var cutoutBounce = false

    var body: some View {
        VStack(spacing: 12) {
            Text(Copy.maskHint)
                .font(Theme.body(15))
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let photo = draft.workingCGImage {
                GeometryReader { geo in
                    let fit = FitGeometry(imageSize: CGSize(width: photo.width, height: photo.height), container: geo.size)
                    ZStack {
                        Image(decorative: photo, scale: 1)
                            .resizable()
                        if let overlay = draft.maskOverlay {
                            Image(decorative: overlay, scale: 1)
                                .resizable()
                                .interpolation(.none)
                                .transition(.opacity)
                                .id(overlay.hashValue)
                        }
                        ForEach(ripples) { RippleView(ripple: $0) }
                    }
                    .frame(width: fit.displaySize.width, height: fit.displaySize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { location in
                        tapped(at: location, fit: fit)
                    }
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .animation(.easeInOut(duration: 0.2), value: draft.maskOverlay.map { $0.hashValue })
                }
                .overlay(alignment: .bottom) {
                    if draft.masking != nil && !hasTapped {
                        CoachBubble(text: Copy.tapHintFirst).padding(.bottom, 10)
                    }
                }
                .overlay {
                    if draft.masking == nil {
                        ScanningOverlay(label: Copy.maskWorking)
                    }
                }
            }

            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Checkerboard()
                    if let cutout = draft.fishCutout {
                        Image(decorative: cutout, scale: 1)
                            .resizable()
                            .scaledToFit()
                            .padding(6)
                            .scaleEffect(cutoutBounce ? 1.08 : 1)
                    } else if draft.masking != nil {
                        Text(Copy.maskEmpty)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                            .padding(6)
                    }
                }
                .frame(width: 150, height: 90)
                .background(RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.35)))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(alignment: .topLeading) {
                    Text(Copy.maskPreview)
                        .font(.caption2.weight(.bold))
                        .padding(4)
                }

                VStack(spacing: 8) {
                    Button(Copy.maskReset) {
                        Haptics.soft()
                        draft.resetSelection()
                    }
                    .buttonStyle(ChunkyButtonStyle(color: .gray.opacity(0.6)))
                    Button(Copy.maskNext, action: onNext)
                        .buttonStyle(ChunkyButtonStyle())
                        .disabled(draft.mask?.isEmpty ?? true)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .background(WaterBackground(bubbles: false))
        .task { await draft.runMaskingIfNeeded() }
        .onChange(of: draft.fishCutout.map { $0.hashValue }) {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.4)) { cutoutBounce = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { cutoutBounce = false }
            }
        }
    }

    private func tapped(at location: CGPoint, fit: FitGeometry) {
        let p = fit.toImage(location)
        let point = Point2(Double(p.x), Double(p.y))
        let region = draft.masking.flatMap { MaskComposer.region(at: point, in: $0.regions) }
        guard let region else {
            Haptics.warning()
            return
        }
        let removing = !draft.selection.isExcluded(region)
        if removing {
            Haptics.thud()
            SoundFX.snip.play()
        } else {
            Haptics.tap()
            SoundFX.unsnip.play()
        }
        let ripple = Ripple(point: location, color: removing ? .red : .green)
        ripples.append(ripple)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            ripples.removeAll { $0.id == ripple.id }
        }
        withAnimation { hasTapped = true }
        draft.toggleRegion(at: point)
    }
}

/// Sweeping scan line while Vision does its thing.
struct ScanningOverlay: View {
    let label: String
    @State private var sweep = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.25)
                LinearGradient(colors: [.clear, Theme.accent.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 60)
                    .offset(y: sweep ? geo.size.height / 2 : -geo.size.height / 2)
                    .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: sweep)
                Text(label)
                    .gameTitle(20)
            }
        }
        .allowsHitTesting(false)
        .onAppear { sweep = true }
    }
}
