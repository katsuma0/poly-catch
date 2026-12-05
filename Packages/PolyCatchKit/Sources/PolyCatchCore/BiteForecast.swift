import Foundation

/// An offline guess at how good the bite is: moon phase plus dawn and dusk.
/// No network needed, so it works out on the lake with zero bars.
public struct BiteForecast: Equatable, Sendable {
    public enum Rating: Int, CaseIterable, Sendable {
        case slow, fair, good, hot

        public var title: String {
            switch self {
            case .slow: return "Slow"
            case .fair: return "Fair"
            case .good: return "Biting"
            case .hot: return "On Fire"
            }
        }

        public var blurb: String {
            switch self {
            case .slow: return "Tough bite. Slow it down and you'll still find one."
            case .fair: return "Decent odds. Work the structure."
            case .good: return "Fish are moving. Get a line wet."
            case .hot: return "This is the window. Drop everything and go."
            }
        }
    }

    /// 0...100.
    public let score: Int
    public let rating: Rating
    /// 0 new, 0.5 full.
    public let moonPhase: Double
    /// True when you're inside a dawn or dusk prime window.
    public let inPrimeWindow: Bool
    /// Start of the next dawn or dusk window, if you're not in one.
    public let nextPrimeWindow: Date?

    public var moonName: String { Self.moonName(moonPhase) }
    public var moonSymbol: String { Self.moonSymbol(moonPhase) }

    /// Length of each side of a sunrise or sunset prime window.
    static let windowHalfWidth: TimeInterval = 75 * 60

    public static func forecast(at date: Date, latitude: Double? = nil, longitude: Double? = nil,
                                calendar: Calendar = .current) -> BiteForecast {
        let phase = moonPhase(at: date)
        let events = sunEvents(around: date, latitude: latitude, longitude: longitude, calendar: calendar)

        let nearest = events.map { abs($0.date.timeIntervalSince(date)) }.min() ?? .infinity
        let twilight = max(0, 1 - nearest / (2 * 3600))
        let inWindow = nearest <= windowHalfWidth
        let lastEvent = events.filter { $0.date <= date }.max { $0.date < $1.date }
        let isNight = lastEvent?.isSunset ?? false

        let moonBoost = abs(cos(2 * Double.pi * phase))
        var raw = 35 + 20 * moonBoost + 45 * twilight
        if isNight && !inWindow { raw -= 12 }
        let score = Int(min(max(raw, 0), 100).rounded())

        let rating: Rating
        switch score {
        case 75...: rating = .hot
        case 55..<75: rating = .good
        case 40..<55: rating = .fair
        default: rating = .slow
        }

        let next: Date? = inWindow ? nil : events
            .map { $0.date.addingTimeInterval(-windowHalfWidth) }
            .filter { $0 > date }
            .min()

        return BiteForecast(score: score, rating: rating, moonPhase: phase, inPrimeWindow: inWindow, nextPrimeWindow: next)
    }

    // MARK: - Moon

    static let synodicMonth = 29.530588853
    /// A known new moon: 2000-01-06 18:14 UTC.
    static let referenceNewMoon = Date(timeIntervalSince1970: 947_182_440)

    public static func moonPhase(at date: Date) -> Double {
        let days = date.timeIntervalSince(referenceNewMoon) / 86_400
        let p = (days / synodicMonth).truncatingRemainder(dividingBy: 1)
        return p < 0 ? p + 1 : p
    }

    static func moonIndex(_ phase: Double) -> Int {
        Int((phase * 8).rounded()) % 8
    }

    public static func moonName(_ phase: Double) -> String {
        ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous",
         "Full moon", "Waning gibbous", "Last quarter", "Waning crescent"][moonIndex(phase)]
    }

    public static func moonSymbol(_ phase: Double) -> String {
        ["moonphase.new.moon", "moonphase.waxing.crescent", "moonphase.first.quarter", "moonphase.waxing.gibbous",
         "moonphase.full.moon", "moonphase.waning.gibbous", "moonphase.last.quarter", "moonphase.waning.crescent"][moonIndex(phase)]
    }

    public static var allMoonNames: [String] { (0..<8).map { moonName(Double($0) / 8) } }

    // MARK: - Sun

    struct SunEvent {
        let date: Date
        let isSunset: Bool
    }

    /// Sunrises and sunsets for yesterday, today, and tomorrow.
    static func sunEvents(around date: Date, latitude: Double?, longitude: Double?, calendar: Calendar) -> [SunEvent] {
        var out: [SunEvent] = []
        for offset in -1...1 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: date) else { continue }
            if let latitude, let longitude {
                if let times = sunTimes(on: day, latitude: latitude, longitude: longitude) {
                    out.append(SunEvent(date: times.sunrise, isSunset: false))
                    out.append(SunEvent(date: times.sunset, isSunset: true))
                }
            } else {
                // No location: assume 6:30 am and 7:30 pm local.
                let start = calendar.startOfDay(for: day)
                out.append(SunEvent(date: start.addingTimeInterval(6.5 * 3600), isSunset: false))
                out.append(SunEvent(date: start.addingTimeInterval(19.5 * 3600), isSunset: true))
            }
        }
        return out.sorted { $0.date < $1.date }
    }

    /// NOAA approximation. Returns nil during polar day or night.
    public static func sunTimes(on date: Date, latitude: Double, longitude: Double) -> (sunrise: Date, sunset: Date)? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let dayStart = utc.startOfDay(for: date)
        let dayOfYear = Double(utc.ordinality(of: .day, in: .year, for: date) ?? 1)

        let g = 2 * Double.pi / 365 * (dayOfYear - 1)
        let eqTime = 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g)
                               - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
        let decl = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) - 0.006758 * cos(2 * g)
            + 0.000907 * sin(2 * g) - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)

        let lat = latitude * Double.pi / 180
        let zenith = 90.833 * Double.pi / 180
        let cosH = cos(zenith) / (cos(lat) * cos(decl)) - tan(lat) * tan(decl)
        guard cosH >= -1, cosH <= 1 else { return nil }
        let hourAngle = acos(cosH) * 180 / Double.pi

        let riseMinutes = 720 - 4 * (longitude + hourAngle) - eqTime
        let setMinutes = 720 - 4 * (longitude - hourAngle) - eqTime
        return (dayStart.addingTimeInterval(riseMinutes * 60), dayStart.addingTimeInterval(setMinutes * 60))
    }
}
