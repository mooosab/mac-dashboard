import AppKit
import SwiftUI

/// Öffnet das Einstellungsfenster (ein ganz normales macOS-Fenster mit SwiftUI-Inhalt).
/// Das Fenster wird beim ersten Öffnen erzeugt und danach wiederverwendet.
@MainActor
final class SettingsWindowController {
    private let services: AppServices
    private var window: NSWindow?

    init(services: AppServices) {
        self.services = services
    }

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView().withServices(services))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Notch Dashboard – Einstellungen"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false // beim Schließen nur verstecken, nicht löschen
            window.acceptsMouseMovedEvents = true // damit die Insel-Hover auch hier funktioniert
            // Fenster immer auf den Schreibtisch (Space) holen, auf dem man gerade ist –
            // sonst springt macOS zu dem Schreibtisch, auf dem es zuerst geöffnet wurde.
            // .fullScreenAuxiliary: darf auch neben einer Vollbild-App erscheinen.
            window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
            window.center()
            self.window = window
        }
        // Unsere App hat kein Dock-Icon → explizit nach vorne holen.
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
