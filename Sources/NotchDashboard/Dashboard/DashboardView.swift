import SwiftUI

/// Inhalt des aufgeklappten Panels: Kopfzeile + Widget-Kacheln (3 oder 4 pro Reihe).
struct DashboardView: View {
    let model: IslandModel

    @Environment(EventKitService.self) private var eventKit
    @Environment(DataStore.self) private var data
    @Environment(ClaudeProjectsScanner.self) private var scanner
    @Environment(SettingsStore.self) private var settings

    /// Eingeschaltete Widgets in der gewählten Reihenfolge (aus den Einstellungen).
    private var widgets: [WidgetKind] { settings.settings.enabledWidgets }

    /// Bis 6 Widgets: 3 Spalten (max. 2 Reihen). Ab 7: 4 Spalten, damit es bei
    /// 2 Reihen bleibt – 3 Reihen wären auf dem MacBook-Bildschirm zu hoch.
    static func columns(for widgetCount: Int) -> Int {
        widgetCount > 6 ? 4 : 3
    }

    static func rows(for widgetCount: Int) -> Int {
        let columns = columns(for: widgetCount)
        return (widgetCount + columns - 1) / columns
    }

    /// Gerade geöffneter Editor (nil = keiner).
    @State private var editor: DashboardEditor?

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 12) {
                header
                grid
            }
            // Kacheln abdunkeln, solange ein Editor offen ist.
            .blur(radius: editor == nil ? 0 : 3)
            .opacity(editor == nil ? 1 : 0.4)
            .allowsHitTesting(editor == nil)

            if let editor {
                editorView(editor)
                    .transition(.scale(scale: 0.95).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: editor?.id)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Bei jedem Aufklappen frische Daten holen.
        .onAppear { eventKit.reload() }
    }

    private var header: some View {
        HStack {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            Button {
                model.onOpenSettings?()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Einstellungen")
        }
    }

    /// Widgets in Reihen aufteilen; alle Reihen gleich hoch.
    @ViewBuilder
    private var grid: some View {
        let widgets = self.widgets
        let columns = Self.columns(for: widgets.count)
        let rows = stride(from: 0, to: widgets.count, by: columns).map {
            Array(widgets[$0..<min($0 + columns, widgets.count)])
        }
        if rows.isEmpty {
            EmptyHint(text: "Alle Widgets sind ausgeschaltet – Zahnrad → Widgets")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        VStack(spacing: 12) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(row) { kind in
                        widget(kind)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func widget(_ kind: WidgetKind) -> some View {
        switch kind {
        case .calendar: CalendarWidget()
        case .reminders: RemindersWidget()
        case .prayer: PrayerWidget()
        case .weather: WeatherWidget()
        case .projects: ProjectsWidget { editor = $0 }
        case .exams: ExamsWidget { editor = $0 }
        case .goals: GoalsWidget { editor = $0 }
        }
    }

    @ViewBuilder
    private func editorView(_ editor: DashboardEditor) -> some View {
        switch editor {
        case let .project(project, isNew):
            ProjectEditor(
                draft: project, isNew: isNew, codeProjects: scanner.all,
                onSave: { data.save($0); self.editor = nil },
                onDelete: { data.deleteProject(id: project.id); self.editor = nil },
                onCancel: { self.editor = nil }
            )
        case let .exam(exam, isNew):
            ExamEditor(
                draft: exam, isNew: isNew,
                onSave: { data.save($0); self.editor = nil },
                onDelete: { data.deleteExam(id: exam.id); self.editor = nil },
                onCancel: { self.editor = nil }
            )
        case let .goal(goal, isNew):
            GoalEditor(
                draft: goal, isNew: isNew,
                onSave: { data.save($0); self.editor = nil },
                onDelete: { data.deleteGoal(id: goal.id); self.editor = nil },
                onCancel: { self.editor = nil }
            )
        }
    }
}
