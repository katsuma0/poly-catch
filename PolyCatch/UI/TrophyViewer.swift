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
            } else {
                ProgressView()
            }
        }
        .background(
            RadialGradient(colors: [Theme.shallowWater, Theme.deepWater], center: .center, startRadius: 10, endRadius: 320)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onAppear {
            if scene == nil {
                scene = TrophyScene.makeScene(fish: mesh, spinning: true, background: .clear)
            }
        }
    }
}
