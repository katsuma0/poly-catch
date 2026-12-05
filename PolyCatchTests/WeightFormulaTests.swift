import XCTest
import PolyCatchCore

final class WeightFormulaTests: XCTestCase {
    func testBassStandardWeight() {
        // log10 W = -5.528 + 3.273 * log10(500) -> about 2023 g
        let grams = WeightEstimator.estimatedGrams(species: .largemouthBass, totalLengthMM: 500)
        XCTAssertEqual(grams, 2023, accuracy: 15)
    }

    func testPikeStandardWeight() {
        let grams = WeightEstimator.estimatedGrams(species: .northernPike, totalLengthMM: 800)
        XCTAssertEqual(grams, 3557, accuracy: 25)
    }

    func testWalleyeStandardWeight() {
        let grams = WeightEstimator.estimatedGrams(species: .walleye, totalLengthMM: 500)
        XCTAssertEqual(grams, 1349, accuracy: 12)
    }

    func testTroutStandardWeight() {
        let grams = WeightEstimator.estimatedGrams(species: .rainbowTrout, totalLengthMM: 400)
        XCTAssertEqual(grams, 702, accuracy: 8)
    }

    func testWeightGrowsWithLength() {
        for species in Species.allCases {
            var last = 0.0
            for mm in stride(from: 100.0, through: 1000.0, by: 50) {
                let w = WeightEstimator.estimatedGrams(species: species, totalLengthMM: mm)
                XCTAssertGreaterThan(w, last, "\(species) weight should grow with length")
                last = w
            }
        }
    }

    func testZeroAndBadLengthGiveZero() {
        XCTAssertEqual(WeightEstimator.estimatedGrams(species: .walleye, totalLengthMM: 0), 0)
        XCTAssertEqual(WeightEstimator.estimatedGrams(species: .walleye, totalLengthMM: -4), 0)
        XCTAssertEqual(WeightEstimator.estimatedGrams(species: .walleye, totalLengthMM: .nan), 0)
    }

    func testKilogramsMatchesGrams() {
        let kg = WeightEstimator.estimatedKilograms(species: .largemouthBass, lengthMeters: 0.5)
        XCTAssertEqual(kg, WeightEstimator.estimatedGrams(species: .largemouthBass, totalLengthMM: 500) / 1000, accuracy: 1e-9)
    }

    func testUnitFormatting() {
        XCTAssertEqual(UnitMath.poundsOunces(fromKilograms: UnitMath.kilogramsPerPound * 4.5), "4 lb 8 oz")
        XCTAssertEqual(UnitMath.poundsOunces(fromKilograms: UnitMath.kilogramsPerPound * 0.5), "8 oz")
        XCTAssertEqual(UnitMath.inchesString(fromMeters: 0.254), "10.0 in")
    }

    func testMetricFormatting() {
        XCTAssertEqual(UnitMath.centimetersString(fromMeters: 0.47), "47.0 cm")
        XCTAssertEqual(UnitMath.kilogramsString(fromKilograms: 0.85), "850 g")
        XCTAssertEqual(UnitMath.kilogramsString(fromKilograms: 2.5), "2.50 kg")
        XCTAssertEqual(UnitMath.lengthString(fromMeters: 0.254, metric: false), "10.0 in")
        XCTAssertEqual(UnitMath.weightString(fromKilograms: 0.85, metric: true), "850 g")
    }
}
