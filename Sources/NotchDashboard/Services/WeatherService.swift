import Foundation

// MARK: - Datentypen

struct WeatherNow: Sendable {
    let temperature: Double
    let feelsLike: Double
    let code: Int
    let isDay: Bool
    let windSpeed: Double
}

struct HourForecast: Identifiable, Sendable {
    let time: Date
    let temperature: Double
    let code: Int
    let isDay: Bool
    var id: Date { time }
}

struct DayForecast: Identifiable, Sendable {
    let date: Date
    let code: Int
    let max: Double
    let min: Double
    let precipitationChance: Int?
    var id: Date { date }
}

/// Übersetzt die WMO-Wettercodes von Open-Meteo in Text und SF-Symbol.
enum WeatherCode {
    static func description(_ code: Int) -> String {
        switch code {
        case 0: "Klar"
        case 1: "Überwiegend klar"
        case 2: "Teils bewölkt"
        case 3: "Bedeckt"
        case 45, 48: "Nebel"
        case 51, 53, 55, 56, 57: "Nieselregen"
        case 61, 63, 66: "Regen"
        case 65, 67: "Starker Regen"
        case 71, 73, 75, 77: "Schnee"
        case 80, 81, 82: "Regenschauer"
        case 85, 86: "Schneeschauer"
        case 95, 96, 99: "Gewitter"
        default: "–"
        }
    }

    static func symbol(_ code: Int, isDay: Bool = true) -> String {
        switch code {
        case 0: isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51, 53, 55, 56, 57: "cloud.drizzle.fill"
        case 61, 63, 66: "cloud.rain.fill"
        case 65, 67, 80, 81, 82: "cloud.heavyrain.fill"
        case 71, 73, 75, 77, 85, 86: "cloud.snow.fill"
        case 95, 96, 99: "cloud.bolt.rain.fill"
        default: "questionmark"
        }
    }
}

// MARK: - Service

/// Holt das Wetter von Open-Meteo (kostenlos, kein API-Key).
/// Lädt höchstens alle 30 Minuten neu, oder wenn sich der Standort ändert.
@MainActor
@Observable
final class WeatherService {
    private(set) var current: WeatherNow?
    private(set) var hours: [HourForecast] = []
    private(set) var days: [DayForecast] = []
    private(set) var lastUpdate: Date?
    private(set) var failed = false
    /// Sonnenauf- und -untergang der geladenen Tage (für die Tag/Nacht-Icons).
    private(set) var sunTimes: [SunTimes] = []

    /// Sonnenaufgang und -untergang eines Tages.
    struct SunTimes: Sendable {
        let sunrise: Date
        let sunset: Date
    }

    @ObservationIgnored private let location: LocationService
    @ObservationIgnored private var fetchedFor: Coordinate?
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var loopTask: Task<Void, Never>?

    init(location: LocationService) {
        self.location = location
    }

