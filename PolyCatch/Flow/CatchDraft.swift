import SwiftUI
import PolyCatchCore
import CaptureStage

/// Everything collected while you log a catch, before it's saved.
@MainActor
final class CatchDraft: ObservableObject {
    // Capture
    @Published var capture: CaptureResult?
    /// Downscaled copy every pipeline stage works on.
    @Published var workingImage: RGBAImage?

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
        guard let inches = Double(cleaned), inches > 0 else { return nil }
        return UnitMath.meters(fromInches: inches)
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
    }

    /// JPEG of the original photo for the catch log.
    func photoJPEG() -> Data? {
        guard let cg = capture?.image else { return nil }
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.85)
    }

    func setMeasuredLength(meters: Double) {
        let text = String(format: "%.1f", UnitMath.inches(fromMeters: meters))
        measuredLengthText = text
        lengthInchesText = text
    }
}
