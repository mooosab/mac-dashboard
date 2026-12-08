import Adhan
import AppKit

// MARK: - Datentypen

/// Die Zeiten eines Tages. `sunrise` ist kein Gebet, wird aber mit angezeigt.
enum Prayer: String, CaseIterable, Sendable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha

    var name: String {
        switch self {
        case .fajr: "Fajr"
        case .sunrise: "Sonnenaufgang"
        case .dhuhr: "Dhuhr"
        case .asr: "Asr"
        case .maghrib: "Maghrib"
        case .isha: "Isha"
        }
    }

    /// SF-Symbol für die Anzeige.
    var symbol: String {
        switch self {
        case .fajr: "sun.haze"
        case .sunrise: "sunrise"
        case .dhuhr: "sun.max"
        case .asr: "sun.min"
        case .maghrib: "sunset"
        case .isha: "moon.stars"
        }
    }

    /// Sonnenaufgang zählt nicht als Gebet (kein Countdown in der Insel).
    var isPrayer: Bool { self != .sunrise }
}

struct PrayerTime: Identifiable, Equatable, Sendable {
    let prayer: Prayer
    let time: Date
    var id: Date { time }
}

/// Was die geschlossene Insel gerade anzeigen soll.
enum IslandPrayerStatus: Equatable, Sendable {
    case countdown(name: String, minutes: Int) // "Asr · 12 min"
    case now(name: String)                     // "Jetzt: Asr"
}

/// Berechnungsmethoden (Auswahl in den Einstellungen ab Phase 5).
enum PrayerMethod: String, CaseIterable, Codable, Sendable {
    case diyanet, muslimWorldLeague, northAmerica, egyptian, ummAlQura,
         karachi, moonsighting, dubai, kuwait, qatar, singapore, tehran

    var displayName: String {
        switch self {
        case .diyanet: "Diyanet (Türkei)"
        case .muslimWorldLeague: "Muslim World League"
        case .northAmerica: "ISNA (Nordamerika)"
        case .egyptian: "Ägypten"
        case .ummAlQura: "Umm al-Qura (Mekka)"
        case .karachi: "Karachi"
        case .moonsighting: "Moonsighting Committee"
        case .dubai: "Dubai"
        case .kuwait: "Kuwait"
        case .qatar: "Katar"
        case .singapore: "Singapur"
        case .tehran: "Teheran"
        }
    }

    /// Übersetzung in den Typ der Adhan-Library.
    var adhan: CalculationMethod {
        switch self {
        case .diyanet: .turkey
        case .muslimWorldLeague: .muslimWorldLeague
        case .northAmerica: .northAmerica
        case .egyptian: .egyptian
        case .ummAlQura: .ummAlQura
        case .karachi: .karachi
        case .moonsighting: .moonsightingCommittee
        case .dubai: .dubai
        case .kuwait: .kuwait
        case .qatar: .qatar
        case .singapore: .singapore
        case .tehran: .tehran
        }
    }
}

/// Feste Minuten-Korrektur pro Zeit (+ = später, − = früher).
/// Damit lassen sich die berechneten Zeiten an eine offizielle Quelle angleichen.
struct MinuteAdjustments: Codable, Sendable, Equatable {
    var fajr = 0, sunrise = 0, dhuhr = 0, asr = 0, maghrib = 0, isha = 0

    /// Welches Feld zu welcher Zeit gehört (für die Einstellungen).
    static func keyPath(for prayer: Prayer) -> WritableKeyPath<MinuteAdjustments, Int> {
        switch prayer {
        case .fajr: \.fajr
        case .sunrise: \.sunrise
        case .dhuhr: \.dhuhr
        case .asr: \.asr
        case .maghrib: \.maghrib
        case .isha: \.isha
        }
    }
}

/// Einstellungen für Gebetszeiten (bearbeitbar im Einstellungsfenster).
struct PrayerSettings: Codable, Equatable, Sendable {
    var method: PrayerMethod = .diyanet
    /// Diyanet rechnet mit dem ersten Asr (Asr-ı evvel) → Standard: aus.
    var hanafiAsr = false
    /// Abgeglichen am 02.12.2026 mit der App "Islam Vakti" (Diyanet).
    var adjustments = MinuteAdjustments(fajr: -1, sunrise: -1, dhuhr: -1, asr: 1, maghrib: 0, isha: -6)
    /// So viele Minuten vor dem Gebet erscheint der Countdown in der Insel (5–30).
    var leadMinutes = 15
    var playSound = true
}

// MARK: - Service

/// Berechnet die Gebetszeiten offline (Adhan) und steuert den Countdown in der Insel.
@MainActor
@Observable
final class PrayerTimeService {
    /// Alle sechs Zeiten von heute (inkl. Sonnenaufgang).
    private(set) var today: [PrayerTime] = []
    /// Fajr von morgen – das "nächste Gebet" nach Isha.
    private(set) var tomorrowFajr: PrayerTime?
    private(set) var islandStatus: IslandPrayerStatus?

    var settings = PrayerSettings() {
        didSet {
            guard settings != oldValue else { return }
            recalculate(now: .now)
            updateIslandStatus(now: .now) // z. B. neue Vorlaufzeit sofort anwenden
        }
    }

    /// Countdown in der Insel erlaubt? Aus, wenn das Gebetszeiten-Widget ausgeschaltet ist –
    /// dann erscheint oben weder Countdown noch "Jetzt: …" (und auch kein Hinweiston).
    var islandCountdownEnabled = true {
        didSet {
            guard islandCountdownEnabled != oldValue else { return }
            updateIslandStatus(now: .now) // sofort ein- bzw. ausblenden
        }
    }

