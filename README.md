<div align="center">

# Notch Dashboard

**A Dynamic Island-style dashboard that lives in your MacBook's notch.**

Calendar, to-dos, prayer times, weather, projects, exams and daily goals, one hover away.

![macOS 26](https://img.shields.io/badge/macOS-26-black?logo=apple)
![Swift 6.2](https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0A84FF)
![License: MIT](https://img.shields.io/badge/License-MIT-green)

[![Download for macOS](https://img.shields.io/badge/Download-for%20macOS-0A84FF?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/mooosab/mac-dashboard/releases/latest)

<sub>Latest version: <a href="https://github.com/mooosab/mac-dashboard/releases/latest"><img src="https://img.shields.io/github/v/release/mooosab/mac-dashboard?label=&color=555" alt="latest release" align="absmiddle"></a> · macOS 26 · Apple Silicon · free and open source</sub>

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

**The buddy.** On hover, a small face appears under the notch. It blinks, follows your mouse and reacts to what's going on:

- It's surprised when you show up, cheers when you check off goals and to-dos, and jumps for joy when all daily goals are done.
- It looks sad about overdue to-dos and worried when an exam is only a few days away.
- After 11 PM it gets sleepy. It yawns and sometimes nods off, and a quick mouse movement wakes it up.
- Shake the mouse over it and it gets angry. Keep going and it leaves in a huff and sulks for a while. Getting things done helps it forgive you.
- Every now and then it peeks out from behind the notch.

You can turn the face off in the settings.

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

There are two ways to install Notch Dashboard: **download** the ready-made app (easiest), or **build** it yourself from source.

**Requirements:** a Mac with **Apple Silicon** (M1 or later) running **macOS 26**. A notch is recommended but not required.

### Option 1: Download (recommended)

1. Download **`NotchDashboard-…-macOS-arm64.zip`** from the [latest release](https://github.com/mooosab/mac-dashboard/releases/latest) (under *Assets*).
2. Unzip it and drag **`NotchDashboard.app`** into your **Applications** folder.
3. Open the app. The first time, **macOS blocks it**. This is expected, see [If macOS blocks the app](#if-macos-blocks-the-app) below. You only need to allow it once.

### Option 2: Build from source

For developers, or if you'd rather not run a downloaded app. Xcode is *not* required, the Command Line Tools with **Swift 6.2** are enough.

```bash
xcode-select --install     # only if `swift --version` doesn't print 6.2 or later
git clone https://github.com/mooosab/mac-dashboard.git
cd mac-dashboard
./run.sh
```

`run.sh` does the following:
1. builds the app in release mode and packages it as `NotchDashboard.app`
2. signs it ad hoc
3. copies it to `/Applications`
4. launches it

The first build takes a minute while Swift Package Manager fetches the dependencies. Apps you build yourself are not blocked by Gatekeeper.

### If macOS blocks the app

The app is signed ad hoc and not notarized by Apple, because notarization requires a paid Apple Developer account (see [#5](https://github.com/mooosab/mac-dashboard/issues/5)). So when you open a **downloaded** copy for the first time, macOS refuses with one of these messages:

- *"NotchDashboard" cannot be opened because Apple cannot check it for malicious software*, or *"NotchDashboard" Not Opened*
- *"NotchDashboard" is damaged and can't be opened*

The app isn't broken. macOS just doesn't know who made it. Fix it with either option below.

**Option A: System Settings**
1. Try to open the app once and close the warning.
2. Open **System Settings → Privacy & Security**.
3. Scroll down to the message about NotchDashboard and click **Open Anyway**.
4. Confirm with your password or Touch ID. From then on, the app opens normally.

**Option B: Terminal**

This is required if macOS says the app *"is damaged"*, because that message doesn't offer an "Open Anyway" button:

```bash
xattr -dr com.apple.quarantine /Applications/NotchDashboard.app
```

This removes the "downloaded from the internet" flag, after which the app opens normally. Only do this for apps from a source you trust.

### After installing

**Grant permissions.** On first launch, macOS asks for access to:

| Permission | Used for |
|---|---|
| Calendars | the Calendar widget |
| Reminders | the To-dos widget |
| Location | prayer times and weather. You can set a city manually instead |

You can change these later in **System Settings → Privacy & Security**.

**Launch at login (optional).** Right-click the island → **Einstellungen…** → **Allgemein** → **Beim Anmelden starten**.

### Updating

- **Downloaded:** get the newest ZIP from [Releases](https://github.com/mooosab/mac-dashboard/releases/latest) and replace the app in Applications. Your settings and data are kept.
- **Built from source:** run `git pull` and then `./run.sh` in the `mac-dashboard` folder.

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
| **General** | Launch at login. Show the buddy face on hover. Island and panel color: presets or any custom color |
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
├── Island/       notch panel, shape, states, mouse handling, prayer countdown, buddy face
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
