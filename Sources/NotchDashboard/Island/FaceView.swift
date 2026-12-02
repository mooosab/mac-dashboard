import SwiftUI

// MARK: - Stimmungen

/// Die Gesichtsausdrücke des kleinen Gesichts in der Insel.
enum FaceMood: Equatable, CaseIterable, Sendable {
    case happy      // normal
    case pleased    // freut sich ein bisschen (z. B. Maus über den Tageszielen)
    case joyful     // alle Tagesziele erledigt: Augen als ^ ^
    case surprised  // kurz beim Hover-Start
    case sad        // überfällige To-dos
    case angry      // Maus wird wild über dem Gesicht geschüttelt
    case sleepy     // spät abends / nachts
    case worried    // besorgt (z. B. Klausur in wenigen Tagen)

    /// Wie weit die Augen geöffnet sind (1 = normal).
    var eyeOpenness: CGFloat {
        switch self {
        case .happy, .joyful, .worried: 1
        case .pleased: 0.85
        case .surprised: 1.3
        case .sad: 0.85
        case .angry: 0.7
        case .sleepy: 0.3
        }
    }

    /// Mund: positiv = Lächeln, negativ = nach unten gezogen.
    var mouthCurve: CGFloat {
        switch self {
        case .happy: 0.7
        case .pleased: 1
        case .worried: -0.2
        case .joyful: 1
        case .surprised: 0
        case .sad: -0.7
        case .angry: -0.4
        case .sleepy: 0.15
        }
    }

    /// Offener, runder Mund ("Oh!").
    var mouthOpen: CGFloat { self == .surprised ? 1 : 0 }

    /// Neigung der Augenbrauen (nil = keine Brauen sichtbar).
    /// Positiv: innere Enden nach unten (wütend), negativ: nach oben (traurig).
    var browTilt: Double? {
        switch self {
        case .angry: 24
        case .sad: -20
        case .worried: -14
        default: nil
        }
    }
}

// MARK: - Zeichnung (nur Darstellung, keine Logik)

/// Zeichnet das Gesicht für eine Stimmung. Alle Größen in Punkten,
/// passend zum 30 pt hohen Streifen unter der Notch.
struct FaceDrawing: View {
    let mood: FaceMood
    /// Blickrichtung: Verschiebung der Augen (max. ca. ±3,5 pt).
    var look: CGSize = .zero
    var isBlinking = false
    /// Zähler: Jede Erhöhung lässt das Gesicht einmal hüpfen.
    var hops = 0
    /// Zähler: Jede Erhöhung = drei schnelle Hüpfer (große Feier).
    var celebrations = 0

    private let eyeSpacing: CGFloat = 11
    private let color = Color.white

    var body: some View {
        ZStack {
            // Augenbrauen (nur bei wütend/traurig)
            HStack(spacing: eyeSpacing + 1) {
                brow.rotationEffect(.degrees(mood.browTilt ?? 0))
                brow.rotationEffect(.degrees(-(mood.browTilt ?? 0)))
            }
            .opacity(mood.browTilt == nil ? 0 : 1)
            .offset(x: look.width * 0.6, y: -10 + look.height * 0.6)

            // Augen – folgen dem Mauszeiger
            HStack(spacing: eyeSpacing) {
                eye
                eye
            }
            .offset(x: look.width, y: -3 + look.height)

            // Mund
            MouthShape(curve: mood.mouthCurve, open: mood.mouthOpen)
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .frame(width: 13, height: 5)
                .offset(x: look.width * 0.4, y: 8 + look.height * 0.4)
        }
        .frame(width: 44, height: 30)
        // Kleiner Freudensprung: hoch, dann federnd zurück
        .keyframeAnimator(initialValue: 0.0, trigger: hops) { content, y in
            content.offset(y: y)
        } keyframes: { _ in
            SpringKeyframe(-6, duration: 0.14, spring: .snappy)
            SpringKeyframe(0, duration: 0.45, spring: .bouncy)
        }
        // Große Feier: drei Hüpfer hintereinander (je ca. 0,35 s, zusammen gut 1 s)
        .keyframeAnimator(initialValue: 0.0, trigger: celebrations) { content, y in
            content.offset(y: y)
        } keyframes: { _ in
            SpringKeyframe(-6, duration: 0.14, spring: .snappy)
            SpringKeyframe(0, duration: 0.21, spring: .snappy)
            SpringKeyframe(-6, duration: 0.14, spring: .snappy)
            SpringKeyframe(0, duration: 0.21, spring: .snappy)
            SpringKeyframe(-7, duration: 0.15, spring: .snappy)
            SpringKeyframe(0, duration: 0.3, spring: .bouncy)
        }
        // Weiche, leicht federnde Übergänge zwischen Stimmungen
        .animation(.spring(response: 0.32, dampingFraction: 0.6), value: mood)
        .animation(.easeInOut(duration: 0.07), value: isBlinking)
        .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.8), value: look)
    }

    private var brow: some View {
        Capsule().fill(color).frame(width: 7, height: 2)
    }

    /// Ein Auge: normal ein abgerundetes Rechteck, bei "sehr glücklich" ein Bogen (^).
    private var eye: some View {
        let openness = mood.eyeOpenness * (isBlinking ? 0.12 : 1)
        return ZStack {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 6, height: max(9 * openness, 1.2))
                .opacity(mood == .joyful ? 0 : 1)
            HappyEyeShape()
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 7, height: 4)
                .opacity(mood == .joyful ? 1 : 0)
        }
        .frame(width: 8, height: 12)
    }
}

