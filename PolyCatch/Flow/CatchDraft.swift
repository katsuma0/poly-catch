import SwiftUI
import PolyCatchCore
import CaptureStage
import MaskingStage
import KeypointStage
import TrophyPipeline

/// Everything collected while you log a catch, before it's saved.
@MainActor
final class CatchDraft: ObservableObject {
    // Capture
    @Published var capture: CaptureResult?
    /// Downscaled copy every pipeline stage works on.
    @Published var workingImage: RGBAImage?
    @Published private(set) var workingCGImage: CGImage?

    // Masking
    @Published private(set) var masking: MaskingResult?
    @Published private(set) var selection = MaskSelection()
    @Published private(set) var mask: BinaryMask?
    @Published private(set) var maskOverlay: CGImage?
    @Published private(set) var fishCutout: CGImage?
    private var composeTask: Task<Void, Never>?

    // Keypoints
    @Published var keypoints: FishKeypoints?
    @Published private(set) var outline: [Point2] = []

    // Details
    @Published var species: Species
    @Published var lengthInchesText: String = ""
    @Published var caughtAt: Date = .now
    @Published var lure: String = ""
    @Published var weather: String = ""
    @Published var notes: String = ""
    /// The LiDAR reading, as text. If you edit the field, it's yours now.
    @Published var measuredLengthText: String?

    init(species: Species) {
        self.species = species
    }

    /// Total length in meters from the text field, if it parses.
    var lengthMeters: Double? {
        let cleaned = lengthInchesText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value > 0 else { return nil }
        return Units.metric ? value / 100 : UnitMath.meters(fromInches: value)
    }

    var lengthWasMeasured: Bool {
        measuredLengthText != nil && measuredLengthText == lengthInchesText
    }

    var workingSize: (width: Double, height: Double) {
        guard let img = workingImage else { return (1, 1) }
        return (Double(img.width), Double(img.height))
    }

    func accept(_ result: CaptureResult) {
        capture = result
        workingImage = RGBAImage(cgImage: result.image, maxDimension: 768)
        workingCGImage = workingImage?.makeCGImage()
        masking = nil
        mask = nil
    }

    // MARK: Masking

    func runMaskingIfNeeded() async {
        guard masking == nil, let capture, let working = workingImage else { return }
        let result = await MaskingPipeline.prepare(photo: capture.image, working: working)
        masking = result
        selection = result.suggested
        recomposeMask()
    }

    func toggleRegion(at point: Point2) {
        guard let regions = masking?.regions,
              let region = MaskComposer.region(at: point, in: regions) else { return }
        selection.toggle(region)
        recomposeMask()
    }

    func resetSelection() {
        selection = masking?.suggested ?? MaskSelection()
        recomposeMask()
    }

    private func recomposeMask() {
        guard let regions = masking?.regions, let working = workingImage else { return }
        let sel = selection
        composeTask?.cancel()
        composeTask = Task { [weak self] in
            let output = await Task.detached(priority: .userInitiated) { () -> (BinaryMask, RGBAImage, RGBAImage?) in
                let mask = MaskComposer.compose(regions, selection: sel)
                let overlay = MaskRendering.overlay(regions, selection: sel, mask: mask)
                let cutout = MaskRendering.cutout(working, mask: mask)
                return (mask, overlay, cutout)
            }.value
            guard let self, !Task.isCancelled else { return }
            self.mask = output.0
            self.maskOverlay = output.1.makeCGImage()
            self.fishCutout = output.2?.makeCGImage()
            self.maskDidChange()
        }
    }

    /// A new mask means the old dots may be off. They get redone on the next screen.
    func maskDidChange() {
        keypoints = nil
        outline = []
    }

    // MARK: Keypoints

    func prepareKeypoints() {
        guard let mask else { return }
        if outline.isEmpty {
            outline = ContourTracer.simplify(ContourTracer.outline(of: mask), epsilon: 1.5)
        }
        if keypoints == nil {
            keypoints = KeypointDetector.detect(in: mask)
        }
    }

    func redetectKeypoints() {
        guard let mask else { return }
        keypoints = KeypointDetector.detect(in: mask)
    }

    // MARK: Build

    /// Runs profile, fitting, and coloring off the main thread.
    func buildTrophy() async -> TrophyBuild? {
        guard let image = workingImage, let mask, let keypoints, let length = lengthMeters else { return nil }
        let input = TrophyInput(image: image, mask: mask, keypoints: keypoints,
                                species: species, totalLengthMeters: length, style: .current)
        return await Task.detached(priority: .userInitiated) {
            TrophyBuilder.build(input)
        }.value
    }

    /// Uses LiDAR depth (if you have it) to fill in total length.
    func measureLengthIfPossible() {
        guard let kp = keypoints,
              let fork = CaptureMeasurement.forkLengthMeters(keypoints: kp, workingSize: workingSize, depth: capture?.depth)
        else { return }
        let total = fork * species.totalToForkRatio
        guard total > 0.03 && total < 2.5 else { return }
        setMeasuredLength(meters: total)
    }

    /// JPEG of the original photo for the catch log.
    func photoJPEG() -> Data? {
        guard let cg = capture?.image else { return nil }
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.85)
    }

    func setMeasuredLength(meters: Double) {
        let value = Units.metric ? meters * 100 : UnitMath.inches(fromMeters: meters)
        let text = String(format: "%.1f", value)
        measuredLengthText = text
        lengthInchesText = text
    }
}