    /// Prüft alle 5 Minuten, ob neu geladen werden muss.
    func start() {
        loopTask?.cancel()
        loopTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshIfNeeded()
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    func refreshIfNeeded(force: Bool = false) async {
        guard let coordinate = location.coordinate, !isLoading else { return }
        let isStale = lastUpdate.map { Date.now.timeIntervalSince($0) > 30 * 60 } ?? true
        guard force || isStale || coordinate != fetchedFor else { return }

        isLoading = true
        defer { isLoading = false }
        do {
            try await load(for: coordinate)
            fetchedFor = coordinate
            lastUpdate = .now
            failed = false
        } catch {
            print("Wetter konnte nicht geladen werden: \(error)")
            failed = true
        }
    }

    // MARK: Tag oder Nacht?

    /// Ist zum Zeitpunkt `date` die Sonne oben?
    ///
    /// Wir rechnen das selbst aus Sonnenauf-/untergang aus, statt den "is_day"-Wert von
    /// Open-Meteo zu übernehmen: Der gilt nur für den Moment des Ladens. Da wir höchstens
    /// alle 30 min neu laden (und der Mac zwischendurch schlafen kann), zeigte das Icon
    /// sonst nach Sonnenuntergang manchmal noch eine Sonne.
    ///
    /// `fallback` (der Wert von Open-Meteo) wird nur genutzt, wenn für den Zeitpunkt
    /// keine Sonnenzeiten vorliegen (z. B. sehr alte Daten).
    func isDaylight(at date: Date, fallback: Bool) -> Bool {
        guard let first = sunTimes.first, let last = sunTimes.last,
              date >= first.sunrise.addingTimeInterval(-24 * 3600),
              date <= last.sunset.addingTimeInterval(24 * 3600)
        else { return fallback }
        return sunTimes.contains { date >= $0.sunrise && date < $0.sunset }
    }

    // MARK: Laden & Auswerten

    private func load(for coordinate: Coordinate) async throws {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            // Auf 2 Nachkommastellen (~1 km) gerundet – genauer muss Open-Meteo es nicht wissen.
            URLQueryItem(name: "latitude", value: String(format: "%.2f", coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", coordinate.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "4"),
            URLQueryItem(name: "forecast_hours", value: "12"),
        ]

        let (data, response) = try await URLSession.shared.data(from: components.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        let r = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)

        // Open-Meteo liefert Zeiten als Text in Ortszeit, z. B. "2026-12-02T14:00".
        let timeZone = TimeZone(secondsFromGMT: r.utcOffsetSeconds) ?? .current
        let hourFormat = Self.formatter("yyyy-MM-dd'T'HH:mm", timeZone)
        let dayFormat = Self.formatter("yyyy-MM-dd", timeZone)

        current = WeatherNow(
            temperature: r.current.temperature2m,
            feelsLike: r.current.apparentTemperature,
            code: r.current.weatherCode,
            isDay: r.current.isDay == 1,
            windSpeed: r.current.windSpeed10m
        )

        // Alle 2 Stunden eine Vorschau (ab der nächsten Stunde), max. 5 Einträge.
        hours = stride(from: 1, to: r.hourly.time.count, by: 2).prefix(5).compactMap { i in
            guard let time = hourFormat.date(from: r.hourly.time[i]) else { return nil }
            return HourForecast(time: time, temperature: r.hourly.temperature2m[i],
                                code: r.hourly.weatherCode[i], isDay: r.hourly.isDay[i] == 1)
        }

        days = r.daily.time.indices.compactMap { i in
            guard let date = dayFormat.date(from: r.daily.time[i]) else { return nil }
            return DayForecast(date: date, code: r.daily.weatherCode[i],
                               max: r.daily.temperature2mMax[i], min: r.daily.temperature2mMin[i],
                               precipitationChance: r.daily.precipitationProbabilityMax[i])
        }

        sunTimes = r.daily.time.indices.compactMap { i in
            guard let sunrise = hourFormat.date(from: r.daily.sunrise[i]),
                  let sunset = hourFormat.date(from: r.daily.sunset[i]) else { return nil }
            return SunTimes(sunrise: sunrise, sunset: sunset)
        }
    }

    private static func formatter(_ format: String, _ timeZone: TimeZone) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX") // feste Schreibweise, unabhängig von Systemsprache
        f.timeZone = timeZone
        f.dateFormat = format
        return f
    }
}

/// Aufbau der Open-Meteo-Antwort (nur die Felder, die wir brauchen).
/// Die `CodingKeys` ordnen jedem Swift-Namen den exakten JSON-Namen zu.
/// (Die automatische Umwandlung `.convertFromSnakeCase` macht aus "temperature_2m"
/// fälschlich "temperature2M" – deshalb schreiben wir die Namen explizit hin.)
private struct OpenMeteoResponse: Decodable {
    let utcOffsetSeconds: Int
    let current: Current
    let hourly: Hourly
    let daily: Daily

    enum CodingKeys: String, CodingKey {
        case utcOffsetSeconds = "utc_offset_seconds"
        case current, hourly, daily
    }

    struct Current: Decodable {
        let temperature2m: Double
        let apparentTemperature: Double
        let weatherCode: Int
        let isDay: Int
        let windSpeed10m: Double

        enum CodingKeys: String, CodingKey {
            case temperature2m = "temperature_2m"
            case apparentTemperature = "apparent_temperature"
            case weatherCode = "weather_code"
            case isDay = "is_day"
            case windSpeed10m = "wind_speed_10m"
        }
    }

    struct Hourly: Decodable {
        let time: [String]
        let temperature2m: [Double]
        let weatherCode: [Int]
        let isDay: [Int]

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case weatherCode = "weather_code"
            case isDay = "is_day"
        }
    }

    struct Daily: Decodable {
        let time: [String]
        let weatherCode: [Int]
        let temperature2mMax: [Double]
        let temperature2mMin: [Double]
        let precipitationProbabilityMax: [Int?]
        let sunrise: [String]
        let sunset: [String]

        enum CodingKeys: String, CodingKey {
            case time
            case weatherCode = "weather_code"
            case temperature2mMax = "temperature_2m_max"
            case temperature2mMin = "temperature_2m_min"
            case precipitationProbabilityMax = "precipitation_probability_max"
            case sunrise, sunset
        }
    }
}
