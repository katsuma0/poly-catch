import Foundation

/// Pinhole intrinsics for the full resolution camera image.
public struct CameraIntrinsics: Codable, Equatable, Sendable {
    public var fx: Double
    public var fy: Double
    public var cx: Double
    public var cy: Double

    public init(fx: Double, fy: Double, cx: Double, cy: Double) {
        self.fx = fx
        self.fy = fy
        self.cx = cx
        self.cy = cy
    }
}

/// How the upright photo you see relates to the camera sensor's native
/// (landscape, home button right) frame.
public enum CaptureOrientation: String, Codable, Sendable {
    /// Sensor native. The photo is not rotated.
    case landscapeRight
    /// Phone held upright. The photo is the sensor image turned 90 degrees clockwise.
    case portrait
    /// Phone turned the other way. The photo is turned 180 degrees.
    case landscapeLeft
    /// Upside down. The photo is the sensor image turned 90 degrees counter clockwise.
    case portraitUpsideDown

    /// Size of the upright photo for a given sensor size.
    public func uprightSize(sensorWidth w: Double, sensorHeight h: Double) -> (width: Double, height: Double) {
        switch self {
        case .landscapeRight, .landscapeLeft: return (w, h)
        case .portrait, .portraitUpsideDown: return (h, w)
        }
    }

    /// Maps a point in upright photo pixels back to sensor pixels.
    public func sensorPoint(fromUpright p: Point2, sensorWidth w: Double, sensorHeight h: Double) -> Point2 {
        switch self {
        case .landscapeRight:
            return p
        case .portrait:
            // upright = rotate sensor 90 cw: ux = h - sy, uy = sx
            return Point2(p.y, h - p.x)
        case .landscapeLeft:
            return Point2(w - p.x, h - p.y)
        case .portraitUpsideDown:
            // upright = rotate sensor 90 ccw: ux = sy, uy = w - sx
            return Point2(w - p.y, p.x)
        }
    }

    /// Maps a sensor pixel to the upright photo.
    public func uprightPoint(fromSensor s: Point2, sensorWidth w: Double, sensorHeight h: Double) -> Point2 {
        switch self {
        case .landscapeRight:
            return s
        case .portrait:
            return Point2(h - s.y, s.x)
        case .landscapeLeft:
            return Point2(w - s.x, h - s.y)
        case .portraitUpsideDown:
            return Point2(s.y, w - s.x)
        }
    }
}

/// A LiDAR depth snapshot taken at the same instant as the photo.
public struct DepthFrame: Codable, Equatable, Sendable {
    /// Depth map size (sensor orientation), for example 256 x 192.
    public var width: Int
    public var height: Int
    /// Meters, row major. 0 or non finite means no reading.
    public var depths: [Float]
    /// Intrinsics for the full resolution sensor image.
    public var intrinsics: CameraIntrinsics
    /// Full resolution sensor image size the intrinsics refer to.
    public var sensorWidth: Int
    public var sensorHeight: Int
    public var orientation: CaptureOrientation

    public init(width: Int, height: Int, depths: [Float], intrinsics: CameraIntrinsics,
                sensorWidth: Int, sensorHeight: Int, orientation: CaptureOrientation) {
        self.width = width
        self.height = height
        self.depths = depths
        self.intrinsics = intrinsics
        self.sensorWidth = sensorWidth
        self.sensorHeight = sensorHeight
        self.orientation = orientation
    }

    public var uprightSize: (width: Double, height: Double) {
        orientation.uprightSize(sensorWidth: Double(sensorWidth), sensorHeight: Double(sensorHeight))
    }
}

/// Real world length from a depth map and two image points.
public enum DepthMeasurement {
    /// Back projects a sensor pixel at a known depth into camera space (meters).
    public static func unproject(_ p: Point2, depth: Double, intrinsics k: CameraIntrinsics) -> SIMD3<Double> {
        SIMD3<Double>((p.x - k.cx) * depth / k.fx, (p.y - k.cy) * depth / k.fy, depth)
    }

    /// Median depth in a small window around a sensor pixel. Ignores holes.
    public static func depth(atSensor p: Point2, in frame: DepthFrame, radius: Int = 2) -> Double? {
        let sx = p.x * Double(frame.width) / Double(frame.sensorWidth)
        let sy = p.y * Double(frame.height) / Double(frame.sensorHeight)
        let cx = Int(sx.rounded(.down)), cy = Int(sy.rounded(.down))
        var values: [Float] = []
        for dy in -radius...radius {
            for dx in -radius...radius {
                let x = cx + dx, y = cy + dy
                guard x >= 0, y >= 0, x < frame.width, y < frame.height else { continue }
                let d = frame.depths[y * frame.width + x]
                if d.isFinite && d > 0.05 && d < 10 { values.append(d) }
            }
        }
        guard !values.isEmpty else { return nil }
        values.sort()
        return Double(values[values.count / 2])
    }

    /// Distance in meters between two points given in upright photo coordinates.
    ///
    /// - Parameters:
    ///   - a, b: Endpoints in upright pixels of an image of size `imageSize`.
    ///   - imageSize: Size of the image the points live in (may be a downscaled copy).
    ///   - inset: Depth is read this fraction of the way toward the other point, so a
    ///     nose sitting right on the edge doesn't read the floor behind the fish.
    public static func length(from a: Point2, to b: Point2,
                              imageSize: (width: Double, height: Double),
                              frame: DepthFrame, inset: Double = 0.06) -> Double? {
        let upright = frame.uprightSize
        let scaleX = upright.width / imageSize.width
        let scaleY = upright.height / imageSize.height
        func toSensor(_ p: Point2) -> Point2 {
            frame.orientation.sensorPoint(fromUpright: Point2(p.x * scaleX, p.y * scaleY),
                                          sensorWidth: Double(frame.sensorWidth),
                                          sensorHeight: Double(frame.sensorHeight))
        }
        let sa = toSensor(a), sb = toSensor(b)
        let sampleA = toSensor(Point2.lerp(a, b, inset))
        let sampleB = toSensor(Point2.lerp(b, a, inset))
        guard let da = depth(atSensor: sampleA, in: frame),
              let db = depth(atSensor: sampleB, in: frame) else { return nil }
        let pa = unproject(sa, depth: da, intrinsics: frame.intrinsics)
        let pb = unproject(sb, depth: db, intrinsics: frame.intrinsics)
        let d = pa - pb
        return (d.x * d.x + d.y * d.y + d.z * d.z).squareRoot()
    }
}
