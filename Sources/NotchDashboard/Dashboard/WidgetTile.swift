import SwiftUI

/// Ein kleiner Knopf rechts in der Kachel-Kopfzeile (z. B. "+").
struct TileAction {
    let systemImage: String
    let handler: () -> Void
}

/// Der gemeinsame "Kachel"-Rahmen für alle Widgets: Titel mit Icon + Inhalt.
struct WidgetTile<Content: View>: View {
    let title: String
    let systemImage: String
    let accent: Color
    var action: TileAction? = nil
    @ViewBuilder let content: Content

    @Environment(SettingsStore.self) private var settings

    /// Kachel-Hintergrund: leicht weiß bei Schwarz, sonst in der gewählten Farbe.
    private var tileBackground: Color {
        if let theme = settings.theme { theme.opacity(0.16) } else { .white.opacity(0.07) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .foregroundStyle(accent)
                Text(title)
                Spacer(minLength: 0)
                if let action {
                    Button(action: action.handler) {
                        Image(systemName: action.systemImage)
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 20, height: 20)
                            .background(.white.opacity(0.12), in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .font(.system(size: 13, weight: .semibold))

            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tileBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Wird angezeigt, wenn eine Berechtigung fehlt.
struct PermissionPrompt: View {
    let message: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
            Button(buttonTitle, action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
    }
}

/// Text, der in einer leeren Kachel steht.
struct EmptyHint: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.45))
    }
}

/// Kleine graue Zwischenüberschrift innerhalb einer Kachel.
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white.opacity(0.4))
    }
}
