#if canImport(ARKit) && canImport(UIKit)
import ARKit
import CoreImage
import UIKit
import PolyCatchCore

/// Runs an ARKit session for the live preview and grabs photo plus depth
/// from a single ARFrame, so they line up exactly.
@MainActor
public final class ARCaptureController: NSObject, ObservableObject {
    public let session = ARSession()
    @Published public private(set) var isRunning = false

    private let ciContext = CIContext(options: nil)

    /// True if this phone can do AR at all (false in the simulator).
    public static var isSupported: Bool { ARWorldTrackingConfiguration.isSupported }

    /// True on LiDAR phones.
    public static var supportsDepth: Bool {
        ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
    }

    public override init() {
        super.init()
    }

    public func start() {
        guard Self.isSupported else { return }
        let config = ARWorldTrackingConfiguration()
        if Self.supportsDepth {
            config.frameSemantics.insert(.sceneDepth)
        }
        // Pick the sharpest video format available.
        if let best = ARWorldTrackingConfiguration.supportedVideoFormats.max(by: {
            $0.imageResolution.width * $0.imageResolution.height < $1.imageResolution.width * $1.imageResolution.height
        }) {
            config.videoFormat = best
        }
        session.run(config, options: [.resetTracking, .removeExistingAnchors])
        isRunning = true
    }

    public func stop() {
        session.pause()
        isRunning = false
    }

    /// Grabs the current frame. Cheap: it only copies pixels, no processing.
    public func capture(interfaceOrientation: UIInterfaceOrientation) -> CaptureResult? {
        guard let frame = session.currentFrame else { return nil }
        let orientation = CaptureOrientation(interfaceOrientation)
        let ciImage = CIImage(cvPixelBuffer: frame.capturedImage)
            .oriented(orientation.cgImageOrientation)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        let depth = Self.depthFrame(from: frame, orientation: orientation)
        return CaptureResult(image: cgImage, depth: depth, capturedAt: Date())
    }

    /// Copies the LiDAR depth map, blanking out low confidence pixels.
    static func depthFrame(from frame: ARFrame, orientation: CaptureOrientation) -> DepthFrame? {
        guard let sceneDepth = frame.sceneDepth else { return nil }
        let depthMap = sceneDepth.depthMap
        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }
        let w = CVPixelBufferGetWidth(depthMap)
        let h = CVPixelBufferGetHeight(depthMap)
        let rowBytes = CVPixelBufferGetBytesPerRow(depthMap)
        guard let base = CVPixelBufferGetBaseAddress(depthMap) else { return nil }

        var confidence: [UInt8]? = nil
        if let confMap = sceneDepth.confidenceMap {
            CVPixelBufferLockBaseAddress(confMap, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(confMap, .readOnly) }
            if let confBase = CVPixelBufferGetBaseAddress(confMap),
               CVPixelBufferGetWidth(confMap) == w, CVPixelBufferGetHeight(confMap) == h {
                let confRow = CVPixelBufferGetBytesPerRow(confMap)
                var values = [UInt8](repeating: 0, count: w * h)
                for y in 0..<h {
                    let row = confBase.advanced(by: y * confRow).assumingMemoryBound(to: UInt8.self)
                    for x in 0..<w { values[y * w + x] = row[x] }
                }
                confidence = values
            }
        }

        var depths = [Float](repeating: 0, count: w * h)
        for y in 0..<h {
            let row = base.advanced(by: y * rowBytes).assumingMemoryBound(to: Float32.self)
            for x in 0..<w {
                let lowConfidence = (confidence?[y * w + x] ?? 2) == 0
                depths[y * w + x] = lowConfidence ? 0 : row[x]
            }
        }

        let k = frame.camera.intrinsics
        let intrinsics = CameraIntrinsics(
            fx: Double(k.columns.0.x),
            fy: Double(k.columns.1.y),
            cx: Double(k.columns.2.x),
            cy: Double(k.columns.2.y)
        )
        let res = frame.camera.imageResolution
        return DepthFrame(width: w, height: h, depths: depths, intrinsics: intrinsics,
                          sensorWidth: Int(res.width), sensorHeight: Int(res.height),
                          orientation: orientation)
    }
}

extension CaptureOrientation {
    public init(_ interface: UIInterfaceOrientation) {
        switch interface {
        case .landscapeRight: self = .landscapeRight
        case .landscapeLeft: self = .landscapeLeft
        case .portraitUpsideDown: self = .portraitUpsideDown
        default: self = .portrait
        }
    }

    /// The EXIF style orientation that turns the sensor image upright.
    public var cgImageOrientation: CGImagePropertyOrientation {
        switch self {
        case .landscapeRight: return .up
        case .portrait: return .right
        case .landscapeLeft: return .down
        case .portraitUpsideDown: return .left
        }
    }
}
#endif
