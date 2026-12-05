import Foundation
import PolyCatchCore

/// Display helpers that follow your metric setting.
extension TrophyStyle {
    /// Your pick in settings. Cute unless you've changed it.
    static var current: TrophyStyle {
        UserDefaults.standard.string(forKey: "settings.style").flatMap(TrophyStyle.init(rawValue:)) ?? .cute
    }
}

enum Units {
    static var metric: Bool { UserDefaults.standard.bool(forKey: "settings.metric") }

    static func length(_ meters: Double) -> String {
        UnitMath.lengthString(fromMeters: meters, metric: metric)
    }

    static func weight(_ kilograms: Double) -> String {
        UnitMath.weightString(fromKilograms: kilograms, metric: metric)
    }
}
