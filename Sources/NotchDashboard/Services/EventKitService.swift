import EventKit
import SwiftUI

// MARK: - Eigene, einfache Datentypen
// Wir kopieren die Daten aus EventKit in eigene kleine Structs. Vorteil:
// Die Views kennen EventKit gar nicht, und die Structs sind "Sendable"
// (dürfen sicher zwischen Threads weitergereicht werden).

/// Ein Kalendertermin.
struct CalendarEvent: Identifiable, Sendable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let location: String?
    let color: Color
}

/// Eine Erinnerung (To-do).
struct ReminderItem: Identifiable, Sendable {
    let id: String
    let title: String
    let due: Date?
    /// true, wenn die Fälligkeit eine Uhrzeit hat (nicht nur ein Datum).
    let dueHasTime: Bool
    let listColor: Color
    var isCompleted: Bool
}

/// Ob wir auf Kalender bzw. Erinnerungen zugreifen dürfen.
enum AccessState {
    case notAsked, granted, denied
}

// MARK: - Service

/// Liest Termine und Erinnerungen aus Apple Kalender / Erinnerungen
/// (inklusive eingebundener Accounts wie Outlook oder iCloud).
@MainActor
@Observable
final class EventKitService {
    private(set) var calendarAccess: AccessState
    private(set) var remindersAccess: AccessState
    /// Termine von heute bis einschließlich in 7 Tagen, sortiert.
    private(set) var events: [CalendarEvent] = []
    /// Offene Erinnerungen, sortiert nach Fälligkeit.
    private(set) var reminders: [ReminderItem] = []

    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var reloadTask: Task<Void, Never>?
    @ObservationIgnored private var changeObserver: Any?

    init() {
        calendarAccess = Self.accessState(for: .event)
        remindersAccess = Self.accessState(for: .reminder)

        // Wenn sich in Kalender.app oder Erinnerungen.app etwas ändert, neu laden.
        changeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleReload() }
        }
    }

    private static func accessState(for type: EKEntityType) -> AccessState {
        switch EKEventStore.authorizationStatus(for: type) {
        case .fullAccess: .granted
        case .notDetermined: .notAsked
        default: .denied // abgelehnt, eingeschränkt oder nur "Schreibzugriff"
        }
    }

    // MARK: Berechtigungen

    /// Fragt (falls noch nicht geschehen) nach Zugriff und lädt danach die Daten.
    func requestAccess() async {
        if calendarAccess == .notAsked {
            _ = try? await store.requestFullAccessToEvents()
            calendarAccess = Self.accessState(for: .event)
        }
        if remindersAccess == .notAsked {
            _ = try? await store.requestFullAccessToReminders()
            remindersAccess = Self.accessState(for: .reminder)
        }
        reload()
    }

    /// Öffnet die passende Seite in den Systemeinstellungen.
    func openPrivacySettings(for type: EKEntityType) {
        let anchor = type == .event ? "Privacy_Calendars" : "Privacy_Reminders"
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Laden

    func reload() {
        loadEvents()
        loadReminders()
    }

    /// Fasst mehrere schnelle Änderungen zu einem Neuladen zusammen.
    /// Die kleine Verzögerung lässt außerdem ein gerade abgehaktes To-do
    /// noch kurz sichtbar, bevor es verschwindet.
    private func scheduleReload() {
        reloadTask?.cancel()
        reloadTask = Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            reload()
        }
    }

    private func loadEvents() {
        guard calendarAccess == .granted else { events = []; return }

        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        guard let end = calendar.date(byAdding: .day, value: 8, to: start) else { return }

        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        events = store.events(matching: predicate)
            .map { event in
                CalendarEvent(
                    // Wiederkehrende Termine teilen sich die ID → Startzeit anhängen.
                    id: "\(event.eventIdentifier ?? UUID().uuidString)-\(event.startDate.timeIntervalSince1970)",
                    title: event.title ?? "Ohne Titel",
                    start: event.startDate,
                    end: event.endDate,
                    isAllDay: event.isAllDay,
                    location: event.location,
                    color: Color(cgColor: event.calendar.cgColor)
                )
            }
            .sorted { $0.start < $1.start }
    }

    private func loadReminders() {
        guard remindersAccess == .granted else { reminders = []; return }

        Self.fetchReminderItems(from: store) { [weak self] items in
            // Zurück auf den Main-Thread, bevor wir die UI-Daten ändern.
            Task { @MainActor in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    self?.reminders = Self.sorted(items)
                }
            }
        }
    }

    /// Holt die offenen Erinnerungen. EventKit ruft die Rückgabe auf einem
    /// Hintergrund-Thread auf. Deshalb ist diese Funktion `nonisolated`: Der Code
    /// darin ist NICHT an den Main-Thread gebunden. (Ohne das würde Swift 6
    /// zur Laufzeit "falscher Thread" feststellen und die App beenden.)
    nonisolated private static func fetchReminderItems(
        from store: EKEventStore,
        completion: @escaping @Sendable ([ReminderItem]) -> Void
    ) {
        let predicate = store.predicateForIncompleteReminders(
            withDueDateStarting: nil, ending: nil, calendars: nil
        )
        store.fetchReminders(matching: predicate) { result in
            let items = (result ?? []).map { reminder in
                let components = reminder.dueDateComponents
                return ReminderItem(
                    id: reminder.calendarItemIdentifier,
                    title: reminder.title ?? "Ohne Titel",
                    due: components.flatMap { Calendar.current.date(from: $0) },
                    dueHasTime: components?.hour != nil,
                    listColor: Color(cgColor: reminder.calendar.cgColor),
                    isCompleted: false
                )
            }
            completion(items)
        }
    }

    /// Fällige zuerst (nach Datum), Erinnerungen ohne Datum ans Ende.
    private static func sorted(_ items: [ReminderItem]) -> [ReminderItem] {
        items.sorted { a, b in
            switch (a.due, b.due) {
            case let (x?, y?): x < y
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): a.title.localizedStandardCompare(b.title) == .orderedAscending
            }
        }
    }

    // MARK: Abhaken

    /// Hakt eine Erinnerung ab (oder macht das rückgängig) und speichert sofort.
    func setCompleted(_ item: ReminderItem, _ completed: Bool) {
        guard let reminder = store.calendarItem(withIdentifier: item.id) as? EKReminder else { return }
        reminder.isCompleted = completed
        do {
            try store.save(reminder, commit: true)
        } catch {
            print("Erinnerung konnte nicht gespeichert werden: \(error)")
            return
        }
        // Sofort in der UI anzeigen; das Neuladen (nach EKEventStoreChanged) entfernt sie dann.
        if let index = reminders.firstIndex(where: { $0.id == item.id }) {
            withAnimation(.easeOut(duration: 0.2)) {
                reminders[index].isCompleted = completed
            }
        }
    }
}
