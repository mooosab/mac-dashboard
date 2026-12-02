import SwiftUI

/// Was gerade im Panel bearbeitet wird.
enum DashboardEditor: Identifiable {
    case project(ManualProject, isNew: Bool)
    case exam(Exam, isNew: Bool)
    case goal(DailyGoal, isNew: Bool)

    var id: UUID {
        switch self {
        case let .project(p, _): p.id
        case let .exam(e, _): e.id
        case let .goal(g, _): g.id
        }
    }
}

/// Gemeinsamer Rahmen für die Editor-Karten (erscheint über den Kacheln).
private struct EditorCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
            content
        }
        .padding(18)
        .frame(width: 400)
        .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(.white.opacity(0.1)))
        .textFieldStyle(.roundedBorder)
        .font(.system(size: 12))
    }
}

/// Untere Knopfleiste: Löschen | Abbrechen, Speichern
private struct EditorButtons: View {
    let isNew: Bool
    let canSave: Bool
    let onDelete: () -> Void
    let onCancel: () -> Void
    let onSave: () -> Void

    var body: some View {
        HStack {
            if !isNew {
                Button("Löschen", role: .destructive, action: onDelete)
            }
            Spacer()
            Button("Abbrechen", action: onCancel)
            Button("Speichern", action: onSave)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction) // Enter = Speichern
                .disabled(!canSave)
        }
        .padding(.top, 4)
    }
}

// MARK: - Projekt-Editor

struct ProjectEditor: View {
    /// Arbeitskopie – wird erst beim Speichern übernommen.
    @State var draft: ManualProject
    let isNew: Bool
    let codeProjects: [CodeProject]
    let onSave: (ManualProject) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    var body: some View {
        EditorCard(title: isNew ? "Neues Projekt" : "Projekt bearbeiten") {
            TextField("Name, z. B. Praktikumsbericht", text: $draft.name)

            Picker("Status", selection: $draft.status) {
                ForEach(ProjectStatus.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            TextField("Nächster Schritt", text: $draft.nextStep)

            HStack {
                Toggle("Deadline", isOn: hasDeadline)
                Spacer()
                if let deadline = draft.deadline {
                    DatePicker("", selection: Binding(get: { deadline }, set: { draft.deadline = $0 }),
                               displayedComponents: .date)
                        .datePickerStyle(.field)
                        .labelsHidden()
                }
            }

            HStack {
                Toggle("Fortschritt", isOn: hasProgress)
                if let progress = draft.progress {
                    Slider(value: Binding(get: { Double(progress) }, set: { draft.progress = Int($0) }),
                           in: 0...100, step: 5)
                    Text("\(progress) %")
                        .monospacedDigit()
                        .frame(width: 40, alignment: .trailing)
                }
            }

            HStack {
                Picker("Code-Ordner", selection: $draft.linkedPath) {
                    Text("Keiner").tag(String?.none)
                    ForEach(linkOptions, id: \.self) { path in
                        Text(URL(fileURLWithPath: path).lastPathComponent).tag(Optional(path))
                    }
                }
                // Beliebigen Ordner verknüpfen – auch einen, in dem nie Claude Code lief.
                Button("Ordner wählen…") {
                    if let path = FolderPicker.chooseFolder() {
                        draft.linkedPath = path
                    }
                }
            }
            if let path = draft.linkedPath {
                Text(path)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            EditorButtons(
                isNew: isNew,
                canSave: !draft.name.trimmingCharacters(in: .whitespaces).isEmpty,
                onDelete: onDelete,
                onCancel: onCancel,
                onSave: { onSave(draft) }
            )
        }
    }

    /// Alle bekannten Code-Ordner (+ der aktuell verknüpfte, falls er nicht mehr gefunden wird).
    private var linkOptions: [String] {
        var paths = codeProjects.map(\.path)
        if let linked = draft.linkedPath, !paths.contains(linked) { paths.insert(linked, at: 0) }
        return paths
    }

    // Schalter für optionale Felder: an = Standardwert setzen, aus = nil.
    private var hasDeadline: Binding<Bool> {
        Binding(
            get: { draft.deadline != nil },
            set: { draft.deadline = $0 ? Calendar.current.date(byAdding: .day, value: 7, to: .now) : nil }
        )
    }

    private var hasProgress: Binding<Bool> {
        Binding(
            get: { draft.progress != nil },
            set: { draft.progress = $0 ? 0 : nil }
        )
    }
}

// MARK: - Klausur-Editor

struct ExamEditor: View {
    @State var draft: Exam
    let isNew: Bool
    let onSave: (Exam) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    var body: some View {
        EditorCard(title: isNew ? "Neue Klausur" : "Klausur bearbeiten") {
            TextField("Fach, z. B. Netzwerktechnik", text: $draft.subject)

            HStack {
                Text("Datum & Uhrzeit")
                Spacer()
                DatePicker("", selection: $draft.date, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.field)
                    .labelsHidden()
            }

            TextField("Ort (optional)", text: $draft.location)

            EditorButtons(
                isNew: isNew,
                canSave: !draft.subject.trimmingCharacters(in: .whitespaces).isEmpty,
                onDelete: onDelete,
                onCancel: onCancel,
                onSave: { onSave(draft) }
            )
        }
    }
}

// MARK: - Tagesziel-Editor

struct GoalEditor: View {
    @State var draft: DailyGoal
    let isNew: Bool
    let onSave: (DailyGoal) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    var body: some View {
        EditorCard(title: isNew ? "Neues Tagesziel" : "Tagesziel bearbeiten") {
            TextField("Ziel, z. B. 30 min Sport", text: $draft.title)

            Text("Wiederholt sich jeden Tag – um \(DailyGoal.resetHour):00 Uhr ist es wieder offen.")
                .foregroundStyle(.secondary)

            EditorButtons(
                isNew: isNew,
                canSave: !draft.title.trimmingCharacters(in: .whitespaces).isEmpty,
                onDelete: onDelete,
                onCancel: onCancel,
                onSave: { onSave(draft) }
            )
        }
    }
}
