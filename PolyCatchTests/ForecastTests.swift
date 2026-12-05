import XCTest
import PolyCatchCore

final class ForecastTests: XCTestCase {
    private func utcDate(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func testMoonPhaseMatchesKnownDates() {
        // Full moon 2024-01-25 17:54 UTC, new moon 2024-04-08 18:21 UTC.
        XCTAssertEqual(BiteForecast.moonPhase(at: utcDate(2024, 1, 25, 17, 54)), 0.5, accuracy: 0.03)
        let newMoon = BiteForecast.moonPhase(at: utcDate(2024, 4, 8, 18, 21))
        XCTAssertTrue(newMoon < 0.03 || newMoon > 0.97, "\(newMoon)")
        XCTAssertEqual(BiteForecast.moonName(0.5), "Full moon")
    }

    func testSunTimesForNewYorkSolstice() throws {
        let times = try XCTUnwrap(BiteForecast.sunTimes(on: utcDate(2024, 6, 21, 12), latitude: 40.7128, longitude: -74.006))
        // About 9:25 and 00:31 UTC (5:25 am and 8:31 pm local).
        XCTAssertEqual(times.sunrise.timeIntervalSince(utcDate(2024, 6, 21, 9, 25)), 0, accuracy: 5 * 60)
        XCTAssertEqual(times.sunset.timeIntervalSince(utcDate(2024, 6, 22, 0, 31)), 0, accuracy: 5 * 60)
    }

    func testPolarNightHasNoSunrise() {
        XCTAssertNil(BiteForecast.sunTimes(on: utcDate(2024, 12, 21, 12), latitude: 80, longitude: 0))
    }

    func testDawnBeatsMidday() {
        // Equator, equinox: sunrise near 06:04 UTC.
        let dawn = BiteForecast.forecast(at: utcDate(2024, 3, 20, 6, 10), latitude: 0, longitude: 0)
        let noon = BiteForecast.forecast(at: utcDate(2024, 3, 20, 12, 10), latitude: 0, longitude: 0)
        XCTAssertGreaterThan(dawn.score, noon.score)
        XCTAssertTrue(dawn.inPrimeWindow)
        XCTAssertNil(dawn.nextPrimeWindow)
        XCTAssertFalse(noon.inPrimeWindow)
        let next = try? XCTUnwrap(noon.nextPrimeWindow)
        XCTAssertNotNil(next)
        XCTAssertTrue((0...100).contains(dawn.score))
    }
}
