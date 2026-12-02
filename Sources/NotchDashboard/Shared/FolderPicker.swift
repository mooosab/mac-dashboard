import AppKit

/// Zeigt den macOS-Dialog "Ordner auswählen".
@MainActor
enum FolderPicker {
    /// Gibt den Pfad des gewählten Ordners zurück, oder nil bei "Abbrechen".
    static func chooseFolder() -> String? {
        let dialog = NSOpenPanel()
        dialog.canChooseDirectories = true
        dialog.canChooseFiles = false
        dialog.allowsMultipleSelection = false
        dialog.prompt = "Verknüpfen"
        dialog.message = "Code-Ordner für dieses Projekt auswählen"
        dialog.directoryURL = FileManager.default.homeDirectoryForCurrentUser

        // Das Notch-Panel liegt über der Menüleiste – höher als jeder normale Dialog.
        // Der Ordner-Dialog läuft in einem eigenen System-Prozess, wir können ihn also
        // nicht einfach "darüber" legen. Deshalb blenden wir das Panel währenddessen aus.
        // Die Fenster-Inhalte (z. B. der offene Editor) bleiben dabei erhalten.
        let notchPanels = NSApp.windows.compactMap { $0 as? NotchPanel }.filter(\.isVisible)
        notchPanels.forEach { $0.orderOut(nil) }
        defer {
            // Danach wieder einblenden und Tastatur-Fokus zurück (für Esc / Eingaben).
            notchPanels.forEach {
                $0.orderFrontRegardless()
                $0.makeKey()
            }
        }

        NSApp.activate() // App nach vorne holen, damit der Dialog vorne erscheint
        return dialog.runModal() == .OK ? dialog.url?.path : nil
    }
}
