import Foundation

/// Kleine Helfer, die Zeitabstände als kurzen deutschen Text formatieren.
/// Werden von mehreren Widgets genutzt (Kalender, später Gebetszeiten, Klausuren).
enum Countdown {
    /// "in 25 min", "in 2 h 10 min", "morgen", "in 3 Tagen"
    static func until(_ date: Date, from now: Date) -> String {
        let minutes = Int((date.timeIntervalSince(now) / 60).rounded(.up))
        if minutes <= 0 { return "jetzt" }
        if minutes < 60 { return "in \(minutes) min" }

        let hours = minutes / 60
        let rest = minutes % 60
        if hours < 24 {
            return rest == 0 ? "in \(hours) h" : "in \(hours) h \(rest) min"
        }

        let days = daysBetween(now, date)
        return days == 1 ? "morgen" : "in \(days) Tagen"
    }

    /// "noch 12 min", "noch 1 h 5 min" – für laufende Termine.
    static func remaining(until end: Date, from now: Date) -> String {
        let minutes = max(Int((end.timeIntervalSince(now) / 60).rounded(.up)), 0)
        if minutes < 60 { return "noch \(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "noch \(minutes / 60) h" : "noch \(minutes / 60) h \(rest) min"
    }

    /// "gerade eben", "vor 5 min", "vor 3 h", "gestern", "vor 4 Tagen"
    static func ago(_ date: Date, from now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 2 { return "gerade eben" }
        if minutes < 60 { return "vor \(minutes) min" }
        let days = daysBetween(date, now)
        if days == 0 { return "vor \(minutes / 60) h" }
        if days == 1 { return "gestern" }
        return "vor \(days) Tagen"
    }

    /// Anzahl Kalendertage zwischen zwei Zeitpunkten (nicht 24-h-Blöcke).
    static func daysBetween(_ from: Date, _ to: Date) -> Int {
        let calendar = Calendar.current
        let a = calendar.startOfDay(for: from)
        let b = calendar.startOfDay(for: to)
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    /// "Heute", "Morgen" oder z. B. "Mittwoch, 4. Dez."
    static func dayLabel(for date: Date, now: Date) -> String {
        switch daysBetween(now, date) {
        case 0: "Heute"
        case 1: "Morgen"
        default: date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
        }
    }
}
