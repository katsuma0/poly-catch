import Foundation
import PolyCatchCore

/// Display helpers that follow your metric setting.
enum Units {
    static var metric: Bool { UserDefaults.standard.bool(forKey: "settings.metric") }

    static func length(_ meters: Double) -> String {
        UnitMath.lengthString(fromMeters: meters, metric: metric)
    }

    static func weight(_ kilograms: Double) -> String {
        UnitMath.weightString(fromKilograms: kilograms, metric: metric)
    }
}
