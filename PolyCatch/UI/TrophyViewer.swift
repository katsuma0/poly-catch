import SwiftUI
import SceneKit
import PolyCatchCore
import ExportStage

/// Spin it, pinch it, admire it.
struct TrophyViewer: View {
    let mesh: FishMesh
    @State private var scene: SCNScene?

    var body: some View {
        ZStack {
            if let scene {
                SceneView(
                    scene: scene,
                    pointOfView: scene.rootNode.childNode(withName: "camera", recursively: false),
                    options: [.allowsCameraControl]
                )
                .onTapGesture { wiggle(scene) }
            } else {
                ProgressView()
            }
        }
        .background(
            ZStack {
                RadialGradient(colors: [Theme.lagoon, Theme.shallowWater, Theme.deepWater],
                               center: .center, startRadius: 10, endRadius: 340)
                WaterBackground(bubbles: true).opacity(0.6)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityHint(Copy.viewerTapHint)
        .onChange(of: mesh) {
            scene = TrophyScene.makeScene(fish: mesh, spinning: true, background: .clear)
        }
        .onAppear {
            if scene == nil {
                scene = TrophyScene.makeScene(fish: mesh, spinning: true, background: .clear)
            }
        }
    }

    /// Tap the fish and it does a happy shimmy.
    private func wiggle(_ scene: SCNScene) {
        guard let fish = scene.rootNode.childNode(withName: TrophyScene.fishNodeName, recursively: true) else { return }
        Haptics.tap()
        SoundFX.pop.play(volume: 0.45)
        let turn = SCNAction.sequence([
            .rotateBy(x: 0, y: 0.35, z: 0, duration: 0.08),
            .rotateBy(x: 0, y: -0.7, z: 0, duration: 0.14),
            .rotateBy(x: 0, y: 0.5, z: 0, duration: 0.12),
            .rotateBy(x: 0, y: -0.15, z: 0, duration: 0.08),
        ])
        let squish = SCNAction.sequence([
            .scale(to: 1.12, duration: 0.1),
            .scale(to: 0.95, duration: 0.1),
            .scale(to: 1.0, duration: 0.12),
        ])
        fish.runAction(.group([turn, squish]), forKey: "wiggle")
    }
}
