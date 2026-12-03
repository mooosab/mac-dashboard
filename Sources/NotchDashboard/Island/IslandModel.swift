import SwiftUI

/// Der Zustand der Insel. `@Observable` sorgt dafür, dass sich SwiftUI-Views
/// automatisch neu zeichnen, wenn sich eine Eigenschaft ändert.
@MainActor
@Observable
final class IslandModel {
    enum Mode {
        case idle      // Ruhezustand: verschmilzt mit der Notch
        case hover     // Maus darüber: etwas größer
        case expanded  // Aufgeklapptes Panel
    }

    private(set) var mode: Mode = .idle
    var geometry: NotchGeometry
    /// Gebets-Countdown in der geschlossenen Insel (nil = nichts anzeigen).
    private(set) var prayerStatus: IslandPrayerStatus?

    /// Kachel-Raster des Panels (hängt von der Zahl eingeschalteter Widgets ab).
    var expandedRows = 2
    var expandedColumns = 3
    /// Wird vom Zahnrad im Panel aufgerufen.
    @ObservationIgnored var onOpenSettings: (() -> Void)?

    /// Maximale Größe des aufgeklappten Panels (4 Spalten, 2 Reihen) – so groß ist das Fenster.
    static let expandedSize = CGSize(width: 1120, height: 640)
    static let threeColumnWidth: CGFloat = 860
    static let singleRowHeight: CGFloat = 380
    /// Breite der "Flügel" links und rechts der Notch, wenn ein Countdown läuft.
    static let wingWidth: CGFloat = 104

