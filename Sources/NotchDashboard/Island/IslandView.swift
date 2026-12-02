import SwiftUI

/// Die SwiftUI-Ansicht der Insel. Sie füllt das (transparente) Panel und zeichnet
/// die schwarze Form oben mittig – je nach Zustand klein, etwas größer oder aufgeklappt.
struct IslandView: View {
    let model: IslandModel
    @Environment(SettingsStore.self) private var settings

    var body: some View {
        ZStack(alignment: .top) {
            island

            // Hervorlugen im Ruhezustand: seitlich direkt an der Notch-Kante
            if let peek = model.peek {
                let offset = model.geometry.notchSize.width / 2 + PeekView.areaWidth / 2
                PeekView(peek: peek, notchHeight: model.geometry.notchSize.height)
                    .offset(x: peek.side == .right ? offset : -offset)
                    .transition(.identity)
            }
        }
        // Form oben mittig im Panel ausrichten.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Die Insel selbst (Ruhezustand, Hover, Panel).
    @ViewBuilder
    private var island: some View {
        let mode = model.mode
        let size = model.size(for: mode)
        let shape = NotchShape(earRadius: model.earRadius(for: mode),
                               bottomRadius: model.bottomRadius(for: mode))
        let theme = settings.theme

        ZStack(alignment: .top) {
            // Grundfarbe immer Schwarz – so verschmilzt die Insel im Ruhezustand mit der Notch.
            shape.fill(.black)

            // Gewählte Farbe – immer gedämpft über dem Schwarz, damit die Insel mit der Notch verschmilzt:
            // Hover: oben fast schwarz, unten ein dunkler Farbschimmer.
            // Panel: Verlauf von oben (schwarz) nach unten (etwas kräftiger).
            // Über die Deckkraft ein-/ausgeblendet, damit der Wechsel weich animiert.
            if let theme {
                shape.fill(LinearGradient(colors: [theme.opacity(0.08), theme.opacity(0.42)],
                                          startPoint: .top, endPoint: .bottom))
                    .opacity(mode == .hover ? 1 : 0)
                shape.fill(LinearGradient(colors: [theme.opacity(0.05), theme.opacity(0.55)],
                                          startPoint: .top, endPoint: .bottom))
                    .opacity(mode == .expanded ? 1 : 0)
            }

            // Geschlossene Insel mit Gebets-Countdown.
            if mode != .expanded, let status = model.prayerStatus {
                PrayerActivityView(status: status, notchWidth: model.geometry.notchSize.width)
                    .frame(height: model.geometry.notchSize.height)
                    .padding(.horizontal, model.earRadius(for: mode) + 6)
                    .transition(.opacity)
            }

            // Lebendiges Gesicht unter der Notch – beim Hover UND im aufgeklappten Panel.
            // Weil die Bedingung für beide Zustände gilt, bleibt es dieselbe View:
            // Beim Aufklappen bleibt das Gesicht an seinem Platz, das Panel wächst drumherum.
            if mode != .idle && model.showFace {
                FaceView(model: model)
                    .frame(height: IslandModel.faceBand)
                    .padding(.top, model.geometry.notchSize.height + 3)
                    .transition(.opacity.combined(with: .scale(scale: 0.5, anchor: .top)))
            }

            if mode == .expanded {
                DashboardView(model: model)
                    .environment(model)   // Widgets können so das Gesicht reagieren lassen
                    // Inhalt beginnt unterhalb der Notch und innerhalb der Ohren.
                    .padding(.top, model.geometry.notchSize.height + 6)
                    .padding(.horizontal, model.earRadius(for: mode) + 18)
                    .padding(.bottom, 18)
                    .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .top)))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .shadow(color: .black.opacity(mode == .expanded ? 0.45 : 0), radius: 14, y: 6)
    }
}
