import SwiftUI

// MARK: - Datentypen der Einstellungen

/// Ein Widget im Panel: welches, und ob es angezeigt wird. Die Reihenfolge im Array = Reihenfolge im Panel.
struct WidgetConfig: Codable, Equatable, Identifiable, Sendable {
    var kind: WidgetKind
    var isEnabled = true
    var id: WidgetKind { kind }
}

enum LocationMode: String, Codable, Sendable {
    case automatic, manual
}

/// Ein manuell gewählter Ort, z. B. aus der Stadtsuche.
struct ManualLocation: Codable, Equatable, Sendable {
    var name: String
    var coordinate: Coordinate
}

/// Eine Farbe, die sich speichern lässt (SwiftUI-`Color` selbst ist nicht `Codable`).
struct ThemeColor: Codable, Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    var color: Color { Color(red: red, green: green, blue: blue) }

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Wandelt eine beliebige SwiftUI-Farbe (z. B. aus dem Farbwähler) um.
    init(_ color: Color) {
        let resolved = color.resolve(in: EnvironmentValues())
        self.init(red: Double(resolved.red), green: Double(resolved.green), blue: Double(resolved.blue))
    }

    /// Vorgaben für die schnelle Auswahl. `nil` = Schwarz (Standard).
    static let presets: [(name: String, color: ThemeColor?)] = [
        ("Schwarz", nil),
        ("Blau", ThemeColor(red: 0.18, green: 0.38, blue: 0.90)),
        ("Lila", ThemeColor(red: 0.52, green: 0.32, blue: 0.88)),
        ("Pink", ThemeColor(red: 0.88, green: 0.30, blue: 0.62)),
        ("Rot", ThemeColor(red: 0.85, green: 0.22, blue: 0.26)),
        ("Orange", ThemeColor(red: 0.93, green: 0.52, blue: 0.16)),
        ("Grün", ThemeColor(red: 0.18, green: 0.65, blue: 0.40)),
        ("Türkis", ThemeColor(red: 0.10, green: 0.62, blue: 0.72)),
    ]
}

/// Alle Einstellungen der App.
struct AppSettings: Codable, Equatable, Sendable {
    var widgets: [WidgetConfig] = WidgetKind.allCases.map { WidgetConfig(kind: $0) }
    var locationMode: LocationMode = .automatic
    var manualLocation: ManualLocation?
    var prayer = PrayerSettings()
    /// Code-Projekte gelten so viele Tage als "aktiv".
    var codeProjectDays = 7
    /// Farbe der Insel beim Hover und des Panels. `nil` = Schwarz.
    var theme: ThemeColor?
    /// Lebendiges Gesicht in der Insel beim Hover.
    var showFace = true

    init() {}

    /// Eigenes Einlesen: Fehlt ein Feld (z. B. nach einem Update mit neuen Einstellungen),
    /// wird der Standardwert genommen, statt dass alles verloren geht.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        widgets = try c.decodeIfPresent([WidgetConfig].self, forKey: .widgets) ?? defaults.widgets
        locationMode = try c.decodeIfPresent(LocationMode.self, forKey: .locationMode) ?? defaults.locationMode
        manualLocation = try c.decodeIfPresent(ManualLocation.self, forKey: .manualLocation)
        prayer = try c.decodeIfPresent(PrayerSettings.self, forKey: .prayer) ?? defaults.prayer
        codeProjectDays = try c.decodeIfPresent(Int.self, forKey: .codeProjectDays) ?? defaults.codeProjectDays
        theme = try c.decodeIfPresent(ThemeColor.self, forKey: .theme)
        showFace = try c.decodeIfPresent(Bool.self, forKey: .showFace) ?? defaults.showFace

        // Neue Widgets aus späteren Versionen hinten anhängen.
        for kind in WidgetKind.allCases where !widgets.contains(where: { $0.kind == kind }) {
            widgets.append(WidgetConfig(kind: kind))
        }
    }

    /// Die eingeschalteten Widgets in der gewählten Reihenfolge.
    var enabledWidgets: [WidgetKind] {
        widgets.filter(\.isEnabled).map(\.kind)
    }
}

// MARK: - Speicher

/// Hält die Einstellungen, speichert sie automatisch in `UserDefaults`
/// und benachrichtigt Interessierte (z. B. Services) bei jeder Änderung.
@MainActor
@Observable
final class SettingsStore {
    var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            observers.forEach { $0(settings) }
        }
    }

    @ObservationIgnored private var observers: [(AppSettings) -> Void] = []
    @ObservationIgnored private let defaultsKey = "settings"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = saved
        } else {
            settings = AppSettings()
        }
    }

    /// Ruft `handler` sofort und bei jeder späteren Änderung auf.
    func observe(_ handler: @escaping (AppSettings) -> Void) {
        observers.append(handler)
        handler(settings)
    }

    /// Kurzform für die Views.
    var theme: Color? { settings.theme?.color }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }
}
