import Foundation

/// How the trophy looks once it's built from your scan.
public enum TrophyStyle: String, CaseIterable, Codable, Sendable {
    /// Big eyes, rosy cheeks, a little chubbier, colors lifted. Still your fish.
    case cute
    /// Straight from the scan.
    case natural

    public var title: String {
        switch self {
        case .cute: return "Cute"
        case .natural: return "True to life"
        }
    }
}
