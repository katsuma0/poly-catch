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
                    Text(ARCaptureController.supportsDepth ? Copy.captureDepthOn : Copy.captureDepthOff)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(ARCaptureController.supportsDepth ? .green : .yellow)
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
                    if ARCaptureController.isSupported {
                        Button(action: snap) {
                            Circle()
                                .strokeBorder(.white, lineWidth: 5)
                                .background(Circle().fill(Theme.accent))
                                .frame(width: 84, height: 84)
                        }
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
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(style: StrokeStyle(lineWidth: 3, dash: [12, 8]))
            .foregroundStyle(.white.opacity(0.6))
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
