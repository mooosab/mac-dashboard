# Notch Dashboard

Ein persönliches Dashboard für macOS im Stil der iPhone-„Dynamic Island“. Es sitzt direkt an der Notch des MacBooks.

Im Ruhezustand ist die Insel unsichtbar und verschmilzt mit der Notch. Fährt man mit der Maus darüber, wächst sie mit einer weichen Animation. Ein Klick klappt sie zu einem Panel mit Kacheln auf: Termine, To-dos, Gebetszeiten, Wetter, Projekte und Klausuren.

## Funktionen

### Die Insel

| Zustand | Verhalten |
|---|---|
| **Ruhezustand** | Schwarz und so groß wie die Notch, dadurch fast unsichtbar |
| **Hover** | Wird etwas größer und zeigt einen dunklen Schimmer in der gewählten Farbe |
| **Klick** | Klappt zum Dashboard auf. Esc oder ein Klick außerhalb schließt es wieder |
| **Gebets-Countdown** | Erscheint X Minuten vor dem nächsten Gebet direkt in der geschlossenen Insel (z. B. „Asr · 12 min“). Zur Gebetszeit zeigt sie „Jetzt: Asr“, auf Wunsch mit Hinweiston |

Auf Bildschirmen ohne Notch, etwa einem externen Monitor, erscheint die Insel als kleine Pille oben in der Mitte.

### Widgets

- **Kalender:** heute und die nächsten 7 Tage aus Apple Kalender (auch eingebundene Accounts wie Outlook). Der nächste Termin ist mit Countdown hervorgehoben.
- **To-dos:** offene Erinnerungen aus Apple Erinnerungen, direkt abhakbar.
- **Gebetszeiten:** alle fünf Gebete und der Sonnenaufgang, offline berechnet. Das nächste Gebet ist hervorgehoben.
- **Wetter:** aktuelle Lage, Vorschau für die nächsten Stunden und Tage.
- **Projekte:**
  - *Code-Projekte (automatisch):* Ordner, in denen zuletzt mit Claude Code gearbeitet wurde. Ein Klick öffnet den Ordner in VS Code.
  - *Eigene Projekte:* Status, nächster Schritt, Deadline und Fortschritt, optional mit einem Code-Ordner verknüpft.
- **Klausuren:** Prüfungen mit Countdown in Tagen.

### Einstellungen

Zu öffnen per Rechtsklick auf die Insel oder über das Zahnrad im Panel.

- **Design:** Farbe der Insel und des Panels
- **Widgets:** ein- und ausschalten, Reihenfolge per Drag & Drop
- **Standort:** automatisch über die Ortungsdienste oder manuell (Stadtsuche oder Koordinaten)
- **Gebetszeiten:** Berechnungsmethode (Diyanet, MWL, ISNA …), Asr (Standard/Hanafi), Vorlaufzeit für den Countdown, Ton, Minuten-Korrektur pro Gebet
- **Projekte und Klausuren** verwalten

## Voraussetzungen

- macOS 26 auf Apple Silicon
- Swift 6.2. Die Command Line Tools reichen, Xcode wird nicht benötigt:
  ```bash
  xcode-select --install
  ```

## Bauen und starten

```bash
git clone <repo-url>
cd mac-dashboard
./run.sh
```

`run.sh` baut die App im Release-Modus, packt sie als `NotchDashboard.app`, signiert sie ad-hoc und startet sie neu. Eine bereits laufende Instanz wird vorher beendet.

Beim ersten Start fragt macOS nach dem Zugriff auf **Kalender**, **Erinnerungen** und **Standort**.

**Beenden:** Rechtsklick auf die Insel → *Notch Dashboard beenden*. Die App hat kein Dock-Icon.

### Gebets-Countdown testen

```bash
./run.sh --prayer-test
```

Simuliert ein Gebet „Test“ 90 Sekunden nach dem Start. Der Countdown erscheint sofort in der Insel.

## Datenquellen

| Was | Woher | Hinweis |
|---|---|---|
| Termine und To-dos | Apple EventKit | lokal |
| Gebetszeiten | [Adhan](https://github.com/batoulapps/adhan-swift) | offline berechnet |
| Wetter | [Open-Meteo](https://open-meteo.com) | kostenlos, kein API-Key. Der Standort wird auf ca. 1 km gerundet gesendet |
| Stadtsuche | [Open-Meteo Geocoding](https://open-meteo.com/en/docs/geocoding-api) | es wird nur der eingegebene Ortsname gesendet |
| Code-Projekte | `~/.claude/projects/` | lokal, aus den Session-Dateien von Claude Code |

Gespeichert werden:
- **Einstellungen** in `UserDefaults` (Bundle-ID `local.notchdashboard`)
- **Eigene Projekte und Klausuren** in `~/Library/Application Support/NotchDashboard/data.json`

## Projektstruktur

```
Sources/NotchDashboard/
├── App/          Einstieg, AppDelegate, AppServices (bündelt alle Services)
├── Island/       Notch-Panel, Form, Zustände, Maus-Erkennung, Gebets-Countdown
├── Dashboard/    Panel-Layout, Kachel-Rahmen, Editoren
├── Widgets/      eine View pro Widget (Calendar, Reminders, Prayer, Weather, Projects, Exams)
├── Services/     Datenquellen: EventKit, Standort, Gebetszeiten, Wetter, Claude-Projekte
├── Storage/      Einstellungen und JSON-Speicher
├── Settings/     Einstellungsfenster
└── Shared/       Hilfsfunktionen (z. B. Countdown-Texte)
```

Die Architektur:
- **Oberfläche:** SwiftUI. Das Fenster über der Menüleiste ist ein randloses `NSPanel` aus AppKit.
- **Datenfluss:** Die Services sind `@Observable` und werden über die SwiftUI-Environment an die Views gereicht.

## Bekannte Einschränkungen

- **Berechtigungen nach dem Neubauen:** Wegen der Ad-hoc-Signatur kann macOS nach jedem Neubau erneut nach Kalender- und Standort-Zugriff fragen.
- **Gebetszeiten:** Sie werden berechnet und können von offiziellen Tabellen um 1–2 Minuten abweichen. Mit der Minuten-Korrektur in den Einstellungen lassen sie sich angleichen.
- **Esc im Editor:** Esc schließt das ganze Panel, auch während ein Projekt oder eine Klausur bearbeitet wird.
