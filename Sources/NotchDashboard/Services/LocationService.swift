import CoreLocation
import AppKit

/// Ein einfacher Breiten-/Längengrad (eigener Typ, damit die Views CoreLocation nicht kennen müssen).
struct Coordinate: Equatable, Codable, Sendable {
    let latitude: Double
    let longitude: Double
}

/// Ermittelt den Standort per CoreLocation.
/// Die letzte bekannte Position wird gespeichert, damit Gebetszeiten auch
/// direkt nach dem Start (und offline) sofort verfügbar sind.
/// Phase 5 ergänzt einen manuellen Standort.
@MainActor
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    /// Per CoreLocation ermittelter Standort.
    private(set) var automaticCoordinate: Coordinate?
    /// Manuell gesetzter Standort aus den Einstellungen (hat Vorrang).
    var manualCoordinate: Coordinate?
    private(set) var access: AccessState = .notAsked

    /// Der Standort, den Gebetszeiten und Wetter verwenden.
    var coordinate: Coordinate? { manualCoordinate ?? automaticCoordinate }

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let defaultsKey = "lastKnownCoordinate"

    override init() {
        super.init()
        // Zuletzt bekannten Standort laden.
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode(Coordinate.self, from: data) {
            automaticCoordinate = saved
        }
        // Für Gebetszeiten/Wetter reicht Stadt-Genauigkeit (schont Akku, geht schneller).
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        // Ab hier meldet sich CoreLocation über die Delegate-Methoden unten
        // (u. a. sofort mit dem aktuellen Berechtigungsstatus).
        manager.delegate = self
    }

    /// Fragt erneut nach dem Standort (z. B. einmal am Tag).
    func refresh() {
        if access == .granted { manager.requestLocation() }
    }

    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Interne Verarbeitung (auf dem Main-Thread)

    private func handleAuthorization(_ status: CLAuthorizationStatus) {
        switch status {
        case .notDetermined:
            access = .notAsked
            manager.requestWhenInUseAuthorization() // zeigt den Systemdialog
        case .denied, .restricted:
            access = .denied
        default:
            access = .granted
            manager.requestLocation()
        }
    }

    private func handleLocation(_ newCoordinate: Coordinate) {
        automaticCoordinate = newCoordinate
        if let data = try? JSONEncoder().encode(newCoordinate) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    // MARK: - CLLocationManagerDelegate
    // Diese Methoden sind `nonisolated`, weil CoreLocation sie nicht garantiert auf dem
    // Main-Thread aufruft. Wir ziehen nur die Werte heraus und springen dann per
    // `Task { @MainActor in … }` sicher auf den Main-Thread.

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.handleAuthorization(status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        let coordinate = Coordinate(latitude: c.latitude, longitude: c.longitude)
        Task { @MainActor in self.handleLocation(coordinate) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        print("Standort konnte nicht ermittelt werden: \(error.localizedDescription)")
    }
}
