import SwiftUI

/// To-do-Kachel: offene Erinnerungen, direkt abhakbar.
struct RemindersWidget: View {
    @Environment(EventKitService.self) private var eventKit
    @Environment(IslandModel.self) private var buddy

    var body: some View {
        WidgetTile(title: "To-dos", systemImage: "checklist", accent: .orange) {
            switch eventKit.remindersAccess {
            case .granted:
                if eventKit.reminders.isEmpty {
                    EmptyHint(text: "Alles erledigt ✓")
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(eventKit.reminders) { item in
                                ReminderRow(item: item) { done in
                                    eventKit.setCompleted(item, done)
                                    if done { buddy.react(.joyful, for: 1.4, hop: true) }
                                }
                            }
                        }
                    }
                    .scrollIndicators(.never)
                }
            case .notAsked:
                PermissionPrompt(
                    message: "Zeige deine Erinnerungen als To-dos.",
                    buttonTitle: "Zugriff erlauben"
                ) {
                    Task { await eventKit.requestAccess() }
                }
            case .denied:
                PermissionPrompt(
                    message: "Kein Zugriff auf Erinnerungen. Erlaube ihn unter Datenschutz → Erinnerungen.",
                    buttonTitle: "Systemeinstellungen öffnen"
                ) {
                    eventKit.openPrivacySettings(for: .reminder)
                }
            }
        }
    }
}

/// Eine Erinnerung mit Abhak-Kreis.
private struct ReminderRow: View {
    let item: ReminderItem
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button {
                onToggle(!item.isCompleted)
            } label: {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(item.listColor)
                    .contentShape(Rectangle()) // ganze Fläche klickbar
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 12))
                    .strikethrough(item.isCompleted)
                    .foregroundStyle(.white.opacity(item.isCompleted ? 0.4 : 1))
                    .lineLimit(2)
                if let due = item.due {
                    Text(dueText(due))
                        .font(.system(size: 10))
                        .foregroundStyle(isOverdue(due) ? .red : .white.opacity(0.45))
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .leading)))
    }

    /// z. B. "Heute, 14:00" oder "Morgen"
    private func dueText(_ due: Date) -> String {
        let day = Countdown.dayLabel(for: due, now: .now)
        return item.dueHasTime ? "\(day), \(due.formatted(date: .omitted, time: .shortened))" : day
    }

    /// Überfällig: Datum liegt in der Vergangenheit (bei reinen Datumsangaben erst ab morgen).
    private func isOverdue(_ due: Date) -> Bool {
        item.dueHasTime ? due < .now : Countdown.daysBetween(.now, due) < 0
    }
}
