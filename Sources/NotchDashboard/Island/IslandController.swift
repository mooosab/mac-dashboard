import AppKit
import SwiftUI

/// Verbindet AppKit (Fenster, Maus, Tastatur) mit dem SwiftUI-Zustand der Insel.
///
/// Wie die Maus-Erkennung funktioniert:
/// Das Panel ist dauerhaft so groß wie der aufgeklappte Zustand, aber größtenteils
/// durchsichtig. Damit die Menüleiste darunter klickbar bleibt, ignoriert das Panel
/// im Ruhezustand alle Maus-Ereignisse. Die Mausposition beobachten wir stattdessen
/// über "Event-Monitore" und prüfen selbst, ob sie über der Insel liegt.
@MainActor
final class IslandController {
    private let model: IslandModel
    private let panel: NotchPanel
    /// Gemerkte Monitor-Objekte, damit sie aktiv bleiben.
    private var monitors: [Any] = []
    /// Letzte Mausbewegungen über der Insel (zum Erkennen von "Schütteln").
    private var recentMoves: [(time: TimeInterval, x: CGFloat)] = []
    /// Seit wann wird er am Stück geschüttelt (nil = gerade nicht)? Und wann zuletzt?
    private var shakeStreakStart: TimeInterval?
    private var lastShake: TimeInterval = 0

    /// Zusätzlicher Rand für die Panel-Größe, damit der Schatten nicht abgeschnitten wird.
    private static let shadowPadding: CGFloat = 30

    /// Öffnet das Einstellungsfenster (kommt vom AppDelegate).
    private let openSettings: () -> Void

    init(services: AppServices, openSettings: @escaping () -> Void) {
        let screen = NotchGeometry.preferredScreen() ?? NSScreen.screens[0]
        model = IslandModel(geometry: NotchGeometry.measure(screen))
        panel = NotchPanel(contentRect: .zero)
        self.openSettings = openSettings
        let prayer = services.prayer

        // Alle Services für die Views verfügbar machen (siehe AppServices.swift).
        let rootView = IslandView(model: model)
            .withServices(services)
        let hosting = NSHostingView(rootView: rootView)
        hosting.sizingOptions = [] // SwiftUI soll die Fenstergröße NICHT verändern
        panel.contentView = hosting

        layoutPanel()
        updateMouseInteractivity()
        panel.orderFrontRegardless()

        installMonitors()
        observeScreenChanges()

        // Gebets-Countdown: Wenn der Service eine neue Anzeige meldet, passt sich die Insel an.
        model.setPrayerStatus(prayer.islandStatus)
        prayer.onIslandStatusChange = { [weak self] status in
            self?.model.setPrayerStatus(status)
        }

        // Panel-Größe an die Anzahl eingeschalteter Widgets anpassen (Reihen und Spalten).
        services.settings.observe { [weak self] settings in
            let count = settings.enabledWidgets.count
            withAnimation(IslandModel.spring) {
                self?.model.expandedRows = DashboardView.rows(for: count)
                self?.model.expandedColumns = DashboardView.columns(for: count)
                self?.model.showFace = settings.showFace
            }
        }

        // Zahnrad im Panel → Einstellungen.
        // Ab und zu im Ruhezustand hinter der Notch hervorlugen (Testmodus: --peek-test).
        model.startPeeking()

        model.onOpenSettings = { [weak self] in
            self?.showSettings()
        }
    }

    /// Panel zuklappen und Einstellungsfenster öffnen.
    private func showSettings() {
        collapse()
        openSettings()
    }

    // MARK: - Fenster positionieren

    /// Setzt das Panel oben mittig über die Notch.
    private func layoutPanel() {
        let g = model.geometry
        let size = IslandModel.expandedSize
        let pad = Self.shadowPadding
        let frame = CGRect(
            x: g.centerX - size.width / 2 - pad,
            y: g.topY - size.height - pad,
            width: size.width + 2 * pad,
            height: size.height + pad
        )
        panel.setFrame(frame, display: true)
    }

