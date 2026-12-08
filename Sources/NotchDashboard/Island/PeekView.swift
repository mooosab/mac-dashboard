import SwiftUI

// MARK: - Zustand

/// Der Buddy lugt im Ruhezustand ab und zu seitlich hinter der Notch hervor.
struct PeekState: Equatable {
    enum Side { case left, right }

    let side: Side
    /// Wie weit er schon "um die Ecke" ist (Breite des sichtbaren Streifens in pt).
    /// 0 = ganz versteckt, ca. 24 = ein Auge, ca. 40 = beide Augen und Mund.
    var reveal: CGFloat = 0
    var look: CGSize = .zero
    var mood: FaceMood = .happy
    var isBlinking = false

    /// Richtung zur Notch-Mitte (für "schaut vorsichtig rein").
    var inward: CGFloat { side == .right ? -1 : 1 }

    static let faceWidth: CGFloat = 44
    static let fullReveal: CGFloat = 40
    static let oneEyeReveal: CGFloat = 24
}

// MARK: - Ansicht

/// Ein schwarzer Streifen wächst seitlich aus der Notch, das Gesicht schiebt sich mit hinaus.
/// Der Teil des Gesichts, der noch "hinter der Ecke" ist, liegt unter der echten
/// Kamera-Aussparung und ist deshalb unsichtbar – so sieht man erst nur ein Auge.
struct PeekView: View {
    let peek: PeekState
    let notchHeight: CGFloat

    /// Breite des Bereichs neben der Notch, in dem das Hervorlugen passiert.
    static let areaWidth: CGFloat = 56

    var body: some View {
        let w = Self.areaWidth
        let reveal = peek.reveal
        // Der Streifen reicht ein Stück unter die Notch (dort unsichtbar), damit an ihrer
        // runden Ecke keine Lücke entsteht. Rechts wächst er nach rechts, links gespiegelt.
        let overlap: CGFloat = 14
        let stripX = peek.side == .right ? -overlap : w - reveal
        // Die äußere Kante des Gesichts liegt immer an der äußeren Kante des Streifens.
        let faceX = peek.side == .right ? reveal - PeekState.faceWidth : w - reveal

        ZStack(alignment: .topLeading) {
            UnevenRoundedRectangle(
                bottomLeadingRadius: peek.side == .left ? 9 : 0,
                bottomTrailingRadius: peek.side == .right ? 9 : 0,
                style: .continuous
            )
            .fill(.black)
            .frame(width: reveal + overlap, height: notchHeight)
            .offset(x: stripX)

            FaceDrawing(mood: peek.mood, look: peek.look, isBlinking: peek.isBlinking)
                .frame(width: PeekState.faceWidth, height: IslandModel.faceBand)
                .offset(x: faceX, y: (notchHeight - IslandModel.faceBand) / 2)
        }
        .frame(width: w, height: notchHeight, alignment: .topLeading)
    }
}

// MARK: - Ablauf (5 Sekunden)

extension IslandModel {
    /// Testmodus: `./run.sh --peek-test` → er lugt alle 10 Sekunden hervor.
    static let peekTest = CommandLine.arguments.contains("--peek-test")

    /// Startet die Schleife: normal alle 20–40 min (Schnitt 30), im Testmodus alle 10 s.
    func startPeeking() {
        Task { [weak self] in
            var first = true
            while !Task.isCancelled {
                let wait = Self.peekTest ? (first ? 2 : 5) : Double.random(in: 20 * 60...40 * 60)
                first = false
                try? await Task.sleep(for: .seconds(wait))
                await self?.peekOnce()   // dauert 5 s → im Testmodus beginnt alle 10 s ein neuer
            }
        }
    }

    /// Bricht das Hervorlugen sofort ab (z. B. weil die Maus kommt).
    func cancelPeek() {
        guard peek != nil else { return }
        withAnimation(.easeOut(duration: 0.15)) { peek = nil }
    }

    /// Einmal vorsichtig um die Ecke schauen – genau 5 Sekunden.
    func peekOnce() async {
        // Nur im Ruhezustand, mit eingeschaltetem Gesicht und ohne Gebets-Countdown (der belegt die Seiten).
        guard mode == .idle, showFace, presence == .here, prayerStatus == nil, peek == nil else { return }

        var state = PeekState(side: Bool.random() ? .left : .right)
        state.mood = BuddyTime.isNight(.now) ? .sleepy : .happy
        peek = state
        let inward = state.inward

        // Jeder Schritt bricht ab, sobald der Buddy nicht mehr im Ruhezustand ist.
        guard await peekStep(1.2, .easeInOut(duration: 1.2), { $0.reveal = PeekState.oneEyeReveal }),         // 1. erst nur ein Auge
              await peekStep(0.4, .easeInOut(duration: 0.3), { $0.look = CGSize(width: inward * 1.8, height: 0) }),  // 2. schaut vorsichtig zur Mitte
              await peekStep(0.4, .easeInOut(duration: 0.3), { $0.look = CGSize(width: inward * 1, height: -2) }),   //    ...und nach oben
              await peekStep(0.9, .spring(response: 0.6, dampingFraction: 0.8), {                                    // 3. traut sich raus
                  $0.reveal = PeekState.fullReveal; $0.look = .zero
              }),
              await peekStep(0.5, .easeInOut(duration: 0.3), { $0.look = CGSize(width: -inward * 3, height: 0) }),  // 4. schaut nach außen
              await peekStep(0.5, .easeInOut(duration: 0.3), { $0.look = CGSize(width: inward * 3, height: 0) }),   //    ...und wieder rein
              await peekStep(0.1, .easeInOut(duration: 0.05), { $0.isBlinking = true }),                            //    blinzelt
              await peekStep(0.0, .easeInOut(duration: 0.05), { $0.isBlinking = false }),
              await peekStep(1.0, .easeIn(duration: 1.0), { $0.reveal = 0; $0.look = .zero })                       // 5. zieht sich zurück
        else { return }

        peek = nil
    }

    /// Ändert den Zustand animiert und wartet dann. Gibt `false` zurück, wenn abgebrochen wurde.
    private func peekStep(_ seconds: Double, _ animation: Animation,
                          _ change: (inout PeekState) -> Void) async -> Bool {
        guard mode == .idle, var state = peek else { cancelPeek(); return false }
        change(&state)
        withAnimation(animation) { peek = state }
        if seconds > 0 { try? await Task.sleep(for: .seconds(seconds)) }
        guard mode == .idle, peek != nil else { cancelPeek(); return false }
        return true
    }
}
