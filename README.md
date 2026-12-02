# Notch Dashboard

A personal macOS dashboard in the style of the iPhone's Dynamic Island. It lives right at the MacBook's notch.

At rest it's invisible and blends into the notch. Hover over it and it grows with a soft spring animation. Click it and it unfolds into a panel of tiles: calendar, to-dos, prayer times, weather, projects, exams and daily goals.

## Features

### The island

| State | Behavior |
|---|---|
| **Idle** | Black and notch-sized, so it's practically invisible |
| **Hover** | Grows slightly, with a subtle tint in your chosen color |
| **Click** | Unfolds into the dashboard. Close it with Esc or by clicking outside |
| **Prayer countdown** | Shows up in the closed island a few minutes before the next prayer (e.g. "Asr · 12 min"). At prayer time it shows "Jetzt: Asr", with an optional sound |

On displays without a notch, such as an external monitor, the island appears as a small pill at the top center.

### Widgets

- **Calendar:** today and the next 7 days from Apple Calendar, including linked accounts like Outlook. The next event is highlighted with a countdown.
- **To-dos:** open reminders from Apple Reminders. Check them off right in the panel.
- **Prayer times:** the five daily prayers plus sunrise, calculated offline. The next prayer is highlighted.
- **Weather:** current conditions plus an hourly and daily forecast.
- **Projects:** one list:
  - *Your projects:* status, next step, deadline and progress. Link a folder to turn a project into a code project: it shows when you last worked on it and opens the folder in VS Code with one click.
  - *More projects:* folders you recently worked on with Claude Code that aren't linked to a project yet. Click to open in VS Code, or click ⊕ to add one to your projects.
- **Exams:** upcoming exams with a countdown in days.
- **Daily goals:** goals you set yourself, as many as you like. Checked goals stay visible as done, and every goal resets to open at **4:00 AM** each day.

With up to 6 widgets enabled the panel uses 3 columns. With 7 or more it switches to 4 columns.

### Settings

Open them by right-clicking the island or with the gear icon in the panel.

- **General:** launch at login, and the color of the island and panel
- **Widgets:** turn widgets on or off and reorder them by drag & drop
- **Location:** automatic via Location Services, or manual (city search or coordinates)
- **Prayer times:** calculation method (Diyanet, MWL, ISNA …), Asr (standard or Hanafi), countdown lead time, sound, and a per-prayer minute adjustment for matching an official timetable
- **Projects, exams and daily goals:** manage your entries

## Requirements

- macOS 26 on Apple Silicon
- Swift 6.2. The Command Line Tools are enough, Xcode isn't required:
  ```bash
  xcode-select --install
  ```

## Build & run

```bash
git clone <repo-url>
cd mac-dashboard
./run.sh
```

`run.sh` does the following:
1. builds the app in release mode and packages it as `NotchDashboard.app`
2. signs it ad hoc
3. quits a running instance and copies the app to `/Applications`
4. launches it from there

After that you can start it any time via Spotlight ("Notch Dashboard"), or turn on **Launch at login** in the settings.

On first launch, macOS asks for access to **Calendar**, **Reminders** and **Location**.

**Quit:** right-click the island → *Notch Dashboard beenden*. The app has no Dock icon.

### Testing the prayer countdown

```bash
./run.sh --prayer-test
```

This simulates a prayer named "Test" 90 seconds after launch, so the countdown appears in the island right away.

## Data sources

| What | Source | Note |
|---|---|---|
| Events and to-dos | Apple EventKit | local |
| Prayer times | [Adhan](https://github.com/batoulapps/adhan-swift) | calculated offline |
| Weather | [Open-Meteo](https://open-meteo.com) | free, no API key. The location is rounded to about 1 km before it's sent |
| City search | [Open-Meteo Geocoding](https://open-meteo.com/en/docs/geocoding-api) | only the typed city name is sent |
| Code projects | `~/.claude/projects/` | local, read from Claude Code's session files |
| Folder activity | linked folders | local, based on the newest file modification date |

Storage:
- **Settings** are stored in `UserDefaults` (bundle ID `local.notchdashboard`)
- **Projects, exams and daily goals** are stored in `~/Library/Application Support/NotchDashboard/data.json`

## Project structure

```
Sources/NotchDashboard/
├── App/          entry point, AppDelegate, AppServices (bundles all services)
├── Island/       notch panel, shape, states, mouse handling, prayer countdown
├── Dashboard/    panel layout, tile frame, editors
├── Widgets/      one view per widget (Calendar, Reminders, Prayer, Weather, Projects, Exams, Goals)
├── Services/     data sources: EventKit, location, prayer times, weather, Claude projects
├── Storage/      settings and JSON storage
├── Settings/     settings window
└── Shared/       helpers (countdown texts, folder picker, launch at login)
```

How it's built:
- **UI:** SwiftUI. The window above the menu bar is a borderless AppKit `NSPanel`.
- **Data flow:** The services are `@Observable` and are passed to the views through the SwiftUI environment.

## Known limitations

- **The UI is German only.**
- **Permission prompts after rebuilding:** Because of the ad-hoc signature, macOS may ask again for Calendar and Location access after each rebuild.
- **Prayer times are calculated,** so they can differ from official timetables by a minute or two. Use the minute adjustment in the settings to match them.
- **Esc in an editor:** Esc closes the whole panel, even while you're editing a project, exam or goal.
