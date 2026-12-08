import SwiftUI

// MARK: - Beleidigt sein
//
// Ablauf:
// 1. Wird der Buddy ca. 5 s am Stück geschüttelt, geht er wütend zur Seite weg.
// 2. Die nächsten 2–3 Besuche (zufällig) schmollt er: Er schaut nur wütend mit
//    einem Auge vom Rand herein.
// 3. Danach kommt er vorsichtig zurück: erst ein Auge, skeptisch – dann ganz, und freut sich.
// Versöhnen geht auch früher:
//  - Maus ein paar Sekunden ganz ruhig über der Insel lassen ("sanft sein") → kommt sofort zurück.
//  - Ein Tagesziel oder To-do abhaken → er schmollt einen Besuch weniger.
//
// Testmodus: `./run.sh --sulk-test` → geht schon nach 2 s Schütteln, verzeiht nach 2 s Ruhe.

extension IslandModel {
    static let sulkTest = CommandLine.arguments.contains("--sulk-test")

    /// So lange muss man ihn am Stück schütteln, bis er geht.
    static var shakeSecondsUntilLeaving: Double { sulkTest ? 2 : 5 }
    /// So lange muss die Maus still über der Insel ruhen, damit er verzeiht.
    static var stillSecondsToForgive: Double { sulkTest ? 2 : 5 }

    /// Jetzt reicht's: Er geht wütend weg.
    func leaveInAnger() {
        guard presence == .here else { return }
        sulkSide = Bool.random() ? 1 : -1
        sulkVisitsLeft = Int.random(in: 2...3)
        presence = .leaving
        // Die Weggeh-Animation dauert ca. 1,2 s – danach ist er "weg",
        // auch wenn die Maus die Insel inzwischen verlassen hat.
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if presence == .leaving { presence = .away }
        }
    }

    /// Wird bei jedem neuen Hover aufgerufen: ein Schmoll-Besuch weniger – oder er kommt zurück.
    func buddyVisit() {
        guard presence == .away else { return }
        if sulkVisitsLeft > 0 {
            sulkVisitsLeft -= 1
        } else {
            comeBack()
        }
    }

    /// Etwas erledigt (Ziel/To-do abgehakt): Er schmollt einen Besuch weniger.
    /// Ist das schon der letzte Schmoll-Besuch, kommt er gleich zurück.
    func appease() {
        guard presence == .away else { return }
        if sulkVisitsLeft > 0 {
            sulkVisitsLeft -= 1
            sulkPeeks += 1   // "Hmpf." – kurzer Blick weg und wieder her
        } else {
            comeBack()
        }
    }

    /// Kommt vorsichtig zurück (Animation siehe FaceView.returnAnimation).
    func comeBack() {
        guard presence == .away else { return }
        sulkVisitsLeft = 0
        presence = .returning
        Task {
            try? await Task.sleep(for: .seconds(3.4))
            if presence == .returning { presence = .here }
        }
    }
}
