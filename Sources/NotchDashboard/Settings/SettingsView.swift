import SwiftUI

/// Das Einstellungsfenster mit einem Tab pro Bereich.
struct SettingsView: View {
    var body: some View {
        TabView {
            AppearanceSettings()
                .tabItem { Label("Allgemein", systemImage: "gearshape") }
            WidgetSettings()
                .tabItem { Label("Widgets", systemImage: "square.grid.2x2") }
            LocationSettings()
                .tabItem { Label("Standort", systemImage: "location") }
            PrayerSettingsView()
                .tabItem { Label("Gebetszeiten", systemImage: "moon.stars") }
            ProjectSettings()
                .tabItem { Label("Projekte", systemImage: "folder") }
            ExamSettings()
                .tabItem { Label("Klausuren", systemImage: "graduationcap") }
            GoalSettings()
                .tabItem { Label("Tagesziele", systemImage: "target") }
        }
        .frame(width: 680, height: 540)
    }
}

// MARK: - Design

private struct AppearanceSettings: View {
    @Environment(SettingsStore.self) private var store
    // Status kommt von macOS, nicht aus unseren Einstellungen → hier nur zwischengespeichert.
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError: String?

    var body: some View {
        // @Bindable erlaubt Bindings ($…) auf ein @Observable-Objekt aus der Environment.
        @Bindable var store = store

        Form {
            Section("Start") {
                Toggle("Beim Anmelden starten", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        launchError = LaunchAtLogin.set(newValue)
                        launchAtLogin = LaunchAtLogin.isEnabled // tatsächlichen Status anzeigen
                    }
                if let launchError {
                    Text(launchError).font(.caption).foregroundStyle(.orange)
                }
            }

            Section {
                Toggle("Gesicht beim Hover zeigen", isOn: $store.settings.showFace)
            } header: {
                Text("Gesicht")
            } footer: {
                Text("Ein kleines Gesicht unter der Notch, das blinzelt und der Maus nachschaut. Es ist überrascht, wenn du kommst, freut sich, wenn alle Tagesziele erledigt sind, ist traurig bei überfälligen To-dos, müde ab 23 Uhr – und wütend, wenn du die Maus wild darüber schüttelst. Im Panel reagiert es auf das, was du tust: Es freut sich über erledigte Ziele und To-dos und macht sich Sorgen, wenn eine Klausur bald ansteht.")
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack(spacing: 10) {
                    ForEach(ThemeColor.presets, id: \.name) { preset in
                        Swatch(color: preset.color?.color ?? .black,
                               isSelected: store.settings.theme == preset.color)
                            .help(preset.name)
                            .onTapGesture { store.settings.theme = preset.color }
                    }
                }
                ColorPicker(
                    "Eigene Farbe",
                    selection: Binding(
                        get: { store.theme ?? .black },
                        set: { store.settings.theme = ThemeColor($0) }
                    ),
                    supportsOpacity: false
                )
            } header: {
                Text("Farbe der Insel")
            } footer: {
                Text("Im Ruhezustand bleibt die Insel schwarz, damit sie mit der Notch verschmilzt. Beim Hover erscheint die Farbe, und das aufgeklappte Panel ist darin gestaltet.")
                    .foregroundStyle(.secondary)
            }

            Section("Vorschau") {
                ThemePreview(theme: store.theme)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
        }
        .formStyle(.grouped)
    }
}

/// Runder Farbknopf.
private struct Swatch: View {
    let color: Color
    let isSelected: Bool

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 26, height: 26)
            .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1))
            .overlay(Circle().stroke(Color.accentColor, lineWidth: isSelected ? 3 : 0).padding(-4))
            .contentShape(Circle())
    }
}

/// Kleine Vorschau: Insel im Hover-Zustand + Ausschnitt des Panels.
private struct ThemePreview: View {
    let theme: Color?

