import SceneKit
import UIKit
import simd
import PolyCatchCore
import ExportStage

/// One fish living in the tank.
final class Swimmer {
    let id: UUID
    let node: SCNNode        // position and heading
    let body: SCNNode        // the mesh, for flips
    let length: Float
    let materials: [SCNMaterial]
    var velocity: SIMD3<Float>
    var target: SIMD3<Float>
    var retargetIn: Float = 0
    var excitedFor: Float = 0
    var wagPhase: Float = Float.random(in: 0...6)

    init(id: UUID, node: SCNNode, body: SCNNode, length: Float, materials: [SCNMaterial],
         velocity: SIMD3<Float>, target: SIMD3<Float>) {
        self.id = id
        self.node = node
        self.body = body
        self.length = length
        self.materials = materials
        self.velocity = velocity
        self.target = target
    }
}

/// The virtual tank: low poly sand, rocks, swaying weeds, bubbles, and your catches
/// swimming around at their real relative sizes. Steering runs on the render loop.
final class Aquarium: NSObject, SCNSceneRendererDelegate {
    static let swimmerPrefix = "swimmer:"

    let scene = SCNScene()
    let halfExtents: SIMD3<Float>
    private(set) var swimmers: [Swimmer] = []

    /// Called on the main thread whenever a fish eats a pellet.
    var onEat: (() -> Void)?

    private var pellets: [(node: SCNNode, age: Float)] = []
    private let lock = NSLock()
    private var pendingFeeds = 0
    private var pendingPokes: [UUID] = []
    private var lastTime: TimeInterval?
    private var rng = SystemRandomNumberGenerator()

    /// Bends the tail side to side. Mesh space has the nose at x = 0 and the tail at +x.
    private static let wagShader = """
    #pragma arguments
    float fishLength;
    float wagPhase;
    #pragma body
    float t = clamp(_geometry.position.x / max(fishLength, 0.001), 0.0, 1.25);
    float amp = fishLength * 0.07 * t * t;
    _geometry.position.z += sin(wagPhase - t * 4.0) * amp;
    """

    init(fish: [(id: UUID, mesh: FishMesh)]) {
        let lengths = fish.map { Aquarium.length(of: $0.mesh) }
        let longest = max(lengths.max() ?? 0.4, 0.3)
        let hx = max(0.8, longest * 1.9)
        halfExtents = SIMD3(hx, hx * 0.55, hx * 0.5)
        super.init()
        buildEnvironment()
        for (item, length) in zip(fish, lengths) {
            addSwimmer(id: item.id, mesh: item.mesh, length: length)
        }
    }

    // MARK: - Requests from the UI

    func feed() {
        lock.lock(); pendingFeeds += 1; lock.unlock()
    }

    func poke(_ id: UUID) {
        lock.lock(); pendingPokes.append(id); lock.unlock()
    }

    /// The fish under a hit test result, if any.
    static func swimmerID(for node: SCNNode) -> UUID? {
        var current: SCNNode? = node
        while let n = current {
            if let name = n.name, name.hasPrefix(swimmerPrefix) {
                return UUID(uuidString: String(name.dropFirst(swimmerPrefix.count)))
            }
            current = n.parent
        }
        return nil
    }

    // MARK: - Setup

    private static func length(of mesh: FishMesh) -> Float {
        let box = mesh.boundingBox()
        return max(box.max.x - box.min.x, 0.05)
    }

    private func random(_ range: ClosedRange<Float>) -> Float {
        Float.random(in: range, using: &rng)
    }

    private func randomPoint(margin: Float = 0.8) -> SIMD3<Float> {
        SIMD3(random(-halfExtents.x...halfExtents.x) * margin,
              random(-halfExtents.y...halfExtents.y) * margin,
              random(-halfExtents.z...halfExtents.z) * margin)
    }

