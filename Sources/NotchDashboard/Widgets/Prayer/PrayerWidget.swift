import SwiftUI

/// Gebetszeiten-Kachel: alle Zeiten von heute, nächstes Gebet hervorgehoben.
struct PrayerWidget: View {
    @Environment(PrayerTimeService.self) private var prayer
    @Environment(LocationService.self) private var location

    var body: some View {
        WidgetTile(title: "Gebetszeiten", systemImage: "moon.stars.fill", accent: .mint) {
            if prayer.today.isEmpty {
                // Ohne Standort keine Gebetszeiten.
                if location.access == .denied {
                    PermissionPrompt(
                        message: "Für Gebetszeiten wird dein Standort benötigt – oder lege ihn in den Einstellungen manuell fest.",
                        buttonTitle: "Systemeinstellungen öffnen"
                    ) {
                        location.openPrivacySettings()
                    }
                } else {
                    EmptyHint(text: "Standort wird ermittelt…")
                }
            } else {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    content(now: context.date)
                }
            }
        }
    }

    private func content(now: Date) -> some View {
        let next = prayer.nextPrayer(after: now)

        return VStack(alignment: .leading, spacing: 3) {
            ForEach(prayer.today) { time in
                PrayerRow(time: time, isNext: time == next, isPast: time.time <= now)
            }

            // Nach Isha: Hinweis auf Fajr morgen.
            if let next, next == prayer.tomorrowFajr {
                PrayerRow(time: next, isNext: true, isPast: false, label: "Fajr (morgen)")
                    .padding(.top, 4)
            }

            Spacer(minLength: 6)

            if let next {
                HStack(spacing: 4) {
                    Text(next.prayer.name)
                        .fontWeight(.semibold)
                    Text(Countdown.until(next.time, from: now))
                        .foregroundStyle(.mint)
                }
                .font(.system(size: 12))
            }
        }
    }
}

/// Eine Zeile: Icon, Name, Uhrzeit.
private struct PrayerRow: View {
    let time: PrayerTime
    let isNext: Bool
    let isPast: Bool
    var label: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: time.prayer.symbol)
                .frame(width: 16)
                .foregroundStyle(isNext ? .mint : .white.opacity(0.6))
            Text(label ?? time.prayer.name)
            Spacer(minLength: 4)
            Text(time.time.formatted(date: .omitted, time: .shortened))
                .monospacedDigit()
        }
        .font(.system(size: 12, weight: isNext ? .semibold : .regular))
        .opacity(isPast && !isNext ? 0.4 : 1)
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(isNext ? Color.mint.opacity(0.18) : .clear,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
