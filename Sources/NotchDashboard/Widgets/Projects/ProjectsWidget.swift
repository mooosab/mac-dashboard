import SwiftUI

/// Projekte-Kachel: eigene Projekte (bearbeitbar) + automatisch erkannte Code-Projekte.
struct ProjectsWidget: View {
    /// Öffnet den Editor (wird vom Dashboard bereitgestellt).
    let onEdit: (DashboardEditor) -> Void

    @Environment(DataStore.self) private var data
    @Environment(ClaudeProjectsScanner.self) private var scanner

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
        .onAppear { scanner.refresh() }
    }

    private func content(now: Date) -> some View {
        let recent = scanner.recent(now: now)

        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if !data.projects.isEmpty {
                    SectionLabel(text: "Eigene")
                    ForEach(data.sortedProjects) { project in
                        Button {
                            onEdit(.project(project, isNew: false))
                        } label: {
                            ManualProjectRow(
                                project: project,
                                linked: project.linkedPath.flatMap { scanner.project(at: $0) },
                                now: now
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                SectionLabel(text: "Code · letzte \(scanner.activeDays) Tage")
                    .padding(.top, data.projects.isEmpty ? 0 : 4)
                if recent.isEmpty {
                    EmptyHint(text: "Keine aktiven Code-Projekte")
                }
                ForEach(recent) { project in
                    Button {
                        scanner.openInVSCode(project)
                    } label: {
                        CodeProjectRow(project: project, now: now)
                    }
                    .buttonStyle(.plain)
                    .help(project.path) // Tooltip mit vollem Pfad
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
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

/// Karte für ein eigenes Projekt.
private struct ManualProjectRow: View {
    let project: ManualProject
    let linked: CodeProject?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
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

            // Deadline + verknüpftes Code-Projekt
            HStack(spacing: 8) {
                if let deadline = project.deadline {
                    let days = Countdown.daysBetween(now, deadline)
                    Label(deadlineText(days), systemImage: "flag.fill")
                        .foregroundStyle(days < 3 ? .red : .white.opacity(0.5))
                }
                if let linked {
                    Label(Countdown.ago(linked.lastActive, from: now),
                          systemImage: "chevron.left.forwardslash.chevron.right")
                        .foregroundStyle(.white.opacity(0.5))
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
