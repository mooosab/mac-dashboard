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
            return CGSize(width: notch.width + wings + 36 + ears, height: notch.height + 6)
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
