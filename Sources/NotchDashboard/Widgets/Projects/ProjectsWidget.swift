import SwiftUI

/// Projekte-Kachel – eine gemeinsame Liste:
/// - Oben deine Projekte (Status, nächster Schritt, Deadline, Fortschritt).
///   Ist ein Ordner verknüpft, gilt es als Code-Projekt (‹/›-Symbol + VS-Code-Knopf).
/// - Darunter "Weitere Projekte": aktive Claude-Code-Ordner, die noch mit keinem
///   Projekt verknüpft sind (verknüpfte stehen ja schon oben).
struct ProjectsWidget: View {
    /// Öffnet den Editor (wird vom Dashboard bereitgestellt).
    let onEdit: (DashboardEditor) -> Void

    @Environment(DataStore.self) private var data
    @Environment(ClaudeProjectsScanner.self) private var scanner
    @Environment(IslandModel.self) private var buddy

    var body: some View {
        WidgetTile(
            title: "Projekte", systemImage: "folder.fill", accent: .blue,
            action: TileAction(systemImage: "plus") {
                onEdit(.project(ManualProject(), isNew: true))
            }
        ) {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                content(now: context.date)
            }
        }
        .onAppear {
            scanner.refresh(linkedPaths: data.projects.compactMap(\.linkedPath))
        }
    }

    private func content(now: Date) -> some View {
        let linkedPaths = Set(data.projects.compactMap(\.linkedPath))
        let unlinkedCode = scanner.recent(now: now).filter { !linkedPaths.contains($0.path) }

        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if data.projects.isEmpty && unlinkedCode.isEmpty {
                    EmptyHint(text: "Noch keine Projekte – mit + anlegen")
                }

                ForEach(data.sortedProjects) { project in
                        ManualProjectRow(
                            project: project,
                            lastActivity: project.linkedPath.flatMap { scanner.lastActivity(for: $0) },
                            now: now,
                            onOpenCode: project.linkedPath.map { path in { scanner.openInVSCode(path: path) } }
                        )
                        .onTapGesture { onEdit(.project(project, isNew: false)) }
                }

                if !unlinkedCode.isEmpty {
                    SectionLabel(text: "Weitere Projekte")
                        .padding(.top, data.projects.isEmpty ? 0 : 4)
                }
                ForEach(unlinkedCode) { project in
                    HStack(spacing: 6) {
                        // Klick auf die Zeile → in VS Code öffnen
                        Button {
                            scanner.openInVSCode(project)
                        } label: {
                            CodeProjectRow(project: project, now: now)
                        }
                        .buttonStyle(.plain)
                        .help("In VS Code öffnen\n\(project.path)")

                        // Klick auf ⊕ → als Projekt übernehmen (mit Ordner verknüpft)
                        Button {
                            adopt(project)
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.blue)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Zu meinen Projekten hinzufügen")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
    }

    /// Macht aus einem erkannten Code-Ordner mit einem Klick ein eigenes Projekt.
    /// Details (nächster Schritt, Deadline …) lassen sich danach per Klick auf die Karte ergänzen.
    private func adopt(_ project: CodeProject) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            data.save(ManualProject(name: project.name, status: .active, linkedPath: project.path))
        }
        buddy.react(.pleased, for: 1.5, hop: true)
    }
}

/// Zeile für ein automatisch erkanntes Code-Projekt.
private struct CodeProjectRow: View {
    let project: CodeProject
    let now: Date

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "chevron.left.forwardslash.chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.blue)
                .frame(width: 16)
            Text(project.name)
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(Countdown.ago(project.lastActive, from: now))
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.45))
        }
        .contentShape(Rectangle())
    }
}

/// Karte für ein eigenes Projekt. Klick auf die Karte = bearbeiten,
/// Klick auf den Code-Knopf = verknüpften Ordner in VS Code öffnen.
private struct ManualProjectRow: View {
    let project: ManualProject
    /// Letzte Aktivität im verknüpften Ordner (nil = nicht verknüpft oder unbekannt).
    let lastActivity: Date?
    let now: Date
    /// nil = kein Ordner verknüpft
    let onOpenCode: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                // Verknüpfter Ordner = Code-Projekt
                if project.linkedPath != nil {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.blue)
                        .help("Code-Projekt")
                }
                Text(project.name)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(project.status.label)
                    .font(.system(size: 9, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .foregroundStyle(project.status.color)
                    .background(project.status.color.opacity(0.18), in: Capsule())
            }

            if !project.nextStep.isEmpty {
                Text("→ \(project.nextStep)")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }

            if let progress = project.progress {
                HStack(spacing: 6) {
                    ProgressView(value: Double(progress), total: 100)
                        .tint(.blue)
                        .controlSize(.small)
                    Text("\(progress) %")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.5))
                }
            }

            // Deadline + verknüpfter Ordner
            HStack(spacing: 8) {
                if let deadline = project.deadline {
                    let days = Countdown.daysBetween(now, deadline)
                    Label(deadlineText(days), systemImage: "flag.fill")
                        .foregroundStyle(days < 3 ? .red : .white.opacity(0.5))
                }
                Spacer(minLength: 0)
                if let onOpenCode {
                    Button(action: onOpenCode) {
                        Label(lastActivity.map { Countdown.ago($0, from: now) } ?? "Code",
                              systemImage: "chevron.left.forwardslash.chevron.right")
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.blue.opacity(0.2), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.blue)
                    .help("In VS Code öffnen")
                }
            }
            .font(.system(size: 10))
            .labelStyle(.titleAndIcon)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(Rectangle())
    }

    private func deadlineText(_ days: Int) -> String {
        switch days {
        case ..<0: "überfällig"
        case 0: "heute fällig"
        case 1: "morgen fällig"
        default: "in \(days) Tagen"
        }
    }
}
