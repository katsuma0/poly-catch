import Foundation

/// The four species Poly Catch ships templates for.
public enum Species: String, CaseIterable, Codable, Identifiable, Sendable {
    case largemouthBass
    case northernPike
    case walleye
    case rainbowTrout

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .largemouthBass: return "Largemouth Bass"
        case .northernPike: return "Northern Pike"
        case .walleye: return "Walleye"
        case .rainbowTrout: return "Rainbow Trout"
        }
    }

    /// Short fun line shown when you pick the species.
    public var tagline: String {
        switch self {
        case .largemouthBass: return "Bucket mouth. Big attitude."
        case .northernPike: return "Watch those teeth, they're not for show."
        case .walleye: return "Glassy eyes, great fillets."
        case .rainbowTrout: return "Pretty colors, prettier fight."
        }
    }

    /// Standard weight equation coefficients: log10(W grams) = a + b * log10(TL mm).
    ///
    /// Sources (published standard weight, Ws, equations):
    /// - Largemouth bass: Henson (1991), a = -5.528, b = 3.273
    /// - Northern pike: Willis (1989), a = -5.437, b = 3.096
    /// - Walleye: Murphy et al. (1990), a = -5.453, b = 3.180
    /// - Rainbow trout (lotic): Simpkins and Hubert (1996), a = -5.023, b = 3.024
    public var weightCoefficients: (a: Double, b: Double) {
        switch self {
        case .largemouthBass: return (-5.528, 3.273)
        case .northernPike: return (-5.437, 3.096)
        case .walleye: return (-5.453, 3.180)
        case .rainbowTrout: return (-5.023, 3.024)
        }
    }

    /// Typical total length range in meters, used to sanity check measurements.
    public var plausibleLengthRange: ClosedRange<Double> {
        switch self {
        case .largemouthBass: return 0.10...0.80
        case .northernPike: return 0.20...1.40
        case .walleye: return 0.15...0.95
        case .rainbowTrout: return 0.10...1.10
        }
    }

    /// Total length divided by fork length. Your keypoints mark the fork, but
    /// length records use total length (nose to the tip of the tail).
    public var totalToForkRatio: Double {
        switch self {
        case .largemouthBass: return 1.04
        case .northernPike: return 1.06
        case .walleye: return 1.06
        case .rainbowTrout: return 1.05
        }
    }

    /// Fallback color for faces the photo can't cover.
    public var fallbackColor: RGB {
        switch self {
        case .largemouthBass: return RGB(r: 0.42, g: 0.52, b: 0.24)
        case .northernPike: return RGB(r: 0.36, g: 0.45, b: 0.26)
        case .walleye: return RGB(r: 0.62, g: 0.55, b: 0.30)
        case .rainbowTrout: return RGB(r: 0.55, g: 0.58, b: 0.52)
        }
    }
}
