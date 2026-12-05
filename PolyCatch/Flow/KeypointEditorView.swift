import SwiftUI
import PolyCatchCore

/// Five dots on the photo. Auto placed, and you can drag any of them.
struct KeypointEditorView: View {
    @ObservedObject var draft: CatchDraft
    let onNext: () -> Void
    @State private var dragging: FishKeypoints.Kind?

    var body: some View {
        VStack(spacing: 12) {
            Text(Copy.keypointHint)
                .font(Theme.body(15))
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let photo = draft.workingCGImage {
                GeometryReader { geo in
                    let fit = FitGeometry(imageSize: CGSize(width: photo.width, height: photo.height), container: geo.size)
                    ZStack(alignment: .topLeading) {
                        Image(decorative: photo, scale: 1)
                            .resizable()
                            .frame(width: fit.displaySize.width, height: fit.displaySize.height)
                        outlinePath(fit: fit)
                            .stroke(Theme.accent, lineWidth: 2)
                        if let kp = draft.keypoints {
                            axisPath(kp, fit: fit)
                                .stroke(.white.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                            ForEach(FishKeypoints.Kind.allCases) { kind in
                                dot(kind, at: fit.toView(cg(kp[kind])))
                                    .gesture(
                                        DragGesture(minimumDistance: 0, coordinateSpace: .named("canvas"))
                                            .onChanged { value in
                                                dragging = kind
                                                let p = fit.toImage(value.location)
                                                let x = min(max(Double(p.x), 0), Double(photo.width))
                                                let y = min(max(Double(p.y), 0), Double(photo.height))
                                                draft.keypoints?[kind] = Point2(x, y)
                                            }
                                            .onEnded { _ in dragging = nil }
                                    )
                            }
                        }
                    }
                    .frame(width: fit.displaySize.width, height: fit.displaySize.height)
                    .coordinateSpace(.named("canvas"))
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }

            HStack(spacing: 12) {
                Button(Copy.keypointRedetect) { draft.redetectKeypoints() }
                    .buttonStyle(ChunkyButtonStyle(color: .gray.opacity(0.6)))
                Button(Copy.keypointNext, action: onNext)
                    .buttonStyle(ChunkyButtonStyle())
                    .disabled(draft.keypoints == nil)
            }
            .padding([.horizontal, .bottom])
        }
        .background(Theme.background)
        .onAppear { draft.prepareKeypoints() }
    }

    private func cg(_ p: Point2) -> CGPoint { CGPoint(x: p.x, y: p.y) }

    private func outlinePath(fit: FitGeometry) -> Path {
        Path { path in
            guard let first = draft.outline.first else { return }
            path.move(to: fit.toView(cg(first)))
            for p in draft.outline.dropFirst() { path.addLine(to: fit.toView(cg(p))) }
            path.closeSubpath()
        }
    }

    private func axisPath(_ kp: FishKeypoints, fit: FitGeometry) -> Path {
        Path { path in
            path.move(to: fit.toView(cg(kp.nose)))
            path.addLine(to: fit.toView(cg(kp.tailFork)))
            path.move(to: fit.toView(cg(kp.dorsalTop)))
            path.addLine(to: fit.toView(cg(kp.bellyBottom)))
        }
    }

    private func dot(_ kind: FishKeypoints.Kind, at p: CGPoint) -> some View {
        ZStack {
            Circle().fill(color(kind)).frame(width: 22, height: 22)
            Circle().strokeBorder(.white, lineWidth: 3).frame(width: 22, height: 22)
            if dragging == kind {
                Text(kind.label)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.black.opacity(0.7)))
                    .offset(y: -28)
                    .fixedSize()
            }
        }
        .frame(width: 44, height: 44)
        .contentShape(Circle())
        .position(p)
    }

    private func color(_ kind: FishKeypoints.Kind) -> Color {
        switch kind {
        case .nose: return .green
        case .tailFork: return .blue
        case .dorsalTop: return .orange
        case .bellyBottom: return .yellow
        case .eye: return .pink
        }
    }
}