/// Mund als Kurve; `open` blendet stattdessen ein rundes "O" ein.
struct MouthShape: Shape {
    var curve: CGFloat
    var open: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(curve, open) }
        set { curve = newValue.first; open = newValue.second }
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        // Kurve: wird schmaler, je offener der Mund ist
        let w = r.width * (1 - open)
        if w > 0.5 {
            let y = r.midY - curve * r.height * 0.5
            p.move(to: CGPoint(x: r.midX - w / 2, y: y))
            p.addQuadCurve(to: CGPoint(x: r.midX + w / 2, y: y),
                           control: CGPoint(x: r.midX, y: y + curve * r.height * 2))
        }
        // "O"-Mund
        if open > 0.01 {
            let ow = r.width * 0.45 * open, oh = r.height * 1.3 * open
            p.addEllipse(in: CGRect(x: r.midX - ow / 2, y: r.midY - oh / 2, width: ow, height: oh))
        }
        return p
    }
}

/// Geschlossenes, lachendes Auge: ein Bogen nach oben (^).
struct HappyEyeShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height))
        return p
    }
}

// MARK: - Logik: Stimmung, Blick, Blinzeln

/// Das lebendige Gesicht in der Insel beim Hover.
struct FaceView: View {
    let model: IslandModel

    @Environment(EventKitService.self) private var eventKit
    @Environment(DataStore.self) private var data
    @State private var isBlinking = false

    var body: some View {
        // Jede Minute neu bewerten (z. B. "müde" ab 23 Uhr, Tagesziele um 4 Uhr zurückgesetzt).
        TimelineView(.periodic(from: .now, by: 60)) { context in
            // Vorrang: kurze Reaktion (z. B. Ziel erledigt) > Maus über einem Widget > Situation
            FaceDrawing(mood: model.transientMood ?? model.hoverMood ?? baseMood(now: context.date),
                        look: lookOffset,
                        isBlinking: isBlinking,
                        hops: model.hops,
                        celebrations: model.celebrations)
        }
        .task { await blinkLoop() }
    }

    /// Stimmung aus der Situation – wenn gerade keine kurzzeitige Stimmung aktiv ist.
    private func baseMood(now: Date) -> FaceMood {
        let hour = Calendar.current.component(.hour, from: now)
        if hour >= 23 || hour < 5 { return .sleepy }

        if !data.goals.isEmpty, data.goals.allSatisfy({ $0.isCompleted(at: now) }) { return .joyful }

        let hasOverdue = eventKit.reminders.contains { item in
            guard let due = item.due, !item.isCompleted else { return false }
            return item.dueHasTime ? due < now : Countdown.daysBetween(now, due) < 0
        }
        if hasOverdue { return .sad }

        return .happy
    }

    /// Richtung vom Gesicht zur Maus → kleine Verschiebung der Augen.
    private var lookOffset: CGSize {
        guard let pointer = model.pointer else { return .zero }
        let center = model.faceCenterOnScreen
        let dx = pointer.x - center.x
        let dy = pointer.y - center.y            // AppKit: y wächst nach oben
        let distance = max(hypot(dx, dy), 0.001)
        let strength = min(distance / 60, 1)     // ganz nah = kaum Bewegung, weiter weg = voll
        return CGSize(width: dx / distance * 3.5 * strength,
                      height: -dy / distance * 2.2 * strength)  // SwiftUI: y wächst nach unten
    }

    /// Blinzelt in zufälligen Abständen, manchmal doppelt.
    private func blinkLoop() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(Int.random(in: 2200...5200)))
            await blink()
            if Int.random(in: 0..<5) == 0 {  // jedes 5. Mal: Doppel-Blinzeln
                try? await Task.sleep(for: .milliseconds(160))
                await blink()
            }
        }
    }

    private func blink() async {
        isBlinking = true
        try? await Task.sleep(for: .milliseconds(110))
        isBlinking = false
    }
}
