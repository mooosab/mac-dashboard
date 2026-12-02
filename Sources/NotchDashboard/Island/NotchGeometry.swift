import AppKit

/// Beschreibt, wo die Notch auf einem Bildschirm sitzt.
/// Alle Werte in Bildschirm-Koordinaten von AppKit (Ursprung unten links!).
struct NotchGeometry: Equatable {
    /// Der Bildschirm, auf dem die Insel sitzt.
    let screenFrame: CGRect
    /// Breite und Höhe der echten Notch (bzw. der Ersatz-Pille).
    let notchSize: CGSize
    /// Horizontale Mitte der Notch.
    let centerX: CGFloat
    /// true = echte Notch vorhanden, false = externer Monitor (Fallback-Pille).
    let hasNotch: Bool

    /// Oberkante des Bildschirms – dort hängt die Insel.
    var topY: CGFloat { screenFrame.maxY }

    /// Ermittelt die Notch-Geometrie für einen Bildschirm.
    static func measure(_ screen: NSScreen) -> NotchGeometry {
        let frame = screen.frame

        // Bei Notch-Bildschirmen liefert macOS die freien Flächen links und rechts der Notch.
        // Die Notch ist genau die Lücke dazwischen.
        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = right.minX - left.maxX
            return NotchGeometry(
                screenFrame: frame,
                notchSize: CGSize(width: width, height: screen.safeAreaInsets.top),
                centerX: left.maxX + width / 2,
                hasNotch: true
            )
        }

        // Fallback ohne Notch: kleine Pille, so hoch wie die Menüleiste.
        let menuBarHeight = max(frame.maxY - screen.visibleFrame.maxY, 24)
        return NotchGeometry(
            screenFrame: frame,
            notchSize: CGSize(width: 160, height: menuBarHeight),
            centerX: frame.midX,
            hasNotch: false
        )
    }

    /// Bevorzugt den eingebauten Bildschirm mit Notch, sonst den Hauptbildschirm.
    static func preferredScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main
    }
}
