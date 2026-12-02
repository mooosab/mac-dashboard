import Foundation

/// Alle verfügbaren Widgets. Die Reihenfolge hier ist die Standard-Reihenfolge.
/// In Phase 5 werden Reihenfolge und An/Aus in den Einstellungen gespeichert.
enum WidgetKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case calendar, reminders, prayer, weather, projects, exams, goals
    var id: Self { self }

    var title: String {
        switch self {
        case .calendar: "Kalender"
        case .reminders: "To-dos"
        case .prayer: "Gebetszeiten"
        case .weather: "Wetter"
        case .projects: "Projekte"
        case .exams: "Klausuren"
        case .goals: "Tagesziele"
        }
    }

    var symbol: String {
        switch self {
        case .calendar: "calendar"
        case .reminders: "checklist"
        case .prayer: "moon.stars.fill"
        case .weather: "cloud.sun.fill"
        case .projects: "folder.fill"
        case .exams: "graduationcap.fill"
        case .goals: "target"
        }
    }
}
