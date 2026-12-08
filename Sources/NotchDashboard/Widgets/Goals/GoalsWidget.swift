import SwiftUI

/// Tagesziele-Kachel: eigene Ziele, abhakbar. Erledigte bleiben sichtbar (abgehakt),
/// um 4:00 Uhr morgens sind automatisch wieder alle offen.
struct GoalsWidget: View {
    let onEdit: (DashboardEditor) -> Void

    @Environment(DataStore.self) private var data
    /// Das Gesicht in der Insel (reagiert auf Aktionen).
    @Environment(IslandModel.self) private var buddy

    var body: some View {
        WidgetTile(
            title: "Tagesziele", systemImage: "target", accent: .green,
            action: TileAction(systemImage: "plus") {
                onEdit(.goal(DailyGoal(), isNew: true))
            }
        ) {
            // Jede Minute neu zeichnen → um 4:00 Uhr springen die Haken von selbst zurück.
            TimelineView(.periodic(from: .now, by: 60)) { context in
                content(now: context.date)
            }
        }
        // Maus über den Tageszielen → der Buddy freut sich schon ein bisschen
        .onHover { inside in buddy.setHoverMood(inside ? .pleased : nil) }
    }

    /// Reaktion des Buddys auf Abhaken/Abwählen.
    private func reactToToggle(_ goal: DailyGoal, now: Date) {
        let wasDone = goal.isCompleted(at: now)          // Zustand VOR dem Klick
        if wasDone {
            buddy.react(.sad, for: 1.2)                   // wieder abgewählt
        } else {
            let othersDone = data.goals.filter { $0.id != goal.id }.allSatisfy { $0.isCompleted(at: now) }
            if othersDone {
                buddy.celebrate(for: 2)                   // letztes Ziel → großer Jubel: 3 schnelle Hüpfer, ca. 2 s
            } else {
                buddy.react(.joyful, for: 1, hop: true)   // ein Ziel erledigt: 1 s Jubel, ein Hüpfer
            }
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if data.goals.isEmpty {
            EmptyHint(text: "Noch keine Ziele – mit + anlegen")
        } else {
            let done = data.goals.filter { $0.isCompleted(at: now) }.count
            let total = data.goals.count

            VStack(alignment: .leading, spacing: 10) {
                // Fortschritt des Tages
                HStack(spacing: 8) {
                    ProgressView(value: Double(done), total: Double(total))
                        .tint(.green)
                    Text("\(done)/\(total)")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(done == total ? .green : .white.opacity(0.6))
                        .contentTransition(.numericText())
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(data.goals) { goal in
                            GoalRow(
                                goal: goal,
                                isDone: goal.isCompleted(at: now),
                                onToggle: {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                        data.toggleGoal(id: goal.id, now: now)
                                    }
                                    reactToToggle(goal, now: now)
                                },
                                onEdit: { onEdit(.goal(goal, isNew: false)) }
                            )
                        }
                    }
                }
                .scrollIndicators(.never)

                if done == total {
                    Text("Alle Ziele für heute geschafft 🎉")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.green)
                }
            }
        }
    }
}

/// Ein Ziel: Kreis zum Abhaken, Titel zum Bearbeiten.
private struct GoalRow: View {
    let goal: DailyGoal
    let isDone: Bool
    let onToggle: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button(action: onToggle) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(isDone ? .green : .white.opacity(0.5))
                    .contentShape(Circle())
                    .symbolEffect(.bounce, value: isDone) // kleiner "Hüpfer" beim Abhaken
            }
            .buttonStyle(.plain)

            Text(goal.title)
                .font(.system(size: 12))
                .strikethrough(isDone, color: .white.opacity(0.4))
                .foregroundStyle(.white.opacity(isDone ? 0.45 : 1))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(perform: onEdit)
        }
    }
}
