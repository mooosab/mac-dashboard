import SwiftUI

/// Sammelt alle Services an einer Stelle. Der AppDelegate erzeugt das einmal,
/// und alle Views bekommen die Services über die SwiftUI-Environment.
@MainActor
final class AppServices {
    let settings = SettingsStore()
    let eventKit = EventKitService()
    let location = LocationService()
    let prayer: PrayerTimeService
    let weather: WeatherService
    let codeProjects = ClaudeProjectsScanner()
    let data = DataStore()

    init() {
        // Gebetszeiten und Wetter brauchen den Standort.
        prayer = PrayerTimeService(location: location)
        weather = WeatherService(location: location)

        // Einstellungen an die Services weitergeben – jetzt und bei jeder Änderung.
        settings.observe { [weak self] s in
            self?.apply(s)
        }
    }

    private func apply(_ s: AppSettings) {
        prayer.settings = s.prayer
        prayer.islandCountdownEnabled = s.enabledWidgets.contains(.prayer)
        codeProjects.activeDays = s.codeProjectDays

        let manual = s.locationMode == .manual ? s.manualLocation?.coordinate : nil
        if manual != location.manualCoordinate {
            location.manualCoordinate = manual
            Task { await weather.refreshIfNeeded() } // Wetter für den neuen Ort holen
        }
    }

    /// Startet alles, was im Hintergrund laufen soll.
    func start() {
        prayer.start()
        weather.start()
        codeProjects.refresh()
        Task { await eventKit.requestAccess() }
    }
}

extension View {
    /// Macht alle Services für diese View und alle Unter-Views verfügbar
    /// (abrufbar z. B. mit `@Environment(WeatherService.self)`).
    func withServices(_ services: AppServices) -> some View {
        self
            .environment(services.settings)
            .environment(services.eventKit)
            .environment(services.location)
            .environment(services.prayer)
            .environment(services.weather)
            .environment(services.codeProjects)
            .environment(services.data)
    }
}