    /// Spielt den Hinweiston einmal ab (auch für "Ton testen" in den Einstellungen).
    func playSound() {
        NSSound(named: "Glass")?.play()
    }

    /// Wird aufgerufen, wenn sich die Anzeige in der Insel ändern soll.
    @ObservationIgnored var onIslandStatusChange: ((IslandPrayerStatus?) -> Void)?

    @ObservationIgnored private let location: LocationService
    @ObservationIgnored private var calculatedDay: Date?
    @ObservationIgnored private var calculatedCoordinate: Coordinate?
    /// Für welche Gebetszeiten der Ton schon gespielt wurde (nicht doppelt abspielen).
    @ObservationIgnored private var soundPlayedFor: Set<Date> = []
    /// Testmodus: `./run.sh --prayer-test` simuliert ein Gebet in 90 Sekunden.
    @ObservationIgnored private var testPrayerTime: Date?
    @ObservationIgnored private var tickTask: Task<Void, Never>?

    init(location: LocationService) {
        self.location = location
        if CommandLine.arguments.contains("--prayer-test") {
            testPrayerTime = Date.now.addingTimeInterval(90)
        }
    }

    /// Startet den Takt: alle 5 Sekunden prüfen, ob sich etwas ändern muss.
    func start() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    /// Das nächste der fünf Gebete (nach Isha: Fajr von morgen).
    func nextPrayer(after now: Date) -> PrayerTime? {
        today.first { $0.prayer.isPrayer && $0.time > now } ?? tomorrowFajr
    }

    // MARK: Takt

    private func tick() {
        let now = Date.now
        let day = Calendar.current.startOfDay(for: now)
        // Neu berechnen, wenn ein neuer Tag beginnt oder sich der Standort geändert hat.
        if day != calculatedDay || location.coordinate != calculatedCoordinate {
            if day != calculatedDay { location.refresh() }
            recalculate(now: now)
        }
        updateIslandStatus(now: now)
    }

    private func recalculate(now: Date) {
        guard let coordinate = location.coordinate else {
            today = []
            tomorrowFajr = nil
            return
        }
        let day = Calendar.current.startOfDay(for: now)
        today = Self.times(for: day, at: coordinate, settings: settings)
        if let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: day) {
            tomorrowFajr = Self.times(for: tomorrow, at: coordinate, settings: settings).first
        }
        calculatedDay = day
        calculatedCoordinate = coordinate
    }

    /// Die eigentliche Berechnung mit der Adhan-Library.
    private static func times(for day: Date, at coordinate: Coordinate, settings: PrayerSettings) -> [PrayerTime] {
        let components = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: day)
        var params = settings.method.adhan.params
        params.madhab = settings.hanafiAsr ? .hanafi : .shafi
        // Eigene Korrekturen (kommen zusätzlich zu den eingebauten Diyanet-Korrekturen von Adhan).
        let a = settings.adjustments
        params.adjustments = PrayerAdjustments(
            fajr: a.fajr, sunrise: a.sunrise, dhuhr: a.dhuhr,
            asr: a.asr, maghrib: a.maghrib, isha: a.isha
        )

        guard let p = PrayerTimes(
            coordinates: Coordinates(latitude: coordinate.latitude, longitude: coordinate.longitude),
            date: components,
            calculationParameters: params
        ) else { return [] }

        return [
            PrayerTime(prayer: .fajr, time: p.fajr),
            PrayerTime(prayer: .sunrise, time: p.sunrise),
            PrayerTime(prayer: .dhuhr, time: p.dhuhr),
            PrayerTime(prayer: .asr, time: p.asr),
            PrayerTime(prayer: .maghrib, time: p.maghrib),
            PrayerTime(prayer: .isha, time: p.isha),
        ]
    }

    // MARK: Insel-Countdown

    /// Ablauf: unsichtbar → Countdown (X min vorher) → "Jetzt: …" (1 min) → unsichtbar.
    private func updateIslandStatus(now: Date) {
        // Alle relevanten Zeitpunkte (nur echte Gebete, plus ggf. Test-Gebet).
        var candidates: [(name: String, time: Date)] = today
            .filter { $0.prayer.isPrayer }
            .map { ($0.prayer.name, $0.time) }
        if let fajr = tomorrowFajr { candidates.append((fajr.prayer.name, fajr.time)) }
        if let test = testPrayerTime { candidates.append(("Test", test)) }

        var status: IslandPrayerStatus?

        if !islandCountdownEnabled {
            // Widget ausgeschaltet → nichts anzeigen (status bleibt nil).
        } else if let current = candidates.first(where: { now >= $0.time && now.timeIntervalSince($0.time) < 60 }) {
            // Gebetszeit ist gerade erreicht.
            status = .now(name: current.name)
            if settings.playSound, !soundPlayedFor.contains(current.time) {
                soundPlayedFor.insert(current.time)
                playSound()
            }
        } else if let next = candidates.filter({ $0.time > now }).min(by: { $0.time < $1.time }) {
            let seconds = next.time.timeIntervalSince(now)
            if seconds <= Double(settings.leadMinutes * 60) {
                status = .countdown(name: next.name, minutes: Int((seconds / 60).rounded(.up)))
            }
        }

        if status != islandStatus {
            islandStatus = status
            onIslandStatusChange?(status)
        }
    }
}
