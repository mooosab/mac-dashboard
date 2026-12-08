# Notch-Dashboard für macOS

Persönliches Dashboard im Stil der iPhone-„Dynamic Island", das an der Notch des MacBook Air sitzt.
Der Nutzer ist Swift-Anfänger: Erkläre Entscheidungen kurz und verständlich, halte den Code sauber und kommentiert.

## Umgebung & technische Vorgaben

- macOS 26, Apple Silicon (arm64), MacBook Air mit Notch
- Swift 6.2 über die **Command Line Tools – kein Xcode installiert**
- Projekt als **Swift Package** (SwiftPM), UI mit **SwiftUI**, AppKit wo nötig (Fenster/Panel)
- Der Nutzer arbeitet ausschließlich in **VS Code**
- Ein Skript `run.sh` muss:
  1. mit `swift build -c release` bauen
  2. daraus ein `.app`-Bundle erstellen (`NotchDashboard.app`) mit `Info.plist`, inkl.:
     - `NSCalendarsFullAccessUsageDescription`
     - `NSRemindersFullAccessUsageDescription`
     - `NSLocationWhenInUseUsageDescription`
     - `LSUIElement = true` (kein Dock-Icon, App lebt an der Notch)
  3. das Bundle ad-hoc signieren (`codesign --force --deep -s -`)
  4. die App starten (laufende Instanz vorher beenden)
- Später kommt evtl. Xcode dazu – der Code soll ohne Änderungen auch dort funktionieren.

## Konzept: drei Zustände der Insel

