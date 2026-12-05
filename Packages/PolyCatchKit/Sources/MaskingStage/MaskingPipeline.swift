import Foundation
import PolyCatchCore
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Output of the masking stage before you start tapping.
public struct MaskingResult: Sendable {
    public var regions: MaskRegions
    public var suggested: MaskSelection
    /// True when Vision did the work, false when the color fallback did.
    public var usedVision: Bool

    public init(regions: MaskRegions, suggested: MaskSelection, usedVision: Bool) {
        self.regions = regions
        self.suggested = suggested
        self.usedVision = usedVision
    }

    public var initialMask: BinaryMask { MaskComposer.compose(regions, selection: suggested) }
}

public enum MaskingPipeline {
    /// Pure version for tests and the simulator: color fallback, no hand model.
    public static func prepare(working: RGBAImage, handPolygons: [[Point2]] = []) -> MaskingResult {
        let labels = FallbackSegmenter.segment(working)
        let regions = MaskRegions(labels: labels, handPolygons: handPolygons)
        return MaskingResult(regions: regions,
                             suggested: MaskComposer.suggestedSelection(for: regions, image: working),
                             usedVision: false)
    }

    #if canImport(Vision) && canImport(CoreGraphics)
    /// Vision first, color fallback if it can't run or finds nothing.
    public static func prepare(photo: CGImage, working: RGBAImage) async -> MaskingResult {
        await Task.detached(priority: .userInitiated) {
            let hands = HandRegionSuggester.handPolygons(in: photo, width: working.width, height: working.height)
            if let labels = try? VisionSegmenter.labels(for: photo, width: working.width, height: working.height) {
                let regions = MaskRegions(labels: labels, handPolygons: hands)
                return MaskingResult(regions: regions,
                                     suggested: MaskComposer.suggestedSelection(for: regions, image: working),
                                     usedVision: true)
            }
            return prepare(working: working, handPolygons: hands)
        }.value
    }
    #endif
}