    var body: some View {
        HStack(spacing: 30) {
            VStack(spacing: 6) {
                NotchShape(earRadius: 8, bottomRadius: 14)
                    .fill(.black)
                    .overlay {
                        // gleicher gedämpfter Verlauf wie an der echten Insel
                        if let theme {
                            NotchShape(earRadius: 8, bottomRadius: 14)
                                .fill(LinearGradient(colors: [theme.opacity(0.08), theme.opacity(0.42)],
                                                     startPoint: .top, endPoint: .bottom))
                        }
                    }
                    .overlay(alignment: .top) {
                        // die echte Notch in der Mitte
                        NotchShape(earRadius: 0, bottomRadius: 10).fill(.black).frame(width: 90, height: 26)
                    }
                    .frame(width: 140, height: 32)
                Text("Hover").font(.caption).foregroundStyle(.secondary)
            }
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16).fill(.black)
                    if let theme {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(LinearGradient(colors: [theme.opacity(0.05), theme.opacity(0.55)],
                                                 startPoint: .top, endPoint: .bottom))
                    }
                    HStack(spacing: 6) {
                        ForEach(0..<3) { _ in
                            RoundedRectangle(cornerRadius: 6)
                                .fill((theme ?? .white).opacity(theme == nil ? 0.08 : 0.16))
                        }
                    }
                    .padding(10)
                }
                .frame(width: 180, height: 80)
                Text("Panel").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Widgets

private struct WidgetSettings: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        @Bindable var store = store

        VStack(alignment: .leading, spacing: 10) {
            Text("Ein-/ausschalten mit dem Haken, Reihenfolge durch Ziehen ändern.")
                .foregroundStyle(.secondary)
            List {
                ForEach($store.settings.widgets) { $widget in
                    HStack(spacing: 10) {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.tertiary)
                        Toggle(isOn: $widget.isEnabled) {
                            Label(widget.kind.title, systemImage: widget.kind.symbol)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onMove { from, to in
                    store.settings.widgets.move(fromOffsets: from, toOffset: to)
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))

            Button("Standard wiederherstellen") {
                store.settings.widgets = AppSettings().widgets
            }
        }
        .padding(20)
    }
}

// MARK: - Standort

private struct LocationSettings: View {
    @Environment(SettingsStore.self) private var store
    @Environment(LocationService.self) private var location

    @State private var query = ""
    @State private var results: [CityResult] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var latitude: Double?
    @State private var longitude: Double?

