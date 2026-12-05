#if canImport(Vision) && canImport(CoreGraphics)
import Foundation
import Vision
import CoreGraphics
import CoreVideo
import PolyCatchCore

public enum MaskingError: Error {
    case noForeground
}

/// Vision powered instance segmentation (iOS 17+).
public enum VisionSegmenter {
    /// Instance labels resized to the working image size.
    public static func labels(for image: CGImage, width: Int, height: Int) throws -> LabelMap {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        guard let observation = request.results?.first else { throw MaskingError.noForeground }
        let map = labelMap(from: observation.instanceMask)
        guard !map.instanceLabels.isEmpty else { throw MaskingError.noForeground }
        return map.resized(width: width, height: height)
    }

    static func labelMap(from buffer: CVPixelBuffer) -> LabelMap {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer)
        let h = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        var labels = [UInt8](repeating: 0, count: w * h)
        if let base = CVPixelBufferGetBaseAddress(buffer) {
            for y in 0..<h {
                let row = base.advanced(by: y * rowBytes).assumingMemoryBound(to: UInt8.self)
                for x in 0..<w { labels[y * w + x] = row[x] }
            }
        }
        return LabelMap(width: w, height: h, labels: labels)
    }
}

/// Finds hands with Vision's hand pose model and turns each into a padded polygon.
public enum HandRegionSuggester {
    public static func handPolygons(in image: CGImage, width: Int, height: Int) -> [[Point2]] {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 2
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        let w = Double(width), h = Double(height)
        var polygons: [[Point2]] = []
        for observation in request.results ?? [] {
            guard let joints = try? observation.recognizedPoints(.all) else { continue }
            let points = joints.values
                .filter { $0.confidence > 0.3 }
                .map { Point2(Double($0.location.x) * w, (1 - Double($0.location.y)) * h) }
            if let polygon = polygonAroundJoints(points, imageWidth: w, imageHeight: h) {
                polygons.append(polygon)
            }
        }
        return polygons
    }

    /// Joints sit in the middle of each finger, so the hull gets padded out to
    /// cover the skin around them.
    public static func polygonAroundJoints(_ points: [Point2], imageWidth w: Double, imageHeight h: Double) -> [Point2]? {
        guard points.count >= 4 else { return nil }
        let hull = Polygon2.convexHull(points)
        guard hull.count >= 3 else { return nil }
        return Polygon2.expanded(hull, scale: 1.25, padding: min(w, h) * 0.035)
    }
}
#endif
