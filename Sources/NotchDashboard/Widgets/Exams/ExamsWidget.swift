import SwiftUI

/// Klausuren-Kachel: anstehende Prüfungen mit Countdown in Tagen.
struct ExamsWidget: View {
    let onEdit: (DashboardEditor) -> Void

    @Environment(DataStore.self) private var data
    @Environment(IslandModel.self) private var buddy

    var body: some View {
        WidgetTile(
            title: "Klausuren", systemImage: "graduationcap.fill", accent: .purple,
            action: TileAction(systemImage: "plus") {
                onEdit(.exam(Exam(), isNew: true))
            }
        ) {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let exams = data.upcomingExams(now: context.date)
                if exams.isEmpty {
                    EmptyHint(text: "Keine Klausuren eingetragen")
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(exams) { exam in
                                Button {
                                    onEdit(.exam(exam, isNew: false))
                                } label: {
                                    ExamRow(exam: exam, now: context.date)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
        }
        // Maus über den Klausuren und eine steht in ≤ 3 Tagen an → der Buddy macht sich Sorgen
        .onHover { inside in
            let soon = data.upcomingExams(now: .now).contains { Countdown.daysBetween(.now, $0.date) <= 3 }
            buddy.setHoverMood(inside && soon ? .worried : nil)
        }
    }
}

private struct ExamRow: View {
    let exam: Exam
    let now: Date

    var body: some View {
        let days = Countdown.daysBetween(now, exam.date)

        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exam.subject)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text(details)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            // Großer Tage-Countdown rechts
            VStack(spacing: 0) {
                Text(days == 0 ? "Heute" : "\(days)")
                    .font(.system(size: days == 0 ? 13 : 18, weight: .bold).monospacedDigit())
                if days > 0 {
                    Text(days == 1 ? "Tag" : "Tage")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .foregroundStyle(color(days))
            .frame(minWidth: 36)
        }
        .padding(8)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(Rectangle())
    }

    /// z. B. "Mo., 12. Jan. · 09:00 · Raum A101"
    private var details: String {
        var parts = [
            exam.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
            exam.date.formatted(date: .omitted, time: .shortened),
        ]
        if !exam.location.isEmpty { parts.append(exam.location) }
        return parts.joined(separator: " · ")
    }

    /// Je näher, desto auffälliger.
    private func color(_ days: Int) -> Color {
        switch days {
        case ...3: .red
        case ...7: .orange
        default: .purple
        }
    }
}