1. **Ruhezustand:** Schwarze, abgerundete Form, die nahtlos mit der Notch verschmilzt (oben mittig, über der Menüleiste). Fast unsichtbar.
2. **Hover:** Maus darüber → Insel wird mit weicher Spring-Animation etwas breiter/höher. Optional kurze Info (z. B. „Nächster Termin in 25 min").
3. **Klick:** Insel klappt animiert zu einem großen Panel auf, das aus der Notch „herauswächst". Klick außerhalb oder Esc → schrumpft zurück.

Technik-Hinweise:
- Randloses, nicht aktivierendes `NSPanel` auf hohem Window-Level (über der Menüleiste), auf allen Spaces sichtbar, auch über Vollbild-Apps
- Notch-Position/-Breite über `NSScreen.safeAreaInsets` bzw. `auxiliaryTopLeftArea`/`auxiliaryTopRightArea` bestimmen
- Fallback für Bildschirme ohne Notch (externer Monitor): Insel oben mittig wie eine kleine Pille
- Hover-Erkennung per Tracking-Area; Animationen mit SwiftUI `.spring`

## Sonderzustand: Gebets-Countdown in der geschlossenen Insel

- Erscheint **X Minuten vor** dem nächsten Gebet (Standard 15 min, einstellbar 5–30)
- Bleibt sichtbar **bis zur Gebetszeit**; links neben der Notch ein Icon (Mond/Moschee), rechts z. B. „Asr · 12 min"
- Zur Gebetszeit kurz „Jetzt: Asr", danach verschwindet es wieder
- Optional (einstellbar): Hinweiston zur Gebetszeit

## Großes Panel – Widgets

Alle Widgets lassen sich in den Einstellungen **ein-/ausschalten** und **per Drag & Drop sortieren**.

1. **Kalender** – heute + nächste 7 Tage, alle Kalender aus Apple Kalender (inkl. eingebundenem Outlook-Account) über **EventKit**. Nächster Termin hervorgehoben mit Countdown.
2. **To-dos** – aus Apple Erinnerungen (EventKit), direkt abhakbar.
3. **Gebetszeiten** – alle fünf Gebete des Tages (+ Sonnenaufgang), nächstes Gebet hervorgehoben. Offline berechnet, z. B. mit der Library **Adhan** (adhan-swift via SwiftPM).
4. **Wetter** – aktuell + kurze Vorschau. Über **Open-Meteo** (kostenlos, kein API-Key; WeatherKit geht ohne Developer-Account nicht).
5. **Projekte** – zwei Bereiche:
   - **Code-Projekte (automatisch):** Ordner, in denen zuletzt mit Claude Code gearbeitet wurde. Quelle: `~/.claude/projects/` (Session-Dateien enthalten das Arbeitsverzeichnis `cwd`; Aktivität über Änderungsdatum). Anzeige: Name + „zuletzt aktiv vor …". Nur Projekte der letzten N Tage (einstellbar, Standard 7). Klick öffnet den Ordner in VS Code (`open -a "Visual Studio Code" <pfad>`).
   - **Eigene Projekte (manuell):** z. B. „Praktikumsbericht", „Lernen IT-Security". Felder: Name, Status, nächster Schritt, optionale Deadline, optionaler Fortschritt (0–100 %). Direkt im Panel bearbeitbar.
   - Ein eigenes Projekt kann mit einem Code-Ordner **verknüpft** werden → zeigt dann zusätzlich „zuletzt aktiv vor …".
6. **Klausuren** – manuell eingetragene Prüfungen (Fach, Datum, Uhrzeit, Ort optional), sortiert, mit Countdown in Tagen.
7. **Tagesziele** – selbst angelegte Ziele, beliebig viele, abhakbar. Erledigte bleiben sichtbar (nur markiert). Jeden Tag um **4:00 Uhr** sind alle wieder offen (umgesetzt über einen „Ziel-Tag", der um 4:00 beginnt – kein Timer nötig). Ab 7 aktiven Widgets hat das Panel 4 statt 3 Spalten.

## Einstellungen (eigenes Fenster)

- Design: Farbe der Insel (Vorgaben + eigener Farbwähler). Ruhezustand bleibt schwarz, beim Hover erscheint die Farbe, das Panel ist in der Farbe gestaltet (Verlauf + getönte Kacheln)
- Widgets an/aus + Reihenfolge
- Standort: automatisch (CoreLocation) oder manuell (Stadt/Koordinaten)
- Gebetszeiten: Berechnungsmethode (Auswahl, z. B. Diyanet/Türkei, MWL, ISNA …), Asr-Berechnung (Hanafi/Standard, Standard: **Standard**, weil Diyanet mit Asr-ı evvel rechnet), Minuten-Korrektur pro Gebet (Standardwerte abgeglichen mit der App „Islam Vakti"), Vorlaufzeit für den Insel-Countdown, Ton an/aus
- Projekte: Zeitraum für „aktiv", eigene Projekte verwalten
- Klausuren verwalten
- Erreichbar über Rechtsklick auf die Insel bzw. ein Zahnrad im Panel
- Speicherung: `UserDefaults` bzw. JSON in `~/Library/Application Support/NotchDashboard/`

## Design

- Dunkel, schwarzer Hintergrund wie die Notch, abgerundete Ecken, dezente Farbakzente
- Flüssige, iPhone-artige Animationen (Spring), nichts Hektisches
- Kacheln im Panel, gut lesbar, nicht überladen

## Ideen für später

Geplante Neuerungen stehen als **GitHub Issues** im (öffentlichen) Repo: https://github.com/mooosab/mac-dashboard/issues
– aktuell #1 Englische Oberfläche, #2 Projekt mit einem Klick erledigen, #3 KI-Tagesbriefing, #4 Esc im Editor, #5 Notarisierung, #6 Schließ-Animation fehlt, #8 Widget anklicken öffnet passende App, #9 Vollbild: Chrome-Leiste bleibt nach Hover stehen (Ursache vermutlich `ignoresMouseEvents = false` + riesiges unsichtbares Panel; bevorzugter Fix: Fenster nur so groß wie die Insel).
Neue Ideen dort als Issue anlegen; beim Umsetzen im Commit „Closes #N" schreiben. Private Ideen (nicht für die Öffentlichkeit) nicht als Issue, sondern nur lokal festhalten.

## Vorgehen

1. Zuerst Architektur planen und dem Nutzer den Plan zeigen, bevor Code geschrieben wird.
2. In Phasen bauen, nach jeder Phase muss `./run.sh` eine lauffähige App liefern:
   - **Phase 1:** Insel an der Notch mit Hover-Animation und aufklappendem (noch leerem) Panel
   - **Phase 2:** Kalender + To-dos (EventKit, Berechtigungen)
   - **Phase 3:** Gebetszeiten-Widget + Countdown in der Insel
   - **Phase 4:** Wetter, Projekte, Klausuren
   - **Phase 5:** Einstellungsfenster, Widgets sortier-/abschaltbar
3. Unabhängige Teile (z. B. einzelne Widgets) gern parallel mit Subagents umsetzen.
4. Nach jeder Phase kurz erklären, was gebaut wurde und wie man es testet.
