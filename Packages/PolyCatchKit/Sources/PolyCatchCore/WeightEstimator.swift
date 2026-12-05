import Foundation

/// Estimates weight from length with published standard weight equations.
/// It's an estimate, not a scale. Skinny post-spawn fish and fat prespawn
/// fish will land on either side of it.
public enum WeightEstimator {
    /// Weight in grams for a total length in millimeters.
    public static func estimatedGrams(species: Species, totalLengthMM: Double) -> Double {
        guard totalLengthMM.isFinite, totalLengthMM > 0 else { return 0 }
        let c = species.weightCoefficients
        return pow(10, c.a + c.b * log10(totalLengthMM))
    }

    public static func estimatedKilograms(species: Species, lengthMeters: Double) -> Double {
        estimatedGrams(species: species, totalLengthMM: lengthMeters * 1000) / 1000
    }

    public static func estimatedPounds(species: Species, lengthMeters: Double) -> Double {
        UnitMath.pounds(fromKilograms: estimatedKilograms(species: species, lengthMeters: lengthMeters))
    }
}

public enum UnitMath {
    public static let metersPerInch = 0.0254
    public static let kilogramsPerPound = 0.45359237

    public static func inches(fromMeters m: Double) -> Double { m / metersPerInch }
    public static func meters(fromInches i: Double) -> Double { i * metersPerInch }
    public static func pounds(fromKilograms kg: Double) -> Double { kg / kilogramsPerPound }

    /// "4 lb 7 oz" style string.
    public static func poundsOunces(fromKilograms kg: Double) -> String {
        let totalOunces = Int((pounds(fromKilograms: kg) * 16).rounded())
        let lb = totalOunces / 16
        let oz = totalOunces % 16
        if lb == 0 { return "\(oz) oz" }
        return "\(lb) lb \(oz) oz"
    }

    /// "18.5 in" style string.
    public static func inchesString(fromMeters m: Double) -> String {
        String(format: "%.1f in", inches(fromMeters: m))
    }

    /// "47.0 cm" style string.
    public static func centimetersString(fromMeters m: Double) -> String {
        String(format: "%.1f cm", m * 100)
    }

    /// "850 g" under a kilo, "2.35 kg" above.
    public static func kilogramsString(fromKilograms kg: Double) -> String {
        if kg < 1 { return "\(Int((kg * 1000).rounded())) g" }
        return String(format: "%.2f kg", kg)
    }

    public static func lengthString(fromMeters m: Double, metric: Bool) -> String {
        metric ? centimetersString(fromMeters: m) : inchesString(fromMeters: m)
    }

    public static func weightString(fromKilograms kg: Double, metric: Bool) -> String {
        metric ? kilogramsString(fromKilograms: kg) : poundsOunces(fromKilograms: kg)
    }
}
