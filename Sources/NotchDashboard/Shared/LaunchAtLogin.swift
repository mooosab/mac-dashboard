import ServiceManagement

/// "Beim Anmelden starten" über Apples offizielle Schnittstelle (`SMAppService`).
/// macOS trägt die App dann selbst unter Systemeinstellungen → Allgemein → Anmeldeobjekte ein.
@MainActor
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Ein- oder ausschalten. Gibt eine Fehlermeldung zurück, falls es nicht geklappt hat.
    @discardableResult
    static func set(_ enabled: Bool) -> String? {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            return error.localizedDescription
        }
        // Manchmal muss man es in den Systemeinstellungen noch bestätigen.
        if SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
            return "Bitte in den Systemeinstellungen unter „Anmeldeobjekte“ erlauben."
        }
        return nil
    }
}
