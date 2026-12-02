// Einstiegspunkt der App.
// Wir starten bewusst "klassisch" mit AppKit (statt SwiftUI-`App`), weil wir
// ein spezielles Fenster (NSPanel über der Menüleiste) selbst steuern müssen.

import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate

// .accessory = kein Dock-Icon, keine Menüleiste (passt zu LSUIElement in der Info.plist).
app.setActivationPolicy(.accessory)
app.run()
