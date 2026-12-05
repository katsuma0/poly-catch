import SwiftUI
import PolyCatchCore

/// Everything collected while you log a catch, before it's saved.
@MainActor
final class CatchDraft: ObservableObject {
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

    func setMeasuredLength(meters: Double) {
        let text = String(format: "%.1f", UnitMath.inches(fromMeters: meters))
        measuredLengthText = text
        lengthInchesText = text
    }
}
