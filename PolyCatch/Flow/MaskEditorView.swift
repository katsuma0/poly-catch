import SwiftUI
import PolyCatchCore
import MaskingStage

/// Tap anything that isn't fish. Tap again to bring it back.
struct MaskEditorView: View {
    @ObservedObject var draft: CatchDraft
    let onNext: () -> Void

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
                        }
                    }
                    .frame(width: fit.displaySize.width, height: fit.displaySize.height)
                    .contentShape(Rectangle())
                    .onTapGesture(coordinateSpace: .local) { location in
                        let p = fit.toImage(location)
                        draft.toggleRegion(at: Point2(Double(p.x), Double(p.y)))
                    }
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
                .overlay {
                    if draft.masking == nil {
                        ProgressView(Copy.maskWorking)
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.6)))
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
                    Button(Copy.maskReset) { draft.resetSelection() }
                        .buttonStyle(ChunkyButtonStyle(color: .gray.opacity(0.6)))
                    Button(Copy.maskNext, action: onNext)
                        .buttonStyle(ChunkyButtonStyle())
                        .disabled(draft.mask?.isEmpty ?? true)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .background(Theme.background)
        .task { await draft.runMaskingIfNeeded() }
    }
}
