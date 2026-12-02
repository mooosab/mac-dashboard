import SwiftUI

/// Kalender-Kachel: nächster Termin groß mit Countdown, darunter die
/// weiteren Termine von heute bis in 7 Tagen, nach Tagen gruppiert.
struct CalendarWidget: View {
    @Environment(EventKitService.self) private var eventKit

    var body: some View {
        WidgetTile(title: "Kalender", systemImage: "calendar", accent: .red) {
            switch eventKit.calendarAccess {
            case .granted:
                // TimelineView zeichnet den Inhalt alle 30 s neu → Countdown bleibt aktuell.
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    content(now: context.date)
                }
            case .notAsked:
                PermissionPrompt(
                    message: "Zeige deine Termine aus Apple Kalender (inkl. Outlook).",
                    buttonTitle: "Zugriff erlauben"
                ) {
                    Task { await eventKit.requestAccess() }
                }
            case .denied:
                PermissionPrompt(
                    message: "Kein Zugriff auf den Kalender. Erlaube ihn unter Datenschutz → Kalender.",
                    buttonTitle: "Systemeinstellungen öffnen"
                ) {
                    eventKit.openPrivacySettings(for: .event)
                }
            }
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        // Nur Termine, die noch nicht vorbei sind.
        let upcoming = eventKit.events.filter { $0.end > now }
        // Hervorgehoben wird der nächste (oder gerade laufende) Termin mit Uhrzeit.
        let next = upcoming.first { !$0.isAllDay }
        let rest = upcoming.filter { $0.id != next?.id }

        if upcoming.isEmpty {
            EmptyHint(text: "Keine Termine in den nächsten 7 Tagen 🎉")
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if let next {
                    NextEventCard(event: next, now: now)
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(groupByDay(rest, now: now), id: \.day) { group in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(Countdown.dayLabel(for: group.day, now: now))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.45))
                                ForEach(group.events) { event in
                                    EventRow(event: event)
                                }
                            }
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
    }

    /// Gruppiert Termine nach Tag. Termine, die schon vor heute begonnen haben
    /// (z. B. mehrtägige), landen bei "Heute".
    private func groupByDay(_ events: [CalendarEvent], now: Date) -> [(day: Date, events: [CalendarEvent])] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let grouped = Dictionary(grouping: events) { max(calendar.startOfDay(for: $0.start), today) }
        return grouped.keys.sorted().map { day in
            // Ganztägige Termine oben, dann nach Uhrzeit.
            let sorted = grouped[day]!.sorted { a, b in
                if a.isAllDay != b.isAllDay { return a.isAllDay }
                return a.start < b.start
            }
            return (day, sorted)
        }
    }
}

/// Die hervorgehobene Karte für den nächsten Termin.
private struct NextEventCard: View {
    let event: CalendarEvent
    let now: Date

    var body: some View {
        let isRunning = event.start <= now
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(event.color)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(isRunning ? "läuft · \(Countdown.remaining(until: event.end, from: now))"
                                   : Countdown.until(event.start, from: now))
                        .foregroundStyle(event.color)
                        .fontWeight(.semibold)
                    Text("\(Countdown.dayLabel(for: event.start, now: now)), \(event.start.formatted(date: .omitted, time: .shortened))")
                        .foregroundStyle(.white.opacity(0.5))
                    if let location = event.location, !location.isEmpty {
                        Text("· \(location)")
                            .foregroundStyle(.white.opacity(0.5))
                            .lineLimit(1)
                    }
                }
                .font(.system(size: 11))
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(event.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Eine Zeile in der Terminliste.
private struct EventRow: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(event.color)
                .frame(width: 6, height: 6)
            Text(event.isAllDay ? "ganztägig" : event.start.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 58, alignment: .leading)
            Text(event.title)
                .font(.system(size: 12))
                .lineLimit(1)
        }
    }
}
