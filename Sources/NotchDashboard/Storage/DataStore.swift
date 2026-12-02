import SwiftUI

// MARK: - Datentypen

/// Status eines eigenen Projekts.
enum ProjectStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case active, planned, paused, done
    var id: Self { self }

    var label: String {
        switch self {
        case .active: "Aktiv"
        case .planned: "Geplant"
        case .paused: "Pausiert"
        case .done: "Fertig"
        }
    }

    var color: Color {
        switch self {
        case .active: .green
        case .planned: .blue
        case .paused: .orange
        case .done: .gray
        }
    }
}

/// Ein manuell angelegtes Projekt, z. B. "Praktikumsbericht".
struct ManualProject: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var name = ""
    var status: ProjectStatus = .active
    var nextStep = ""
    var deadline: Date?
    /// 0–100, nil = keine Fortschrittsanzeige
    var progress: Int?
    /// Verknüpfter Code-Ordner (aus ~/.claude/projects), nil = keiner
    var linkedPath: String?
}

/// Eine Klausur / Prüfung.
struct Exam: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var subject = ""
    /// Datum + Uhrzeit
    var date: Date = Exam.defaultDate()
    var location = ""

    /// Vorschlag für neue Klausuren: morgen, 09:00 Uhr.
    static func defaultDate() -> Date {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: .now) ?? .now
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }
}

/// Ein tägliches Ziel, z. B. "30 min Sport". Wiederholt sich jeden Tag.
///
/// Statt um 4:00 Uhr aktiv etwas zurückzusetzen, merken wir uns nur, an WELCHEM
/// "Ziel-Tag" das Ziel erledigt wurde. Ein Ziel-Tag beginnt um 4:00 Uhr morgens.
/// Ist ein neuer Ziel-Tag angebrochen, passt das gespeicherte Datum nicht mehr
/// → das Ziel gilt automatisch wieder als offen. (Funktioniert auch, wenn der Mac
/// um 4:00 Uhr aus war.)
struct DailyGoal: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var title = ""
    /// Ziel-Tag, an dem es abgehakt wurde (nil = noch nie).
    var completedForDay: Date?

    func isCompleted(at now: Date) -> Bool {
        completedForDay == Self.goalDay(for: now)
    }

    /// Uhrzeit, zu der ein neuer Ziel-Tag beginnt.
    static let resetHour = 4

    /// Der Ziel-Tag zu einem Zeitpunkt: z. B. Mittwoch 2:30 Uhr → noch Dienstag.
    static func goalDay(for date: Date) -> Date {
        let shifted = date.addingTimeInterval(-Double(resetHour) * 60 * 60)
        return Calendar.current.startOfDay(for: shifted)
    }
}

// MARK: - Speicher

/// Hält eigene Projekte und Klausuren und speichert sie als JSON in
/// ~/Library/Application Support/NotchDashboard/data.json
@MainActor
@Observable
final class DataStore {
    private(set) var projects: [ManualProject] = []
    private(set) var exams: [Exam] = []
    /// Tagesziele in der vom Nutzer gewählten Reihenfolge.
    private(set) var goals: [DailyGoal] = []

    /// So sieht die JSON-Datei aus.
    private struct FileContents: Codable {
        var projects: [ManualProject] = []
        var exams: [Exam] = []
        var goals: [DailyGoal] = []

        init(projects: [ManualProject], exams: [Exam], goals: [DailyGoal]) {
            self.projects = projects
            self.exams = exams
            self.goals = goals
        }

        /// Fehlende Bereiche (z. B. "goals" in einer älteren Datei) einfach leer lassen.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            projects = try c.decodeIfPresent([ManualProject].self, forKey: .projects) ?? []
            exams = try c.decodeIfPresent([Exam].self, forKey: .exams) ?? []
            goals = try c.decodeIfPresent([DailyGoal].self, forKey: .goals) ?? []
        }
    }

    @ObservationIgnored private let fileURL: URL = URL.applicationSupportDirectory
        .appending(path: "NotchDashboard", directoryHint: .isDirectory)
        .appending(path: "data.json")

    init() {
        load()
    }

    // MARK: Projekte

    /// Fügt ein Projekt hinzu oder ersetzt es (gleiche ID).
    func save(_ project: ManualProject) {
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            projects[index] = project
        } else {
            projects.append(project)
        }
        persist()
    }

    func deleteProject(id: UUID) {
        projects.removeAll { $0.id == id }
        persist()
    }

    /// Aktive zuerst, dann geplante, pausierte, fertige; innerhalb nach Deadline.
    var sortedProjects: [ManualProject] {
        let order = ProjectStatus.allCases
        return projects.sorted { a, b in
            let sa = order.firstIndex(of: a.status)!, sb = order.firstIndex(of: b.status)!
            if sa != sb { return sa < sb }
            return (a.deadline ?? .distantFuture) < (b.deadline ?? .distantFuture)
        }
    }

    // MARK: Klausuren

    func save(_ exam: Exam) {
        if let index = exams.firstIndex(where: { $0.id == exam.id }) {
            exams[index] = exam
        } else {
            exams.append(exam)
        }
        persist()
    }

    func deleteExam(id: UUID) {
        exams.removeAll { $0.id == id }
        persist()
    }

    /// Klausuren ab heute, nach Datum sortiert. Vergangene bleiben gespeichert, werden aber nicht gezeigt.
    func upcomingExams(now: Date) -> [Exam] {
        let today = Calendar.current.startOfDay(for: now)
        return exams.filter { $0.date >= today }.sorted { $0.date < $1.date }
    }

    // MARK: Tagesziele

    func save(_ goal: DailyGoal) {
        if let index = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[index] = goal
        } else {
            goals.append(goal)
        }
        persist()
    }

    func deleteGoal(id: UUID) {
        goals.removeAll { $0.id == id }
        persist()
    }

    /// Reihenfolge ändern (Drag & Drop in den Einstellungen).
    func moveGoals(from source: IndexSet, to destination: Int) {
        goals.move(fromOffsets: source, toOffset: destination)
        persist()
    }

    /// Abhaken bzw. Haken entfernen – gilt für den aktuellen Ziel-Tag.
    func toggleGoal(id: UUID, now: Date = .now) {
        guard let index = goals.firstIndex(where: { $0.id == id }) else { return }
        goals[index].completedForDay = goals[index].isCompleted(at: now) ? nil : DailyGoal.goalDay(for: now)
        persist()
    }

    // MARK: Datei lesen/schreiben

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return } // noch keine Datei = leer starten
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let contents = try decoder.decode(FileContents.self, from: data)
            projects = contents.projects
            exams = contents.exams
            goals = contents.goals
        } catch {
            print("data.json konnte nicht gelesen werden: \(error)")
        }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys] // gut lesbar, falls du reinschaust
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            let data = try encoder.encode(FileContents(projects: projects, exams: exams, goals: goals))
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("data.json konnte nicht gespeichert werden: \(error)")
        }
    }
}