    /// Wird aufgerufen, wenn Bildschirme an-/abgesteckt oder Auflösungen geändert werden.
    private func observeScreenChanges() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let screen = NotchGeometry.preferredScreen() else { return }
                self.model.geometry = NotchGeometry.measure(screen)
                self.layoutPanel()
            }
        }
    }

    // MARK: - Zustandswechsel

    private func setMode(_ mode: IslandModel.Mode) {
        model.setMode(mode)
        updateMouseInteractivity()
    }

    /// Im Ruhezustand lässt das Panel alle Klicks durch (zur Menüleiste darunter).
    private func updateMouseInteractivity() {
        panel.ignoresMouseEvents = (model.mode == .idle)
    }

    private func expand() {
        setMode(.expanded)
        // Key-Fenster werden, damit Esc ankommt.
        panel.makeKey()
    }

    private func collapse() {
        guard model.mode == .expanded else { return }
        // Solange ein Dialog läuft (z. B. "Ordner wählen…"), nie zuklappen –
        // sonst ginge der offene Editor samt Auswahl verloren.
        guard NSApp.modalWindow == nil else { return }
        model.setHoverMood(nil)   // Widget-Stimmung gehört zum offenen Panel
        setMode(.idle)
        // Tastatur-Fokus an die vorherige App zurückgeben.
        if panel.isKeyWindow {
            panel.orderOut(nil)
            panel.orderFrontRegardless()
        }
        // Falls die Maus noch über der Insel ist, direkt in den Hover-Zustand.
        // (Zählt nicht als neuer Besuch – man war ja die ganze Zeit da.)
        handleMouseMoved(to: NSEvent.mouseLocation, isNewVisit: false)
    }

    // MARK: - Maus & Tastatur

    private func installMonitors() {
        // "Global": Ereignisse, die an ANDERE Apps gehen (z. B. Maus über der Menüleiste).
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.handleMouseMoved(to: NSEvent.mouseLocation) }
        }) { monitors.append(m) }

        // Klick irgendwo anders → Panel schließen.
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.collapse() }
        }) { monitors.append(m) }

        // "Lokal": Ereignisse, die an UNSER Panel gehen. Rückgabe nil = Ereignis verschlucken.
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown, .keyDown], handler: { [weak self] event in
            let consumed = MainActor.assumeIsolated {
                self?.handleLocal(event) ?? false
            }
            return consumed ? nil : event
        }) { monitors.append(m) }
    }

    /// Gibt `true` zurück, wenn das Ereignis "verschluckt" werden soll.
    private func handleLocal(_ event: NSEvent) -> Bool {
        // Während ein Dialog läuft, gehören alle Ereignisse dem Dialog.
        if NSApp.modalWindow != nil { return false }

        // Ereignisse in ANDEREN Fenstern unserer App (Einstellungen, Auswahlmenüs …):
        if let window = event.window, window !== panel {
            // Klick ins Einstellungsfenster (hat eine Titelleiste) zählt als "außerhalb".
            // Klicks in Auswahlmenüs (ohne Titelleiste) dagegen nicht – und auch nicht,
            // solange ein Dialog läuft (z. B. "Ordner wählen…" aus dem Panel heraus).
            if event.type == .leftMouseDown || event.type == .rightMouseDown,
               window.styleMask.contains(.titled),
               NSApp.modalWindow == nil {
                collapse()
            }
            // Mausbewegungen trotzdem auswerten, damit die Hover auch funktioniert,
            // während das Einstellungsfenster vorne ist.
            if event.type != .mouseMoved { return false }
        }

        let location = NSEvent.mouseLocation
        let islandRect = model.screenRect(for: model.mode)

        switch event.type {
        case .mouseMoved:
            handleMouseMoved(to: location)

        case .leftMouseDown:
            if model.mode == .hover, islandRect.insetBy(dx: -6, dy: -6).contains(location) {
                expand()
                return true
            }
            if model.mode == .expanded, !islandRect.contains(location) {
                // Klick in den durchsichtigen Teil des Panels = "außerhalb".
                collapse()
                return true
            }

        case .rightMouseDown:
            if islandRect.contains(location) {
                showContextMenu(at: event)
                return true
            }

        case .keyDown:
            if event.keyCode == 53 { // 53 = Esc
                collapse()
                return true
            }

        default:
            break
        }
        return false
    }

    /// Entscheidet anhand der Mausposition zwischen Ruhe- und Hover-Zustand.
    private func handleMouseMoved(to location: CGPoint, isNewVisit: Bool = true) {
        switch model.mode {
        case .idle:
            // Etwas großzügiger als die Notch selbst, damit es sich leicht "trifft".
            let hot = model.screenRect(for: .idle).insetBy(dx: -8, dy: -4)
            if hot.contains(location) {
                model.cancelPeek()   // lugt er gerade hervor? → abbrechen, jetzt kommt das richtige Gesicht
                setMode(.hover)
                model.pointer = location
                if model.showFace {
                    if isNewVisit { model.buddyVisit() }   // schmollt er noch? (siehe BuddySulk.swift)
                    if model.presence == .here { model.flash(.surprised, for: 0.7) }  // "Oh, hallo!"
                }
            }
        case .hover:
            // Etwas Spielraum, damit die Insel am Rand nicht flackert.
            let hot = model.screenRect(for: .hover).insetBy(dx: -6, dy: -6)
            if hot.contains(location) {
                model.pointer = location   // Augen folgen der Maus
                detectShake(at: location)
                detectFastMove(at: location)
            } else {
                setMode(.idle)
                model.pointer = nil
                recentMoves.removeAll()
            }
        case .expanded:
            // Schließt nur per Klick außerhalb oder Esc.
            // Das Gesicht schaut weiter der Maus hinterher – und wird auch hier beim Schütteln wütend.
            model.pointer = location
            detectShake(at: location)
            detectFastMove(at: location)
        }
    }

    /// Letzte Mausposition + Zeit, um die Geschwindigkeit zu messen.
    private var lastMove: (time: TimeInterval, point: CGPoint)?

    /// Erkennt eine schnelle Mausbewegung (über ca. 1400 pt/s) → weckt den schlafenden Buddy.
    private func detectFastMove(at point: CGPoint) {
        let now = ProcessInfo.processInfo.systemUptime
        defer { lastMove = (now, point) }
        guard let last = lastMove else { return }
        let dt = now - last.time
        guard dt > 0, dt < 0.1 else { return }   // nur direkt aufeinanderfolgende Bewegungen
        let speed = hypot(point.x - last.point.x, point.y - last.point.y) / dt
        if speed > 1400 { model.nudge() }
    }

    /// Erkennt, ob die Maus wild hin und her geschüttelt wird → das Gesicht wird kurz wütend.
    /// Kriterium: in den letzten 0,8 s mindestens 4 Richtungswechsel und über 150 pt Weg.
    private func detectShake(at location: CGPoint) {
        // Nachts (müde oder schlafend) wird er nicht wütend – schlafend wird er stattdessen geweckt.
        // Schmollt er gerade (ist weg), ist Schütteln ihm egal.
        guard model.showFace, model.presence == .here,
              !model.isAsleep, !BuddyTime.isNight(.now) else { return }
        let now = ProcessInfo.processInfo.systemUptime
        recentMoves.append((now, location.x))
        recentMoves.removeAll { now - $0.time > 0.8 }

        var reversals = 0, travel: CGFloat = 0, lastDirection: CGFloat = 0
        for i in recentMoves.indices.dropFirst() {
            let dx = recentMoves[i].x - recentMoves[i - 1].x
            travel += abs(dx)
            guard abs(dx) > 2 else { continue }        // winzige Zitterer ignorieren
            let direction: CGFloat = dx > 0 ? 1 : -1
            if lastDirection != 0 && direction != lastDirection { reversals += 1 }
            lastDirection = direction
        }
        if reversals >= 4 && travel > 150 {
            recentMoves.removeAll()
            // Gehört das Schütteln noch zur selben "Attacke"? (Pause unter 1,5 s)
            if shakeStreakStart == nil || now - lastShake > 1.5 { shakeStreakStart = now }
            lastShake = now
            if let start = shakeStreakStart, now - start >= IslandModel.shakeSecondsUntilLeaving {
                // Hört einfach nicht auf → er geht beleidigt weg.
                shakeStreakStart = nil
                model.leaveInAnger()
            } else {
                model.flash(.angry, for: 1.8)
            }
        }
    }

    // MARK: - Kontextmenü (Rechtsklick)

    private func showContextMenu(at event: NSEvent) {
        let menu = NSMenu()
        let settingsAction = MenuAction { [weak self] in self?.showSettings() }
        let settings = NSMenuItem(title: "Einstellungen…", action: #selector(MenuAction.run), keyEquivalent: ",")
        settings.target = settingsAction
        settings.representedObject = settingsAction // hält das Objekt am Leben (target ist "weak")
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Notch Dashboard beenden",
                                action: #selector(NSApplication.terminate(_:)),
                                keyEquivalent: "q"))
        if let view = panel.contentView {
            NSMenu.popUpContextMenu(menu, with: event, for: view)
        }
    }
}

/// Kleiner Helfer: Menüeinträge in AppKit brauchen ein Objekt mit @objc-Methode als Ziel.
/// Damit können wir stattdessen einfach eine Swift-Closure übergeben.
@MainActor
private final class MenuAction: NSObject {
    private let handler: () -> Void

    init(_ handler: @escaping () -> Void) {
        self.handler = handler
    }

    @objc func run() {
        handler()
    }
}
