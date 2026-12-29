import Foundation

/// College Park campus weather snapshot fetched from Open-Meteo (no API key required).
struct CampusWeather: Codable, Equatable, Sendable {
    static let endpoint = URL(
        string:
            "https://api.open-meteo.com/v1/forecast?latitude=38.9869&longitude=-76.9426&current=temperature_2m,weather_code&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code&temperature_unit=celsius&timezone=America/New_York&forecast_days=1"
    )!

    /// Campus day, "yyyy-MM-dd".
    let day: String
    let fetchedAt: Date
    let currentCelsius: Double
    let highCelsius: Double
    let lowCelsius: Double
    let precipitationChance: Int?
    /// WMO weather interpretation code.
    let weatherCode: Int

    func isForToday(at now: Date = .now) -> Bool {
        day == AcademicTerm.day(now)
    }

    func isFresh(at now: Date = .now) -> Bool {
        isForToday(at: now) && now.timeIntervalSince(fetchedAt) < 3600
    }

    var symbol: String {
        switch weatherCode {
        case 0: "sun.max.fill"
        case 1, 2: "cloud.sun.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51, 53, 55, 56, 57: "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67, 80, 81, 82: "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: "cloud.snow.fill"
        case 95, 96, 99: "cloud.bolt.rain.fill"
        default: "cloud.fill"
        }
    }

    var condition: String {
        switch weatherCode {
        case 0: String(localized: "Clear")
        case 1, 2: String(localized: "Partly Cloudy")
        case 3: String(localized: "Cloudy")
        case 45, 48: String(localized: "Fog")
        case 51, 53, 55, 56, 57: String(localized: "Drizzle")
        case 61, 63, 65, 66, 67, 80, 81, 82: String(localized: "Rain")
        case 71, 73, 75, 77, 85, 86: String(localized: "Snow")
        case 95, 96, 99: String(localized: "Thunderstorm")
        default: String(localized: "Cloudy")
        }
    }

    func temperatureText(_ celsius: Double, locale: Locale = .autoupdatingCurrent) -> String {
        let format = Measurement<UnitTemperature>.FormatStyle(
            width: .abbreviated,
            locale: locale,
            usage: .weather,
            numberFormatStyle: .number.precision(.fractionLength(0)))
        return Measurement(value: celsius, unit: UnitTemperature.celsius).formatted(format)
    }

    private struct Wire: Decodable {
        struct Current: Decodable {
            let temperature: Double
            let weatherCode: Int

            enum CodingKeys: String, CodingKey {
                case temperature = "temperature_2m"
                case weatherCode = "weather_code"
            }
        }
        struct Daily: Decodable {
            let time: [String]
            let high: [Double]
            let low: [Double]
            let precipitationChance: [Int?]?
            let weatherCode: [Int]?

            enum CodingKeys: String, CodingKey {
                case time
                case high = "temperature_2m_max"
                case low = "temperature_2m_min"
                case precipitationChance = "precipitation_probability_max"
                case weatherCode = "weather_code"
            }
        }
        let current: Current
        let daily: Daily
    }

    static func parse(_ data: Data, fetchedAt: Date = .now) throws -> CampusWeather {
        let wire = try JSONDecoder().decode(Wire.self, from: data)
        guard let day = wire.daily.time.first,
            let high = wire.daily.high.first,
            let low = wire.daily.low.first
        else {
            throw URLError(.cannotParseResponse)
        }
        let precip = wire.daily.precipitationChance?.first ?? nil
        return CampusWeather(
            day: day,
            fetchedAt: fetchedAt,
            currentCelsius: wire.current.temperature,
            highCelsius: high,
            lowCelsius: low,
            precipitationChance: precip,
            weatherCode: wire.current.weatherCode)
    }

    static func fetch(now: Date = .now) async -> CampusWeather? {
        guard let data = try? await FeedFetcher.download(endpoint, timeout: 8) else { return nil }
        return try? parse(data, fetchedAt: now)
    }
}