    /// Weiche, iPhone-artige Feder-Animation.
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.78)

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }

    /// Wechselt den Zustand – immer animiert.
    func setMode(_ newMode: Mode) {
        guard newMode != mode else { return }
        withAnimation(Self.spring) {
            mode = newMode
        }
    }

    // MARK: - Gesicht (beim Hover)

    /// Hervorlugen im Ruhezustand (nil = versteckt). Ablauf: siehe PeekView.swift.
    var peek: PeekState?

    // MARK: Beleidigt sein (Ablauf: siehe BuddySulk.swift)

    /// Ist der Buddy da – oder ist er beleidigt abgehauen?
    enum Presence {
        case here       // normal da
        case leaving    // geht gerade wütend weg
        case away       // schmollt (linst nur wütend vom Rand herein)
        case returning  // kommt vorsichtig zurück
    }
    var presence: Presence = .here
    /// Zu welcher Seite er gegangen ist (+1 = rechts, −1 = links).
    var sulkSide: CGFloat = 1
    /// Zähler: Jede Erhöhung = er linst kurz beleidigt herein (und verschwindet wieder).
    var sulkPeeks = 0
    /// Wie viele Besuche (Hover) er noch schmollt, bevor er zurückkommt.
    @ObservationIgnored var sulkVisitsLeft = 0

    /// Höhe des Streifens unter der Notch, in dem das Gesicht sitzt.
    static let faceBand: CGFloat = 30
    /// Gesicht anzeigen? (Einstellung)
    var showFace = true
    /// Mausposition auf dem Bildschirm – nur beim Hover gepflegt, damit die Augen folgen können.
    var pointer: CGPoint?
    /// Kurzzeitige Stimmung (z. B. überrascht, wütend). nil = Stimmung ergibt sich aus der Situation.
    private(set) var transientMood: FaceMood?
    @ObservationIgnored private var moodToken = 0

    /// Zeigt für `seconds` Sekunden eine bestimmte Stimmung, danach wieder die normale.
    func flash(_ mood: FaceMood, for seconds: Double) {
        moodToken += 1
        let token = moodToken
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { transientMood = mood }
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            // Nur zurücksetzen, wenn inzwischen keine neue Stimmung gesetzt wurde.
            guard token == moodToken else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { transientMood = nil }
        }
    }

    /// Stimmung, solange die Maus über einem bestimmten Widget ist (z. B. Tagesziele → freut sich).
    private(set) var hoverMood: FaceMood?
    /// Zähler für Freudensprünge (jede Erhöhung = ein Hüpfer).
    private(set) var hops = 0
    /// Zähler für große Feiern (jede Erhöhung = drei schnelle Hüpfer hintereinander).
    private(set) var celebrations = 0
    /// Zähler: schnelle Mausbewegung über der Insel (weckt den schlafenden Buddy).
    private(set) var nudges = 0
    /// Schläft der Buddy gerade (bzw. döst weg)? Dann macht Schütteln ihn nicht wütend.
    @ObservationIgnored var isAsleep = false
    @ObservationIgnored private var lastNudge: TimeInterval = 0

    /// Meldet eine schnelle Mausbewegung (höchstens alle 0,3 s).
    func nudge() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastNudge > 0.3 else { return }
        lastNudge = now
        nudges += 1
    }

    /// Reaktion auf eine Aktion, z. B. "Ziel erledigt": kurze Stimmung, optional mit Hüpfer.
    func react(_ mood: FaceMood, for seconds: Double = 1.5, hop: Bool = false) {
        guard showFace else { return }
        // Schmollt er? Dann reagiert er nicht – aber etwas Erledigtes stimmt ihn milder.
        if presence != .here {
            if mood == .joyful { appease() }
            return
        }
        flash(mood, for: seconds)
        if hop { hops += 1 }
    }

    /// Großer Jubel, z. B. wenn alle Tagesziele erledigt sind: strahlt und hüpft dreimal schnell.
    func celebrate(for seconds: Double = 2) {
        guard showFace else { return }
        if presence != .here { appease(); return }
        flash(.joyful, for: seconds)
        celebrations += 1
    }

    /// Setzt bzw. entfernt die Stimmung "Maus über Widget".
    func setHoverMood(_ mood: FaceMood?) {
        guard mood != hoverMood else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { hoverMood = mood }
    }

    /// Mittelpunkt des Gesichts in Bildschirm-Koordinaten (für die Blickrichtung).
    var faceCenterOnScreen: CGPoint {
        CGPoint(x: geometry.centerX,
                y: geometry.topY - geometry.notchSize.height - 3 - Self.faceBand / 2)
    }

    /// Zeigt/aktualisiert/versteckt den Gebets-Countdown – animiert.
    func setPrayerStatus(_ status: IslandPrayerStatus?) {
        guard status != prayerStatus else { return }
        withAnimation(Self.spring) {
            prayerStatus = status
        }
    }

    // MARK: - Maße (eine einzige Quelle für SwiftUI UND die Maus-Erkennung)

    /// Wie weit die oberen "Ohren" nach außen in die Menüleiste ragen
    /// (die kleinen nach innen gewölbten Ecken oben, wie bei der echten Notch).
    func earRadius(for mode: Mode) -> CGFloat {
        switch mode {
        case .idle: 6
        case .hover: 8
        case .expanded: 14
        }
    }

    /// Radius der unteren, runden Ecken.
    func bottomRadius(for mode: Mode) -> CGFloat {
        switch mode {
        case .idle: 10
        case .hover: 14
        case .expanded: 32
        }
    }

    /// Gesamtgröße der Form inklusive Ohren.
    func size(for mode: Mode) -> CGSize {
        let notch = geometry.notchSize
        let ears = 2 * earRadius(for: mode)
        // Bei laufendem Countdown ist die geschlossene Insel um zwei Flügel breiter.
        let wings = prayerStatus == nil ? 0 : 2 * Self.wingWidth
        switch mode {
        case .idle:
            return CGSize(width: notch.width + wings + ears, height: notch.height)
        case .hover:
            // Mit Gesicht: zusätzlicher Streifen unter der Notch.
            let face = showFace ? Self.faceBand : 0
            return CGSize(width: notch.width + wings + 36 + ears, height: notch.height + 6 + face)
        case .expanded:
            return CGSize(width: expandedColumns >= 4 ? Self.expandedSize.width : Self.threeColumnWidth,
                          height: expandedRows >= 2 ? Self.expandedSize.height : Self.singleRowHeight)
        }
    }

    /// Wo die Form gerade auf dem Bildschirm liegt (AppKit-Koordinaten).
    func screenRect(for mode: Mode) -> CGRect {
        let size = size(for: mode)
        return CGRect(
            x: geometry.centerX - size.width / 2,
            y: geometry.topY - size.height,
            width: size.width,
            height: size.height
        )
    }
}
