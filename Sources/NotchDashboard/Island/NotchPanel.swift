import AppKit

/// Ein randloses, transparentes Fenster, das über der Menüleiste schwebt.
/// "Panel" + `.nonactivatingPanel` heißt: Ein Klick darauf holt die App nicht
/// in den Vordergrund – die App, in der du gerade arbeitest, bleibt aktiv.
final class NotchPanel: NSPanel {
    init(contentRect: CGRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear       // nur die schwarze SwiftUI-Form ist sichtbar
        hasShadow = false              // Schatten zeichnet SwiftUI selbst
        isMovable = false
        isFloatingPanel = true
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        // Immer dunkles Erscheinungsbild (Textfelder, Buttons usw. passend zum schwarzen Panel).
        appearance = NSAppearance(named: .darkAqua)

        // Über der Menüleiste.
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)

        // Auf allen Spaces, auch neben Vollbild-Apps, nicht in Cmd+Tab / Exposé.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }

    /// Nötig, damit das Panel im aufgeklappten Zustand Tastatur (Esc) empfangen kann.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
