import Foundation
import PolyCatchCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Output of the capture stage: the upright photo plus an optional depth snapshot
/// taken in the same instant. Everything heavy happens later, so the fish can go
/// back in the water right away.
public struct CaptureResult {
    #if canImport(CoreGraphics)
    public var image: CGImage
    #endif
    public var depth: DepthFrame?
    public var capturedAt: Date

    #if canImport(CoreGraphics)
    public init(image: CGImage, depth: DepthFrame?, capturedAt: Date = Date()) {
        self.image = image
        self.depth = depth
        self.capturedAt = capturedAt
    }
    #endif

    public var hasDepth: Bool { depth != nil }
}

/// Measures fork length from keypoints once you've placed them.
public enum CaptureMeasurement {
    /// Fork length in meters, or nil when there's no usable depth.
    public static func forkLengthMeters(keypoints: FishKeypoints,
                                        workingSize: (width: Double, height: Double),
                                        depth: DepthFrame?) -> Double? {
        guard let depth else { return nil }
        return DepthMeasurement.length(from: keypoints.nose, to: keypoints.tailFork,
                                       imageSize: workingSize, frame: depth)
    }
}
