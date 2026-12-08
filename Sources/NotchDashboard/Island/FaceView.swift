import SwiftUI

// MARK: - Tageszeit des Buddys

/// Wann ist für den Buddy "Nacht"? An einer Stelle, damit Gesicht und Maus-Erkennung
/// (z. B. "nachts nicht wütend werden") dieselbe Regel nutzen.
enum BuddyTime {
    /// Testmodus: `./run.sh --sleepy-test` → immer "Nacht", Gähnen/Einnicken alle paar Sekunden.
    static let sleepyTest = CommandLine.arguments.contains("--sleepy-test")

    /// Nachtzeit: 23:00 bis 4:59 Uhr (im Testmodus immer).
    static func isNight(_ date: Date) -> Bool {
        if sleepyTest { return true }
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 23 || hour < 5
    }
}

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
    case yawning    // gähnt (nachts, zufällig)
    case drowsy     // Augen werden schwer (erste Phase vom Einnicken)
    case fighting   // reißt sich zusammen: Augen kurz auf, Kopf zuckt hoch
    case nodding    // nickt halb weg (Kopf sackt schon etwas ab)
    case dozing     // ist kurz eingenickt (nachts, zufällig)
    case sulky      // beleidigt: schmale Augen, Brauen runter, Mund schief nach unten

    /// Wie weit die Augen geöffnet sind (1 = normal).
    var eyeOpenness: CGFloat {
        switch self {
        case .happy, .joyful, .worried: 1
        case .pleased: 0.85
        case .surprised: 1.3
        case .sad: 0.85
        case .angry: 0.7
        case .sleepy: 0.3
        case .yawning: 0.1   // Augen zusammengekniffen
        case .drowsy: 0.13   // Augen fallen fast zu
        case .fighting: 0.6  // mühsam aufgerissen
        case .nodding: 0.08
        case .dozing: 0.06   // Augen zu
        case .sulky: 0.55    // misstrauisch zusammengekniffen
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
        case .yawning: 0
        case .drowsy: 0.1
        case .fighting: 0.05
        case .nodding: 0.08
        case .dozing: 0.05
        case .sulky: -0.35
        }
    }

    /// Offener, runder Mund ("Oh!").
    var mouthOpen: CGFloat {
        switch self {
        case .surprised: 1
        case .yawning: 1.15
        default: 0
        }
    }

    /// Wie hoch (statt rund) der offene Mund ist: Gähnen = hohes, schmales Oval.
    var mouthStretch: CGFloat { self == .yawning ? 1.8 : 1 }

    /// Augen als geschlossene Bögen (∪) – beim Gähnen und im Schlaf.
    var closedEyes: Bool { self == .yawning || self == .dozing }

    /// Neigung der Augenbrauen (nil = keine Brauen sichtbar).
    /// Positiv: innere Enden nach unten (wütend), negativ: nach oben (traurig).
    var browTilt: Double? {
        switch self {
        case .angry: 24
        case .sad: -20
        case .worried: -14
        case .sulky: 16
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
    /// Im Schlaf: Kopf hebt/senkt sich leicht (Atmen).
    var breathIn = false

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
            MouthShape(curve: mood.mouthCurve, open: mood.mouthOpen, stretch: mood.mouthStretch)
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .frame(width: 13, height: 5)
                .offset(x: look.width * 0.4, y: 8 + look.height * 0.4)
        }
        .frame(width: 44, height: 30)
        // Eingenickt: Kopf sackt etwas nach unten und kippt leicht zur Seite
        .rotationEffect(.degrees(headTilt))
        .offset(y: headDrop + (mood == .dozing && breathIn ? -0.8 : 0))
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
        // (Stimmungswechsel werden dort animiert, wo sie ausgelöst werden – mit passendem Tempo.)
        .animation(.easeInOut(duration: 0.07), value: isBlinking)
        .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.8), value: look)
    }

    /// Kopfneigung je nach Phase (Grad).
    private var headTilt: Double {
        switch mood {
        case .dozing: -10
        case .nodding: -5
        default: 0
        }
    }

    /// Kopf nach unten (+) bzw. oben (−), in Punkten.
    private var headDrop: CGFloat {
        switch mood {
        case .dozing: 3.5
        case .nodding: 1.8
        case .yawning: -1.5
        case .fighting: -1.2   // zuckt kurz hoch
        default: 0
        }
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
                .opacity(mood == .joyful || mood.closedEyes ? 0 : 1)
            ClosedEyeShape()
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 7, height: 3)
                .opacity(mood.closedEyes ? 1 : 0)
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
    /// Höhe des offenen Munds im Verhältnis zur Breite (1 = rund, 2 = hohes Oval).
    var stretch: CGFloat = 1

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(curve, AnimatablePair(open, stretch)) }
        set { curve = newValue.first; open = newValue.second.first; stretch = newValue.second.second }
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
            let ow = r.width * (stretch > 1 ? 0.58 : 0.45) * open, oh = r.height * 1.3 * open * stretch
            p.addEllipse(in: CGRect(x: r.midX - ow / 2, y: r.midY - oh / 2, width: ow, height: oh))
        }
        return p
    }
}