    var body: some View {
        @Bindable var store = store

        Form {
            Section {
                Picker("Standort", selection: $store.settings.locationMode) {
                    Text("Automatisch (Ortungsdienste)").tag(LocationMode.automatic)
                    Text("Manuell festlegen").tag(LocationMode.manual)
                }
                .pickerStyle(.radioGroup)

                LabeledContent("Verwendet", value: currentDescription)
            } footer: {
                Text("Wird für Gebetszeiten und Wetter verwendet.").foregroundStyle(.secondary)
            }

            if store.settings.locationMode == .automatic {
                Section("Ortungsdienste") {
                    switch location.access {
                    case .granted: Label("Zugriff erlaubt", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .notAsked: Text("Noch nicht gefragt")
                    case .denied:
                        HStack {
                            Label("Zugriff verweigert", systemImage: "xmark.circle.fill").foregroundStyle(.red)
                            Spacer()
                            Button("Systemeinstellungen öffnen") { location.openPrivacySettings() }
                        }
                    }
                }
            } else {
                Section("Ort suchen") {
                    HStack {
                        TextField("Stadt, z. B. Berlin", text: $query)
                            .onSubmit(search)
                        Button("Suchen", action: search)
                            .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty || isSearching)
                    }
                    if isSearching { ProgressView().controlSize(.small) }
                    if let searchError { Text(searchError).foregroundStyle(.red) }
                    ForEach(results) { city in
                        Button {
                            store.settings.manualLocation = ManualLocation(name: city.name, coordinate: city.coordinate)
                            results = []
                            query = ""
                        } label: {
                            HStack {
                                Text(city.name)
                                Text(city.detail).foregroundStyle(.secondary)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section("Oder Koordinaten eingeben") {
                    TextField("Breitengrad (z. B. 52.52)", value: $latitude, format: .number)
                    TextField("Längengrad (z. B. 13.40)", value: $longitude, format: .number)
                    Button("Übernehmen") {
                        if let latitude, let longitude {
                            store.settings.manualLocation = ManualLocation(
                                name: String(format: "%.2f, %.2f", latitude, longitude),
                                coordinate: Coordinate(latitude: latitude, longitude: longitude)
                            )
                        }
                    }
                    .disabled(!coordinatesValid)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var currentDescription: String {
        if store.settings.locationMode == .manual {
            return store.settings.manualLocation?.name ?? "Noch kein Ort gewählt"
        }
        guard let c = location.automaticCoordinate else { return "Wird ermittelt…" }
        return String(format: "%.2f, %.2f (automatisch)", c.latitude, c.longitude)
    }

    private var coordinatesValid: Bool {
        guard let latitude, let longitude else { return false }
        return (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }

    private func search() {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        isSearching = true
        searchError = nil
        Task {
            do {
                results = try await CitySearch.search(text)
                if results.isEmpty { searchError = "Kein Ort gefunden." }
            } catch {
                searchError = "Suche fehlgeschlagen."
            }
            isSearching = false
        }
    }
}

// MARK: - Gebetszeiten

private struct PrayerSettingsView: View {
    @Environment(SettingsStore.self) private var store
    @Environment(PrayerTimeService.self) private var prayer

    var body: some View {
        @Bindable var store = store

        Form {
            Section("Berechnung") {
                Picker("Methode", selection: $store.settings.prayer.method) {
                    ForEach(PrayerMethod.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Picker("Asr", selection: $store.settings.prayer.hanafiAsr) {
                    Text("Standard (wie Diyanet)").tag(false)
                    Text("Hanafi").tag(true)
                }
            }

            Section("Countdown in der Insel") {
                Stepper(value: $store.settings.prayer.leadMinutes, in: 5...30, step: 5) {
                    Text("Erscheint \(store.settings.prayer.leadMinutes) min vor dem Gebet")
                }
                HStack {
                    Toggle("Hinweiston zur Gebetszeit", isOn: $store.settings.prayer.playSound)
                    Spacer()
                    Button("Ton testen") { prayer.playSound() }
                }
            }

            Section {
                ForEach(Prayer.allCases, id: \.self) { p in
                    HStack {
                        Text(p.name)
                        Spacer()
                        // Ergebnis inkl. Korrektur – aktualisiert sich sofort.
                        Text(prayer.today.first { $0.prayer == p }?.time.formatted(date: .omitted, time: .shortened) ?? "–")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 50)
                        Stepper(value: $store.settings.prayer.adjustments[dynamicMember: MinuteAdjustments.keyPath(for: p)],
                                in: -30...30) {
                            Text(signed(store.settings.prayer.adjustments[keyPath: MinuteAdjustments.keyPath(for: p)]))
                                .monospacedDigit()
                                .frame(width: 50, alignment: .trailing)
                        }
                    }
                }
                Button("Korrekturen zurücksetzen") {
                    store.settings.prayer.adjustments = MinuteAdjustments()
                }
            } header: {
                Text("Minuten-Korrektur")
            } footer: {
                Text("Zum Abgleich mit einer offiziellen Quelle (z. B. Islam Vakti). + = später, − = früher.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func signed(_ value: Int) -> String {
        value > 0 ? "+\(value) min" : "\(value) min"
    }
}

// MARK: - Projekte

private struct ProjectSettings: View {
    @Environment(SettingsStore.self) private var store
    @Environment(DataStore.self) private var data
    @Environment(ClaudeProjectsScanner.self) private var scanner
    @State private var editor: DashboardEditor?

    var body: some View {
        @Bindable var store = store

        Form {
            Section {
                Stepper(value: $store.settings.codeProjectDays, in: 1...60) {
                    Text("Als aktiv gelten Projekte der letzten \(store.settings.codeProjectDays) Tage")
                }
            } header: {
                Text("Weitere Projekte (automatisch)")
            } footer: {
                Text("Ordner, in denen zuletzt mit Claude Code gearbeitet wurde (Quelle: ~/.claude/projects). Sie erscheinen unter „Weitere Projekte“, solange sie mit keinem deiner Projekte verknüpft sind.")
                    .foregroundStyle(.secondary)
            }

            Section("Deine Projekte") {
                if data.projects.isEmpty {
                    Text("Noch keine eigenen Projekte").foregroundStyle(.secondary)
                }
                ForEach(data.sortedProjects) { project in
                    HStack {
                        Text(project.name)
                        Text(project.status.label)
                            .font(.caption)
                            .foregroundStyle(project.status.color)
                        Spacer()
                        Button("Bearbeiten") { editor = .project(project, isNew: false) }
                    }
                }
                Button("Projekt hinzufügen…") { editor = .project(ManualProject(), isNew: true) }
            }
        }
        .formStyle(.grouped)
        .sheet(item: $editor) { editor in
            EditorSheet(editor: editor, codeProjects: scanner.all) { self.editor = nil }
        }
    }
}

// MARK: - Klausuren

private struct ExamSettings: View {
    @Environment(DataStore.self) private var data
    @State private var editor: DashboardEditor?

    var body: some View {
        Form {
            Section("Klausuren") {
                if data.exams.isEmpty {
                    Text("Noch keine Klausuren eingetragen").foregroundStyle(.secondary)
                }
                ForEach(data.exams.sorted { $0.date < $1.date }) { exam in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(exam.subject)
                            Text(exam.date.formatted(date: .abbreviated, time: .shortened)
                                 + (exam.location.isEmpty ? "" : " · \(exam.location)"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if exam.date < .now {
                            Text("vorbei").font(.caption).foregroundStyle(.tertiary)
                        }
                        Spacer()
                        Button("Bearbeiten") { editor = .exam(exam, isNew: false) }
                    }
                }
                Button("Klausur hinzufügen…") { editor = .exam(Exam(), isNew: true) }
            }
        }
        .formStyle(.grouped)
        .sheet(item: $editor) { editor in
            EditorSheet(editor: editor, codeProjects: []) { self.editor = nil }
        }
    }
}

// MARK: - Tagesziele

private struct GoalSettings: View {
    @Environment(DataStore.self) private var data
    @State private var editor: DashboardEditor?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Deine täglichen Ziele. Erledigte bleiben sichtbar und werden jeden Tag um \(DailyGoal.resetHour):00 Uhr wieder auf offen gesetzt. Reihenfolge durch Ziehen ändern.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            List {
                ForEach(data.goals) { goal in
                    HStack(spacing: 10) {
                        Image(systemName: "line.3.horizontal")
                            .foregroundStyle(.tertiary)
                        Image(systemName: goal.isCompleted(at: .now) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(goal.isCompleted(at: .now) ? .green : .secondary)
                        Text(goal.title)
                        Spacer()
                        Button("Bearbeiten") { editor = .goal(goal, isNew: false) }
                    }
                    .padding(.vertical, 2)
                }
                .onMove { from, to in
                    data.moveGoals(from: from, to: to)
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            .overlay {
                if data.goals.isEmpty {
                    Text("Noch keine Tagesziele").foregroundStyle(.secondary)
                }
            }

            Button("Ziel hinzufügen…") { editor = .goal(DailyGoal(), isNew: true) }
        }
        .padding(20)
        .sheet(item: $editor) { editor in
            EditorSheet(editor: editor, codeProjects: []) { self.editor = nil }
        }
    }
}

/// Zeigt die Editoren aus dem Panel auch im Einstellungsfenster (als Sheet).
private struct EditorSheet: View {
    let editor: DashboardEditor
    let codeProjects: [CodeProject]
    let dismiss: () -> Void
    @Environment(DataStore.self) private var data

    var body: some View {
        Group {
            switch editor {
            case let .project(project, isNew):
                ProjectEditor(
                    draft: project, isNew: isNew, codeProjects: codeProjects,
                    onSave: { data.save($0); dismiss() },
                    onDelete: { data.deleteProject(id: project.id); dismiss() },
                    onCancel: dismiss
                )
            case let .exam(exam, isNew):
                ExamEditor(
                    draft: exam, isNew: isNew,
                    onSave: { data.save($0); dismiss() },
                    onDelete: { data.deleteExam(id: exam.id); dismiss() },
                    onCancel: dismiss
                )
            case let .goal(goal, isNew):
                GoalEditor(
                    draft: goal, isNew: isNew,
                    onSave: { data.save($0); dismiss() },
                    onDelete: { data.deleteGoal(id: goal.id); dismiss() },
                    onCancel: dismiss
                )
            }
        }
        .environment(\.colorScheme, .dark) // die Editor-Karten sind dunkel gestaltet
    }
}
