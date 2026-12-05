#if canImport(SceneKit) && canImport(UIKit)
import Foundation
import SceneKit
import Metal
import UIKit
import simd
import PolyCatchCore

/// Builds SceneKit scenes for the shelf, thumbnails, and USDZ export.
/// Every face gets its own vertices and a face normal, so shading is flat.
public enum TrophyScene {
    public static let fishNodeName = "fish"
    public static let spinnerNodeName = "spinner"

    /// Flat shaded geometry with one material per palette color.
    public static func geometry(for mesh: FishMesh, fallback: RGB = RGB(r: 0.6, g: 0.6, b: 0.6)) -> SCNGeometry {
        var order: [RGB] = []
        var groups: [RGB: [Int]] = [:]
        for i in mesh.triangles.indices {
            let color = i < mesh.faceColors.count ? mesh.faceColors[i] : fallback
            if groups[color] == nil { order.append(color) }
            groups[color, default: []].append(i)
        }

        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var elements: [SCNGeometryElement] = []
        var materials: [SCNMaterial] = []
        vertices.reserveCapacity(mesh.triangles.count * 3)
        normals.reserveCapacity(mesh.triangles.count * 3)

        for color in order {
            var indices: [Int32] = []
            for t in groups[color] ?? [] {
                let tri = mesh.triangles[t]
                let n = SCNVector3(mesh.faceNormal(t))
                for v in [tri.a, tri.b, tri.c] {
                    indices.append(Int32(vertices.count))
                    vertices.append(SCNVector3(mesh.positions[v]))
                    normals.append(n)
                }
            }
            elements.append(SCNGeometryElement(indices: indices, primitiveType: .triangles))
            materials.append(material(color))
        }

        let geometry = SCNGeometry(
            sources: [SCNGeometrySource(vertices: vertices), SCNGeometrySource(normals: normals)],
            elements: elements
        )
        geometry.materials = materials
        return geometry
    }

    static func material(_ color: RGB) -> SCNMaterial {
        let m = SCNMaterial()
        // Matte toy plastic: flat facets read crisply and colors stay true to the scan.
        m.lightingModel = .lambert
        m.diffuse.contents = UIColor(red: CGFloat(color.r), green: CGFloat(color.g), blue: CGFloat(color.b), alpha: 1)
        m.isDoubleSided = true
        return m
    }

    /// Fish on its pedestal. `spinning` adds a slow turntable for the shelf viewer.
    public static func makeScene(fish: FishMesh, spinning: Bool = false, background: UIColor? = nil) -> SCNScene {
        let scene = SCNScene()
        let layout = TrophyLayout.place(fish)

        let spinner = SCNNode()
        spinner.name = spinnerNodeName
        scene.rootNode.addChildNode(spinner)

        let fishNode = SCNNode(geometry: geometry(for: fish))
        fishNode.name = fishNodeName
        fishNode.simdPosition = layout.fishOffset
        spinner.addChildNode(fishNode)
        spinner.addChildNode(SCNNode(geometry: geometry(for: layout.pedestal)))

        if spinning {
            spinner.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 14)))
            // A happy little bob above the stand.
            let lift = CGFloat(fishLength(fish) * 0.03)
            let up = SCNAction.moveBy(x: 0, y: lift, z: 0, duration: 1.2)
            up.timingMode = .easeInEaseOut
            let down = up.reversed()
            let tiltUp = SCNAction.rotateBy(x: 0, y: 0, z: 0.05, duration: 1.2)
            tiltUp.timingMode = .easeInEaseOut
            fishNode.runAction(.repeatForever(.group([.sequence([up, down]), .sequence([tiltUp, tiltUp.reversed()])])))
        }

        let length = fishLength(fish)
        addLights(to: scene, scale: length)
        scene.rootNode.addChildNode(makeCamera(height: layout.totalHeight, length: length))
        scene.background.contents = background
        return scene
    }

    /// The fish alone, centered and resting on y = 0. Used for export.
    public static func makeExportScene(fish: FishMesh, withPedestal: Bool) -> SCNScene {
        let scene = SCNScene()
        if withPedestal {
            let layout = TrophyLayout.place(fish)
            let fishNode = SCNNode(geometry: geometry(for: fish))
            fishNode.name = fishNodeName
            fishNode.simdPosition = layout.fishOffset
            scene.rootNode.addChildNode(fishNode)
            scene.rootNode.addChildNode(SCNNode(geometry: geometry(for: layout.pedestal)))
        } else {
            let box = fish.boundingBox()
            let center = (box.min + box.max) / 2
            let fishNode = SCNNode(geometry: geometry(for: fish))
            fishNode.name = fishNodeName
            fishNode.simdPosition = SIMD3(-center.x, -box.min.y, -center.z)
            scene.rootNode.addChildNode(fishNode)
        }
        return scene
    }

    static func fishLength(_ fish: FishMesh) -> Float {
        let box = fish.boundingBox()
        return max(box.max.x - box.min.x, 0.05)
    }

    static func addLights(to scene: SCNScene, scale: Float) {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 520
        ambient.light?.color = UIColor(red: 0.92, green: 0.95, blue: 1.0, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 900
        key.light?.color = UIColor(red: 1.0, green: 0.96, blue: 0.9, alpha: 1)
        key.simdEulerAngles = SIMD3(-0.8, 0.5, 0)
        scene.rootNode.addChildNode(key)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 450
        fill.light?.color = UIColor(red: 0.7, green: 0.8, blue: 1, alpha: 1)
        fill.simdEulerAngles = SIMD3(-0.3, -2.2, 0)
        scene.rootNode.addChildNode(fill)

        // Rim light from behind so the silhouette pops off the background.
        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 600
        rim.light?.color = UIColor(red: 0.75, green: 0.95, blue: 1.0, alpha: 1)
        rim.simdEulerAngles = SIMD3(-0.4, .pi, 0)
        scene.rootNode.addChildNode(rim)
    }

    static func makeCamera(height: Float, length: Float) -> SCNNode {
        let node = SCNNode()
        node.name = "camera"
        let camera = SCNCamera()
        camera.fieldOfView = 40
        camera.zNear = Double(length) * 0.01
        camera.zFar = Double(length) * 50
        node.camera = camera
        node.simdPosition = SIMD3(length * 0.35, height * 0.9 + length * 0.25, length * 1.45)
        node.look(at: SCNVector3(0, height * 0.55, 0))
        return node
    }

    /// Square render of the trophy on a transparent background.
    public static func snapshot(fish: FishMesh, size: CGFloat = 512) -> UIImage? {
        let scene = makeScene(fish: fish, spinning: false, background: .clear)
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.rootNode.childNode(withName: "camera", recursively: false)
        return renderer.snapshot(atTime: 0, with: CGSize(width: size, height: size), antialiasingMode: .multisampling4X)
    }
}

/// Writes USDZ through SceneKit. Units are meters, so AR shows true size.
public enum USDZExporter {
    public enum ExportError: Error { case writeFailed }

    public static func export(fish: FishMesh, to url: URL, withPedestal: Bool = true) throws {
        let scene = TrophyScene.makeExportScene(fish: fish, withPedestal: withPedestal)
        try? FileManager.default.removeItem(at: url)
        guard scene.write(to: url, options: nil, delegate: nil, progressHandler: nil) else {
            throw ExportError.writeFailed
        }
    }
}
#endif