    private func addSwimmer(id: UUID, mesh: FishMesh, length: Float) {
        let geometry = TrophyScene.geometry(for: mesh)
        for m in geometry.materials {
            m.shaderModifiers = [.geometry: Self.wagShader]
            m.setValue(NSNumber(value: length), forKey: "fishLength")
            m.setValue(NSNumber(value: 0), forKey: "wagPhase")
        }
        let box = mesh.boundingBox()
        let center = (box.min + box.max) / 2

        let body = SCNNode(geometry: geometry)
        body.simdPosition = -center
        let flipper = SCNNode()
        flipper.addChildNode(body)

        let node = SCNNode()
        node.name = Self.swimmerPrefix + id.uuidString
        node.addChildNode(flipper)
        node.simdPosition = randomPoint()
        scene.rootNode.addChildNode(node)

        let heading = simd_normalize(SIMD3<Float>(random(-1...1), 0, random(-1...1)) + SIMD3(0.01, 0, 0))
        swimmers.append(Swimmer(id: id, node: node, body: flipper, length: length, materials: geometry.materials,
                                velocity: heading * length * 0.5, target: randomPoint()))
    }

    private func buildEnvironment() {
        let hx = halfExtents.x, hy = halfExtents.y, hz = halfExtents.z
        let deep = UIColor(red: 0.03, green: 0.12, blue: 0.22, alpha: 1)

        scene.background.contents = Self.gradientImage(top: UIColor(red: 0.12, green: 0.42, blue: 0.58, alpha: 1), bottom: deep)
        scene.fogColor = deep
        scene.fogStartDistance = CGFloat(hx * 1.6)
        scene.fogEndDistance = CGFloat(hx * 5)

        // Camera
        let camera = SCNCamera()
        camera.fieldOfView = 52
        camera.zNear = 0.01
        camera.zFar = Double(hx * 10)
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.simdPosition = SIMD3(0, hy * 0.15, hx * 2.3)
        cameraNode.simdLook(at: SIMD3(0, -hy * 0.1, 0))
        cameraNode.name = "camera"
        scene.rootNode.addChildNode(cameraNode)

        // Lights: soft blue fill plus a sun from above that shimmers like caustics.
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 450
        ambient.light?.color = UIColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 900
        sun.light?.color = UIColor(red: 1.0, green: 0.97, blue: 0.9, alpha: 1)
        sun.eulerAngles = SCNVector3(-Float.pi / 2.4, Float.pi / 6, 0)
        sun.runAction(.repeatForever(.customAction(duration: 1) { node, _ in
            let t: Double = CACurrentMediaTime()
            let shimmer: Double = 850 + 120 * sin(t * 1.7) + 60 * sin(t * 4.3)
            node.light?.intensity = CGFloat(shimmer)
        }))
        scene.rootNode.addChildNode(sun)

        // Sand floor
        let floorY = -hy - 0.02
        let sand = SCNBox(width: CGFloat(hx * 3), height: 0.04, length: CGFloat(hz * 3), chamferRadius: 0)
        sand.firstMaterial = Self.flat(UIColor(red: 0.78, green: 0.68, blue: 0.48, alpha: 1))
        let sandNode = SCNNode(geometry: sand)
        sandNode.simdPosition = SIMD3(0, floorY - 0.02, 0)
        scene.rootNode.addChildNode(sandNode)

        // Rocks
        let rockColors = [UIColor(white: 0.45, alpha: 1), UIColor(white: 0.32, alpha: 1), UIColor(red: 0.4, green: 0.38, blue: 0.33, alpha: 1)]
        for i in 0..<7 {
            let size = CGFloat(hx * random(0.08...0.2))
            let rock = SCNPyramid(width: size, height: size * CGFloat(random(0.6...1.2)), length: size)
            rock.firstMaterial = Self.flat(rockColors[i % rockColors.count])
            let node = SCNNode(geometry: rock)
            node.simdPosition = SIMD3(random(-hx...hx) * 1.1, floorY, random(-hz...hz) * 0.9)
            node.eulerAngles.y = random(0...(2 * .pi))
            scene.rootNode.addChildNode(node)
        }

        // Weeds that sway, built from stacked segments so the sway ripples up.
        for i in 0..<9 {
            let segments = Int(random(4...7))
            let segHeight = CGFloat(hy * random(0.12...0.18))
            var parent = SCNNode()
            parent.simdPosition = SIMD3(random(-hx...hx) * 1.1, floorY, random(-hz...hz) * 0.8 - hz * 0.2)
            scene.rootNode.addChildNode(parent)
            let green = UIColor(red: 0.15, green: CGFloat(random(0.45...0.65)), blue: 0.25, alpha: 1)
            for s in 0..<segments {
                let seg = SCNBox(width: CGFloat(hx * 0.025), height: segHeight, length: CGFloat(hx * 0.01), chamferRadius: 0)
                seg.firstMaterial = Self.flat(green)
                let node = SCNNode(geometry: seg)
                node.pivot = SCNMatrix4MakeTranslation(0, -Float(segHeight) / 2, 0)
                node.position = SCNVector3(0, s == 0 ? 0 : Float(segHeight), 0)
                let swing = CGFloat(0.12 + 0.04 * Double(s))
                let duration = 1.6 + Double(i % 3) * 0.4
                node.runAction(.sequence([
                    .wait(duration: Double(s) * 0.15 + Double(i) * 0.2),
                    .repeatForever(.sequence([
                        .rotateTo(x: 0, y: 0, z: swing, duration: duration, usesShortestUnitArc: true),
                        .rotateTo(x: 0, y: 0, z: -swing, duration: duration, usesShortestUnitArc: true),
                    ])),
                ]))
                parent.addChildNode(node)
                parent = node
            }
        }

        // Bubbles
        let bubbles = SCNParticleSystem()
        bubbles.birthRate = 8
        bubbles.particleLifeSpan = 6
        bubbles.particleLifeSpanVariation = 2
        bubbles.particleSize = CGFloat(hx * 0.012)
        bubbles.particleSizeVariation = CGFloat(hx * 0.008)
        bubbles.particleVelocity = CGFloat(hy * 0.35)
        bubbles.particleVelocityVariation = CGFloat(hy * 0.1)
        bubbles.emittingDirection = SCNVector3(0, 1, 0)
        bubbles.spreadingAngle = 8
        bubbles.particleColor = UIColor(white: 1, alpha: 0.55)
        bubbles.particleImage = Self.bubbleImage()
        bubbles.emitterShape = SCNBox(width: CGFloat(hx * 2), height: 0.01, length: CGFloat(hz * 1.6), chamferRadius: 0)
        bubbles.blendMode = .additive
        let emitter = SCNNode()
        emitter.simdPosition = SIMD3(0, floorY, 0)
        emitter.addParticleSystem(bubbles)
        scene.rootNode.addChildNode(emitter)
    }

