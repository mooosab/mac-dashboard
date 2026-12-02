import SwiftUI

/// Wetter-Kachel: aktuelle Lage, Stunden-Vorschau, nächste Tage.
struct WeatherWidget: View {
    @Environment(WeatherService.self) private var weather
    @Environment(LocationService.self) private var location

    var body: some View {
        WidgetTile(title: "Wetter", systemImage: "cloud.sun.fill", accent: .cyan) {
            if let current = weather.current {
                // Jede Minute neu zeichnen, damit das Icon bei Sonnenuntergang/-aufgang
                // sofort wechselt – auch ohne dass neue Wetterdaten geladen werden.
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    content(current, date: context.date)
                }
            } else if location.coordinate == nil {
                EmptyHint(text: location.access == .denied ? "Kein Standortzugriff" : "Standort wird ermittelt…")
            } else if weather.failed {
                VStack(alignment: .leading, spacing: 8) {
                    EmptyHint(text: "Wetter konnte nicht geladen werden")
                    Button("Erneut versuchen") {
                        Task { await weather.refreshIfNeeded(force: true) }
                    }
                    .controlSize(.small)
                }
            } else {
                EmptyHint(text: "Lädt…")
            }
        }
        // Beim Aufklappen prüfen, ob die Daten älter als 30 min sind.
        .task { await weather.refreshIfNeeded() }
    }

    /// - Parameter date: aktuelle Uhrzeit (kommt von der TimelineView)
    private func content(_ now: WeatherNow, date: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Aktuell – Tag/Nacht nach der echten Uhrzeit, nicht nach dem Ladezeitpunkt
            HStack(spacing: 10) {
                Image(systemName: WeatherCode.symbol(now.code,
                                                     isDay: weather.isDaylight(at: date, fallback: now.isDay)))
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 30))
                VStack(alignment: .leading, spacing: 1) {
                    Text(degrees(now.temperature))
                        .font(.system(size: 26, weight: .semibold))
                    Text("\(WeatherCode.description(now.code)) · gefühlt \(degrees(now.feelsLike))")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
            }

            // Nächste Stunden
            HStack(spacing: 0) {
                ForEach(weather.hours) { hour in
                    VStack(spacing: 4) {
                        Text(hour.time.formatted(.dateTime.hour(.twoDigits(amPM: .omitted))))
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.5))
                        Image(systemName: WeatherCode.symbol(hour.code,
                                                             isDay: weather.isDaylight(at: hour.time, fallback: hour.isDay)))
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 13))
                            .frame(height: 16)
                        Text(degrees(hour.temperature))
                            .font(.system(size: 11, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            // Nächste Tage
            VStack(spacing: 4) {
                ForEach(weather.days) { day in
                    HStack(spacing: 8) {
                        Text(Countdown.daysBetween(.now, day.date) == 0
                             ? "Heute" : day.date.formatted(.dateTime.weekday(.abbreviated)))
                            .frame(width: 40, alignment: .leading)
                        Image(systemName: WeatherCode.symbol(day.code))
                            .symbolRenderingMode(.multicolor)
                            .frame(width: 18)
                        if let chance = day.precipitationChance, chance >= 20 {
                            Text("\(chance) %")
                                .foregroundStyle(.cyan)
                                .font(.system(size: 10))
                        }
                        Spacer(minLength: 0)
                        Text(degrees(day.min))
                            .foregroundStyle(.white.opacity(0.5))
                        Text(degrees(day.max))
                            .frame(width: 30, alignment: .trailing)
                    }
                    .font(.system(size: 11).monospacedDigit())
                }
            }
        }
    }

    /// 3.6 → "4°"
    private func degrees(_ value: Double) -> String {
        "\(Int(value.rounded()))°"
    }
}
