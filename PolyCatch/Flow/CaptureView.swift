import SwiftUI
import PhotosUI
import ARKit
import CaptureStage
import PolyCatchCore

/// Step one: a single side-on shot. Photo and depth are grabbed from the same
/// frame and nothing else runs, so you can release the fish right away.
struct CaptureView: View {
    let onCapture: (CaptureResult) -> Void
    let onCancel: () -> Void

    @StateObject private var controller = ARCaptureController()
    @State private var pickerItem: PhotosPickerItem?
    @State private var flash = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if ARCaptureController.isSupported {
                ARPreview(session: controller.session)
                    .ignoresSafeArea()
                guideFrame
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "camera.metering.unknown")
                        .font(.system(size: 54))
                        .foregroundStyle(Theme.accent)
                    Text(Copy.captureNoCamera)
                        .font(Theme.body())
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
            }

            if flash {
                Color.white.ignoresSafeArea().transition(.opacity)
            }

            VStack {
                HStack {
                    Button(Copy.cancel, action: onCancel)
                        .font(Theme.body())
                        .padding(10)
                        .background(Capsule().fill(.black.opacity(0.5)))
                    Spacer()
                }
                .padding()

                Text(Copy.captureHint)
                    .font(Theme.body(15))
                    .multilineTextAlignment(.center)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.5)))
                    .padding(.horizontal)
                if ARCaptureController.isSupported {
                    DepthChip(on: ARCaptureController.supportsDepth)
                        .padding(.top, 4)
                }
                Spacer()

                HStack(spacing: 30) {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label(Copy.capturePickPhoto, systemImage: "photo.on.rectangle")
                            .labelStyle(.iconOnly)
                            .font(.system(size: 26, weight: .bold))
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(.black.opacity(0.5)))
                    }
                    .buttonStyle(SquishyButtonStyle())
                    if ARCaptureController.isSupported {
                        Button(action: snap) {
                            ShutterFace()
                        }
                        .buttonStyle(ShutterButtonStyle())
                        .accessibilityLabel(Copy.captureShutter)
                    } else {
                        PhotosPicker(Copy.capturePickPhoto, selection: $pickerItem, matching: .images)
                            .buttonStyle(ChunkyButtonStyle())
                            .frame(maxWidth: 240)
                    }
                    Color.clear.frame(width: 60, height: 60)
                }
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.white)
        .onAppear { controller.start() }
        .onDisappear { controller.stop() }
        .onChange(of: pickerItem) {
            guard let item = pickerItem else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let result = PhotoImport.capture(from: data) {
                    onCapture(result)
                }
            }
        }
    }

    private var guideFrame: some View {
        GuideBrackets()
            .padding(.horizontal, 24)
            .padding(.vertical, 160)
            .allowsHitTesting(false)
    }

    private func snap() {
        let orientation = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.interfaceOrientation ?? .portrait
        guard let result = controller.capture(interfaceOrientation: orientation) else { return }
        SoundFX.shutter.play()
        Haptics.thud()
        withAnimation(.easeOut(duration: 0.1)) { flash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            flash = false
            controller.stop()
            onCapture(result)
        }
    }
}

/// Four corner brackets that breathe in and out like a target lock.
struct GuideBrackets: View {
    @State private var breathe = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let arm: CGFloat = 34
            Path { p in
                // top left
                p.move(to: CGPoint(x: 0, y: arm)); p.addLine(to: .zero); p.addLine(to: CGPoint(x: arm, y: 0))
                // top right
                p.move(to: CGPoint(x: w - arm, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: arm))
                // bottom right
                p.move(to: CGPoint(x: w, y: h - arm)); p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: w - arm, y: h))
                // bottom left
                p.move(to: CGPoint(x: arm, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.addLine(to: CGPoint(x: 0, y: h - arm))
            }
            .stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            .shadow(color: Theme.accent.opacity(0.7), radius: breathe ? 10 : 3)
            .overlay {
                Image(systemName: "fish")
                    .font(.system(size: 60, weight: .ultraLight))
                    .foregroundStyle(.white.opacity(breathe ? 0.35 : 0.15))
            }
        }
        .scaleEffect(breathe ? 1.0 : 0.96)
        .animation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true), value: breathe)
        .onAppear { breathe = true }
    }
}

/// Little status pill with a pulsing dot for the depth sensor.
struct DepthChip: View {
    let on: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(on ? Color.green : Color.yellow)
                .frame(width: 8, height: 8)
                .scaleEffect(pulse ? 1.3 : 0.8)
                .opacity(pulse ? 1 : 0.6)
                .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulse)
            Text(on ? Copy.captureDepthOn : Copy.captureDepthOff)
                .font(.footnote.weight(.bold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(.black.opacity(0.55)))
        .onAppear { pulse = true }
    }
}

/// The shutter: a spinning dashed ring around a chunky button.
struct ShutterFace: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let angle = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 8) / 8 * 360
            ZStack {
                Circle()
                    .strokeBorder(Theme.accent.opacity(0.8), style: StrokeStyle(lineWidth: 3, dash: [6, 6]))
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(angle))
                Circle()
                    .strokeBorder(.white, lineWidth: 5)
                    .background(Circle().fill(Theme.accent))
                    .frame(width: 80, height: 80)
                Image(systemName: "camera.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.black.opacity(0.75))
            }
        }
    }
}

/// Shutter squashes down when pressed and springs back.
struct ShutterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

/// Live camera feed from the AR session.
struct ARPreview: UIViewRepresentable {
    let session: ARSession

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.session = session
        view.automaticallyUpdatesLighting = false
        view.rendersCameraGrain = false
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}