    private static func flat(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = color
        m.lightingModel = .lambert
        return m
    }

    private static func gradientImage(top: UIColor, bottom: UIColor) -> UIImage {
        let size = CGSize(width: 4, height: 256)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [top.cgColor, bottom.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
        }
    }

    private static func bubbleImage() -> UIImage {
        let size = CGSize(width: 32, height: 32)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.white.setStroke()
            ctx.cgContext.setLineWidth(3)
            ctx.cgContext.strokeEllipse(in: CGRect(x: 3, y: 3, width: 26, height: 26))
            UIColor(white: 1, alpha: 0.8).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 9, y: 8, width: 6, height: 6))
        }
    }

    // MARK: - Simulation

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = Float(min(time - (lastTime ?? time), 1.0 / 20))
        lastTime = time
        guard dt > 0 else { return }

        lock.lock()
        let feeds = pendingFeeds
        let pokes = pendingPokes
        pendingFeeds = 0
        pendingPokes = []
        lock.unlock()

        for _ in 0..<feeds { dropPellets() }
        for id in pokes { pokeSwimmer(id) }
        updatePellets(dt)
        for s in swimmers { steer(s, dt: dt) }
    }

    private func dropPellets() {
        let center = SIMD3<Float>(random(-0.6...0.6) * halfExtents.x, halfExtents.y * 1.05, random(-0.5...0.5) * halfExtents.z)
        for _ in 0..<6 {
            let pellet = SCNSphere(radius: CGFloat(halfExtents.x * 0.012))
            pellet.segmentCount = 6
            pellet.firstMaterial = Self.flat(UIColor(red: 0.85, green: 0.45, blue: 0.2, alpha: 1))
            let node = SCNNode(geometry: pellet)
            let jitter = SIMD3<Float>(random(-1...1), 0, random(-1...1))
            node.simdPosition = center + jitter * (halfExtents.x * 0.08)
            scene.rootNode.addChildNode(node)
            pellets.append((node: node, age: 0))
        }
    }

    private func updatePellets(_ dt: Float) {
        let floor = -halfExtents.y
        for i in pellets.indices.reversed() {
            pellets[i].age += dt
            var p = pellets[i].node.simdPosition
            if p.y > floor {
                p.y -= halfExtents.y * 0.12 * dt
                p.x += sin(Float(pellets[i].age) * 2 + Float(i)) * halfExtents.x * 0.01 * dt
                pellets[i].node.simdPosition = p
            }
            if pellets[i].age > 25 {
                pellets[i].node.removeFromParentNode()
                pellets.remove(at: i)
            }
        }
    }

    private func pokeSwimmer(_ id: UUID) {
        guard let s = swimmers.first(where: { $0.id == id }) else { return }
        s.excitedFor = 2.5
        s.body.runAction(.rotateBy(x: .pi * 2, y: 0, z: 0, duration: 0.6))
        s.velocity += simd_normalize(s.velocity + SIMD3(0, 0.001, 0)) * s.length * 1.5
        s.retargetIn = 0
    }

    private func steer(_ s: Swimmer, dt: Float) {
        var pos = s.node.simdPosition

        // Chase the nearest pellet if there's food, otherwise wander.
        var chasing: Int?
        var best = Float.greatestFiniteMagnitude
        for (i, pellet) in pellets.enumerated() {
            let d = simd_distance(pellet.node.simdPosition, pos)
            if d < best { best = d; chasing = i }
        }

        let cruise = max(s.length * 0.7, 0.12)
        var speed = cruise
        if let i = chasing {
            s.target = pellets[i].node.simdPosition
            speed = cruise * 2.2
            if best < max(s.length * 0.35, 0.05) {
                pellets[i].node.removeFromParentNode()
                pellets.remove(at: i)
                s.excitedFor = 2
                DispatchQueue.main.async { [weak self] in self?.onEat?() }
            }
        } else {
            s.retargetIn -= dt
            if s.retargetIn <= 0 || simd_distance(s.target, pos) < s.length * 0.6 {
                s.target = randomPoint()
                s.retargetIn = random(4...9)
            }
        }
        if s.excitedFor > 0 {
            s.excitedFor -= dt
            speed *= 1.6
        }

        // Smooth steering toward the target.
        let toTarget = s.target - pos
        let distance = simd_length(toTarget)
        if distance > 1e-4 {
            let desired = toTarget / distance * speed
            s.velocity += (desired - s.velocity) * min(1, dt * 1.4)
        }
        // Keep it mostly level, the way real fish cruise.
        let horizontal = simd_length(SIMD2(s.velocity.x, s.velocity.z))
        s.velocity.y = min(max(s.velocity.y, -horizontal * 0.4), horizontal * 0.4)

        pos += s.velocity * dt
        let limit = halfExtents
        pos = simd_clamp(pos, -limit, limit)
        s.node.simdPosition = pos

        // Face along the velocity. The mesh nose points down -x.
        let v = s.velocity
        let len = simd_length(v)
        if len > 1e-4 {
            let d = v / len
            let yaw = atan2(d.z, -d.x)
            let pitch = -asin(min(max(d.y, -1), 1))
            let goal = simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: pitch, axis: SIMD3(0, 0, 1))
            s.node.simdOrientation = simd_slerp(s.node.simdOrientation, goal, min(1, dt * 3.5))
        }

        // Tail beats faster when it's moving faster. Phase is accumulated here so
        // speed changes never make the tail jump.
        let wag = 5 + 9 * min(len / max(cruise, 0.01), 2.5) / 2.5
        s.wagPhase = (s.wagPhase + wag * dt).truncatingRemainder(dividingBy: 2 * .pi * 100)
        let phase = NSNumber(value: s.wagPhase)
        for m in s.materials { m.setValue(phase, forKey: "wagPhase") }
    }
}