/// Geschlossenes, lachendes Auge: ein Bogen nach oben (^).
/// Geschlossenes Auge: ein Bogen nach unten (∪) – beim Gähnen und im Schlaf.
struct ClosedEyeShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.35))
        return p
    }
}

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
    /// Nachts: gerade gähnen / eingenickt / aufgeschreckt (nil = einfach müde).
    @State private var nightMood: FaceMood?
    /// Beim Aufschrecken: hektischer Blick nach links/rechts (überschreibt den Maus-Blick).
    @State private var panicLook: CGSize?
    /// Wird gesetzt, wenn die Maus schnell bewegt wird, während er wegdöst oder schläft.
    @State private var wakeRequested = false
    /// Atmen im Schlaf (wechselt alle ~1,5 s).
    @State private var breathIn = false

    // Beleidigt sein (siehe BuddySulk.swift):
    /// Seitliche Verschiebung des Gesichts. 0 = Mitte, ±hiddenDistance = ganz weg.
    @State private var stageOffset: CGFloat
    /// Stimmung/Blick während Weggehen, Schmollen, Zurückkommen (überschreibt alles andere).
    @State private var stageMood: FaceMood?
    @State private var stageLook: CGSize?
    /// Eigene Hüpfer (z. B. Freude beim Zurückkommen).
    @State private var extraHops = 0

    /// So weit zur Seite ist er "weg" bzw. zeigt nur ein Auge.
    private static let hiddenDistance: CGFloat = 64
    private static let oneEyeDistance: CGFloat = 20

    init(model: IslandModel) {
        self.model = model
        // Schmollt er gerade, startet das Gesicht gleich versteckt (kein kurzes Aufblitzen).
        let away = model.presence == .away || model.presence == .returning
        _stageOffset = State(initialValue: away ? Self.hiddenDistance * model.sulkSide : 0)
    }

    var body: some View {
        Group {
            // Jede Minute neu bewerten (z. B. "müde" ab 23 Uhr, Tagesziele um 4 Uhr zurückgesetzt).
            TimelineView(.periodic(from: .now, by: 60)) { context in
                // Vorrang: Beleidigt-Ablauf > kurze Reaktion (z. B. Ziel erledigt) > Maus über Widget > Situation
                FaceDrawing(mood: stageMood ?? model.transientMood ?? model.hoverMood ?? nightMood ?? baseMood(now: context.date),
                            look: stageLook ?? panicLook ?? lookOffset,
                            isBlinking: isBlinking,
                            hops: model.hops + extraHops,
                            celebrations: model.celebrations,
                            breathIn: breathIn)
            }
            .offset(x: stageOffset)
            // Unsichtbarer "Türrahmen": Was weiter als ca. 25 pt zur Seite rutscht, blendet aus.
            // So sieht man beim Hereinlinsen nur ein Auge.
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0),
                                       .init(color: .black, location: 0.22),
                                       .init(color: .black, location: 0.78),
                                       .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: 64)
            }
        }
        .task { await blinkLoop() }
        .task { await nightLoop() }
        // Weggehen / Schmollen / Zurückkommen
        .task(id: model.presence) { await playPresence() }
        // Etwas erledigt, während er schmollt → "Hmpf." (schaut kurz weg)
        .onChange(of: model.sulkPeeks) {
            Task { await hmpf() }
        }
        // Schnelle Mausbewegung: weckt ihn, falls er gerade wegdöst oder schläft
        .onChange(of: model.nudges) {
            if let mood = nightMood, [.drowsy, .fighting, .nodding, .dozing].contains(mood) {
                wakeRequested = true
            }
        }
        // Dem Controller sagen, ob er gerade schläft (dann kein "wütend" durch Schütteln)
        .onChange(of: nightMood) { _, mood in
            model.isAsleep = [.drowsy, .fighting, .nodding, .dozing].contains(mood)
        }
    }

    // MARK: Beleidigt sein

    private func playPresence() async {
        switch model.presence {
        case .here:
            // Normalzustand – falls noch etwas vom Schmollen übrig ist, weich zurücksetzen.
            guard stageOffset != 0 || stageMood != nil else { return }
            withAnimation(.easeOut(duration: 0.3)) {
                stageOffset = 0; stageMood = nil; stageLook = nil
            }
        case .leaving:
            await leaveAnimation()
        case .away:
            await sulk()
        case .returning:
            await returnAnimation()
        }
    }

    /// Letzter böser Blick, dreht sich weg und rauscht zur Seite ab.
    private func leaveAnimation() async {
        let side = model.sulkSide
        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { stageMood = .angry; stageLook = nil }
        try? await Task.sleep(for: .seconds(0.45))
        withAnimation(.easeInOut(duration: 0.2)) { stageLook = CGSize(width: side * 3.5, height: 0) }
        try? await Task.sleep(for: .seconds(0.25))
        withAnimation(.easeIn(duration: 0.5)) { stageOffset = Self.hiddenDistance * side }
    }

    /// Schmollen beim Hover: linst wütend mit einem Auge vom Rand herein und starrt dich an.
    /// Hält man die Maus lange genug still darüber, verzeiht er.
    private func sulk() async {
        let side = model.sulkSide
        // Ist er gerade erst weggegangen (Blick noch abgewandt)? Dann länger draußen bleiben.
        let justLeft = stageLook != nil
        stageMood = .angry
        try? await Task.sleep(for: .seconds(justLeft ? 1.8 : 0.5))
        stageLook = nil
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.5)) { stageOffset = Self.oneEyeDistance * side }
        await watchForStillness()
    }

    /// Etwas erledigt, während er schmollt: kurz demonstrativ wegschauen, dann weiter wütend gucken.
    private func hmpf() async {
        guard model.presence == .away else { return }
        let side = model.sulkSide
        withAnimation(.easeInOut(duration: 0.15)) { stageLook = CGSize(width: side * 3.5, height: -1) }
        try? await Task.sleep(for: .seconds(0.9))
        guard model.presence == .away else { return }
        withAnimation(.easeInOut(duration: 0.3)) { stageLook = nil }
    }

    /// Prüft, ob die Maus ein paar Sekunden ganz ruhig über der (kleinen) Insel liegt.
    private func watchForStillness() async {
        var anchor = model.pointer
        var since = Date.now
        while !Task.isCancelled, model.presence == .away {
            try? await Task.sleep(for: .milliseconds(200))
            guard model.mode == .hover, let p = model.pointer else {
                anchor = model.pointer; since = .now; continue
            }
            if let a = anchor, hypot(p.x - a.x, p.y - a.y) < 4 {
                if Date.now.timeIntervalSince(since) >= IslandModel.stillSecondsToForgive {
                    model.comeBack()
                    return
                }
            } else {
                anchor = p; since = .now
            }
        }
    }

    /// Kommt vorsichtig zurück: erst ein Auge, skeptisch – dann ganz rein, freut sich.
    private func returnAnimation() async {
        let side = model.sulkSide
        withAnimation(.easeInOut(duration: 0.3)) { stageMood = .sulky; stageLook = nil }
        // Falls er noch ganz weg ist: erst wieder ein Auge zeigen
        if abs(stageOffset) > Self.oneEyeDistance + 1 {
            try? await Task.sleep(for: .seconds(0.3))
            withAnimation(.easeOut(duration: 0.6)) { stageOffset = Self.oneEyeDistance * side }
        }
        try? await Task.sleep(for: .seconds(1.2))      // mustert dich skeptisch
        withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { stageOffset = 0 }
        try? await Task.sleep(for: .seconds(0.6))
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { stageMood = .pleased }
        extraHops += 1                                  // kleiner Freudenhüpfer
        try? await Task.sleep(for: .seconds(1.0))
        withAnimation(.easeInOut(duration: 0.4)) { stageMood = nil }
    }

    /// Stimmung aus der Situation – wenn gerade keine kurzzeitige Stimmung aktiv ist.
    private func baseMood(now: Date) -> FaceMood {
        if BuddyTime.isNight(now) { return .sleepy }

        if !data.goals.isEmpty, data.goals.allSatisfy({ $0.isCompleted(at: now) }) { return .joyful }

        let hasOverdue = eventKit.reminders.contains { item in
            guard let due = item.due, !item.isCompleted else { return false }
            return item.dueHasTime ? due < now : Countdown.daysBetween(now, due) < 0
        }
        if hasOverdue { return .sad }

        return .happy
    }

    // MARK: Nachts: gähnen und einnicken

    /// Nachts macht der Buddy ab und zu etwas: gähnen (häufiger) oder kurz einnicken (seltener).
    /// - Erste Aktion 5–15 s nach dem Öffnen – damit man auch bei kurzem Reinschauen etwas sieht.
    /// - Danach Pausen von 30–90 s.
    /// - 65 % Gähnen (kurz), 35 % Einnicken (dauert ca. 20 s).
    /// Testmodus (`--sleepy-test`): abwechselnd alle 3–5 s.
    private func nightLoop() async {
        var nextIsYawn = true
        var first = true
        while !Task.isCancelled {
            let pause: Double
            if BuddyTime.sleepyTest {
                pause = .random(in: 3...5)
            } else {
                pause = first ? .random(in: 5...15) : .random(in: 30...90)
            }
            first = false
            try? await Task.sleep(for: .seconds(pause))
            // Nur wenn er gerade wirklich "einfach müde" ist – nicht während einer Reaktion.
            guard BuddyTime.isNight(.now), model.presence == .here,
                  model.transientMood == nil, model.hoverMood == nil else { continue }

            let yawn = BuddyTime.sleepyTest ? nextIsYawn : Double.random(in: 0..<1) < 0.65
            nextIsYawn.toggle()
            if yawn { await yawnOnce() } else { await dozeOff() }
        }
    }

    /// Gähnen: Augen zu, Mund weit auf – dann wieder müde.
    private func yawnOnce() async {
        setNightMood(.yawning, animation: .easeInOut(duration: 0.9))   // Mund geht langsam auf
        try? await Task.sleep(for: .seconds(1.9))                       // 0,9 s auf + 1 s halten
        setNightMood(nil, animation: .easeInOut(duration: 0.7))         // langsam wieder zu
    }

    /// Einnicken: kämpft gegen den Schlaf, verliert, schläft 6–10 s (atmet dabei),
    /// schreckt auf und schaut sich panisch um. Schnelle Mausbewegung weckt ihn jederzeit.
    private func dozeOff() async {
        wakeRequested = false

        // 1. Kampf gegen den Schlaf (ca. 8 s) – bricht ab, sobald er geweckt wird
        let steps: [(FaceMood, Animation, Double)] = [
            (.drowsy,   .easeInOut(duration: 1.4), 1.8),                            // Augen werden schwer
            (.fighting, .spring(response: 0.16, dampingFraction: 0.55), 0.7),       // Ruck! Augen auf
            (.drowsy,   .easeInOut(duration: 1.6), 1.2),                            // ...werden wieder schwer
            (.nodding,  .easeInOut(duration: 1.2), 1.4),                            // nickt halb weg
            (.fighting, .spring(response: 0.16, dampingFraction: 0.55), 0.6),       // Ruck! nochmal wach
            (.nodding,  .easeInOut(duration: 1.6), 1.3),                            // nickt wieder weg
            (.dozing,   .easeInOut(duration: 2.2), 2.2),                            // verliert: Kopf sackt ganz ab
        ]
        for (mood, animation, wait) in steps {
            setNightMood(mood, animation: animation)
            if await sleepUnlessWoken(wait) { return await wakeUp() }
        }

        // 2. Schlafen: 6–10 s, dabei ruhig atmen
        let sleepEnd = Date.now.addingTimeInterval(Double.random(in: 6...10))
        while Date.now < sleepEnd {
            withAnimation(.easeInOut(duration: 1.4)) { breathIn.toggle() }
            if await sleepUnlessWoken(1.5) { break }
        }
        withAnimation(.easeOut(duration: 0.2)) { breathIn = false }

        // 3. Aufwachen
        await wakeUp()
    }

    /// Aufschrecken, hektisch umschauen (links – rechts – links), wieder müde werden.
    private func wakeUp() async {
        wakeRequested = false
        setNightMood(.surprised, animation: .spring(response: 0.18, dampingFraction: 0.5))
        try? await Task.sleep(for: .milliseconds(150))
        for x in [-3.5, 3.5, -3.5] {
            withAnimation(.easeOut(duration: 0.14)) { panicLook = CGSize(width: x, height: -0.5) }
            try? await Task.sleep(for: .milliseconds(220))
        }
        withAnimation(.easeOut(duration: 0.2)) { panicLook = nil }
        try? await Task.sleep(for: .milliseconds(350))
        setNightMood(nil, animation: .easeInOut(duration: 0.9))   // ...und wieder müde
    }

    /// Wartet `seconds`, prüft dabei alle 0,1 s, ob er geweckt wurde.
    /// Gibt `true` zurück, wenn er geweckt wurde.
    private func sleepUnlessWoken(_ seconds: Double) async -> Bool {
        let end = Date.now.addingTimeInterval(seconds)
        while Date.now < end {
            if wakeRequested || Task.isCancelled { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return wakeRequested
    }

    private func setNightMood(_ mood: FaceMood?, animation: Animation) {
        withAnimation(animation) { nightMood = mood }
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
