import AppKit

/// Der AppDelegate bekommt die Lebenszyklus-Ereignisse der App (z. B. "fertig gestartet").
/// Hier erzeugen wir die zentralen Objekte.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Alle Datenquellen (Einstellungen, Kalender, Gebetszeiten, Wetter, …).
    private let services = AppServices()
    private lazy var settingsWindow = SettingsWindowController(services: services)
    /// Steuert Insel + Panel. Muss gehalten werden, sonst würde es sofort freigegeben.
    private var islandController: IslandController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        services.start()
        islandController = IslandController(services: services) { [weak self] in
            self?.settingsWindow.show()
        }
    }
}
