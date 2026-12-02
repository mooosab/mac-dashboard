<div align="center">

# Notch Dashboard

**A Dynamic Island-style dashboard that lives in your MacBook's notch.**

Calendar, to-dos, prayer times, weather, projects, exams and daily goals, one hover away.

![macOS 26](https://img.shields.io/badge/macOS-26-black?logo=apple)
![Swift 6.2](https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0A84FF)
![License: MIT](https://img.shields.io/badge/License-MIT-green)

![Notch Dashboard: island and open panel](docs/screenshots/hero.png)

<sub>All screenshots show made-up sample data.</sub>

</div>

---

## Contents

- [How it works](#how-it-works)
- [Widgets](#widgets)
- [Installation](#installation)
- [Usage](#usage)
- [Settings](#settings)
- [Privacy](#privacy)
- [Project structure](#project-structure)
- [Known limitations](#known-limitations)
- [License](#license)

## How it works

The dashboard has three states:

| State | What you see |
|---|---|
| **Idle** | A black shape exactly the size of the notch, so it's practically invisible |
| **Hover** | The island grows with a spring animation and picks up a subtle tint in your chosen color |
| **Open** | Click and the island unfolds into a full panel of widgets. Press Esc or click anywhere else to close it |

<p align="center">
  <img src="docs/screenshots/hover.png" alt="Island on hover" width="624">
</p>

**Prayer countdown.** A few minutes before the next prayer, the closed island widens and counts down ("Asr · 12 min"). At prayer time it shows "Jetzt: Asr", with an optional sound, then shrinks back.

![Prayer countdown in the island](docs/screenshots/prayer-countdown.png)

On displays without a notch, such as an external monitor, the island appears as a small pill at the top center.

## Widgets

![Dashboard panel](docs/screenshots/panel.png)

| Widget | What it shows |
|---|---|
| 📅 **Calendar** | Today and the next 7 days from Apple Calendar, including linked accounts like Outlook or Google. The next event is highlighted with a live countdown |
| ✅ **To-dos** | Open reminders from Apple Reminders, which you can check off right in the panel |
| 🌙 **Prayer times** | The five daily prayers plus sunrise, calculated offline. The next prayer is highlighted |
| ⛅ **Weather** | Current conditions, the next hours and a few days ahead |
| 📁 **Projects** | Your own projects with status, next step, deadline and progress. Link a folder and the project shows when you last worked on it, with one-click access to VS Code. Folders you recently opened with Claude Code show up as suggestions and can be added with ⊕ |
| 🎓 **Exams** | Upcoming exams with a countdown in days |
| 🎯 **Daily goals** | Goals you set yourself. Check them off during the day. They stay visible, and they reset every morning at 4:00 AM |

Every widget can be turned on or off and reordered. The panel uses 3 columns for up to 6 widgets and 4 columns for more.

## Installation

### Requirements

- A Mac with **Apple Silicon** running **macOS 26**. A notch is recommended but not required.
- **Swift 6.2**. Xcode is *not* required, the Command Line Tools are enough.

### 1. Install the Command Line Tools

Skip this step if `swift --version` already prints 6.2 or later.

```bash
xcode-select --install
```

### 2. Clone the repository

```bash
git clone https://github.com/mooosab/mac-dashboard.git
cd mac-dashboard
```

### 3. Build and install

```bash
./run.sh
```

The script:
1. builds the app in release mode
2. packages it as `NotchDashboard.app`
3. signs it ad hoc
4. copies it to `/Applications`
5. launches it

The first build takes a minute while Swift Package Manager fetches the dependencies.

### 4. Grant permissions

On first launch, macOS asks for access to:

| Permission | Used for |
|---|---|
| Calendars | the Calendar widget |
| Reminders | the To-dos widget |
| Location | prayer times and weather. You can set a city manually instead |

You can change these later in **System Settings → Privacy & Security**.

### 5. Optional: launch at login

Right-click the island → **Einstellungen…** → **Allgemein** → **Beim Anmelden starten**.

### If macOS blocks the app

> [!NOTE]
> This doesn't happen if you build the app yourself with `./run.sh` as described above. Gatekeeper only checks apps that were *downloaded*, for example a zipped `NotchDashboard.app` someone sent you.

The app is signed ad hoc and not notarized by Apple, because notarization requires a paid Apple Developer account. So when you open a downloaded copy for the first time, macOS may refuse with one of these messages:

- *"NotchDashboard" cannot be opened because Apple cannot check it for malicious software*, or *"NotchDashboard" Not Opened*
- *"NotchDashboard" is damaged and can't be opened*

The app isn't broken. macOS just doesn't know who made it. Fix it with either option below.

**Option A: System Settings**
1. Try to open the app once and close the warning.
2. Open **System Settings → Privacy & Security**.
3. Scroll down to the message about NotchDashboard and click **Open Anyway**.
4. Confirm with your password or Touch ID. From then on, the app opens normally.

On older macOS versions, right-click the app → **Open** also works. On current macOS that shortcut no longer bypasses Gatekeeper.

**Option B: Terminal**

This is required if macOS says the app *"is damaged"*, because that message doesn't offer an "Open Anyway" button:

```bash
xattr -dr com.apple.quarantine /Applications/NotchDashboard.app
```

This removes the "downloaded from the internet" flag, after which the app opens normally. Only do this for apps from a source you trust.

### Updating

```bash
cd mac-dashboard
git pull
./run.sh
```

### Uninstalling

```bash
pkill -x NotchDashboard                               # quit the app
rm -rf /Applications/NotchDashboard.app               # remove the app
rm -rf ~/Library/Application\ Support/NotchDashboard  # remove projects, exams, goals
defaults delete local.notchdashboard                  # remove settings
```

If you enabled launch at login, also remove the app under **System Settings → General → Login Items**.

## Usage

| Action | How |
|---|---|
| Open the dashboard | Hover over the notch, then click |
| Close it | Esc, or click anywhere outside |
| Open settings | Right-click the island → **Einstellungen…**, or click the ⚙︎ in the panel |
| Quit | Right-click the island → **Notch Dashboard beenden** |
| Start again | Spotlight (⌘ Space) → "Notch Dashboard" |

### Test the prayer countdown

```bash
./run.sh --prayer-test
```

This simulates a prayer named "Test" 90 seconds after launch, so you can see the full countdown without waiting for a real prayer.

## Settings

![Settings window](docs/screenshots/settings.png)

| Tab | Options |
|---|---|
| **General** | Launch at login. Island and panel color: presets or any custom color |
| **Widgets** | Turn widgets on or off and drag to reorder them |
| **Location** | Automatic (Location Services), or manual via city search or coordinates |
| **Prayer times** | Calculation method (Diyanet, MWL, ISNA, Umm al-Qura and more), Asr method (standard or Hanafi), countdown lead time (5–30 min), sound, and a per-prayer minute adjustment to match your local timetable |
| **Projects** | How many days a code folder counts as "active", and your projects |
| **Exams** | Add, edit and delete exams |
| **Daily goals** | Add, edit, delete and reorder goals |

## Privacy

Everything stays on your Mac except two requests to [Open-Meteo](https://open-meteo.com), which is free and needs no account or API key:

| Data | Where it goes |
|---|---|
| Calendar events, reminders | read locally via EventKit, never sent anywhere |
| Prayer times | calculated offline with [Adhan](https://github.com/batoulapps/adhan-swift) |
| Weather | your location, rounded to about 1 km, is sent to Open-Meteo |
| City search | only the city name you type is sent to Open-Meteo |
| Projects | read locally from `~/.claude/projects/` and from the folders you link |

Your own data is stored locally:
- **Settings** in `UserDefaults` (`local.notchdashboard`)
- **Projects, exams and goals** in `~/Library/Application Support/NotchDashboard/data.json`

## Project structure

```
Sources/NotchDashboard/
├── App/          entry point, AppDelegate, AppServices (wires up all services)
├── Island/       notch panel, shape, states, mouse handling, prayer countdown
├── Dashboard/    panel layout, tile frame, editors
├── Widgets/      one view per widget
├── Services/     data sources: EventKit, location, prayer times, weather, projects
├── Storage/      settings and JSON storage
├── Settings/     settings window
└── Shared/       helpers
```

**How it's built:**
- **UI:** SwiftUI. The window above the menu bar is a borderless, non-activating AppKit `NSPanel`.
- **Data flow:** The services are `@Observable` classes, passed to the views through the SwiftUI environment.
- **Packaging:** It's a plain Swift package with no Xcode project. `run.sh` builds the `.app` bundle by hand.

## Known limitations

- **The UI is in German only.**
- **Permission prompts after rebuilding:** Because of the ad-hoc signature, macOS may ask for permissions again after a rebuild.
- **Not notarized:** Downloaded copies of the app trigger a Gatekeeper warning. See [If macOS blocks the app](#if-macos-blocks-the-app).
- **Prayer times are calculated,** so they can differ from official timetables by a minute or two. Use the per-prayer adjustment to match yours.
- **Esc in an editor:** Esc closes the whole panel, even while an editor is open.

## License

[MIT](LICENSE) © 2026 Musab Yaman
