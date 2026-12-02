import SwiftUI

/// Die Form der Insel: oben links/rechts kleine, nach innen gewölbte "Ohren"
/// (so geht sie weich in die Menüleiste über), unten große runde Ecken.
///
///   ╲________________╱   ← Ohren (earRadius)
///    │              │
///    ╰──────────────╯    ← untere Ecken (bottomRadius)
struct NotchShape: Shape {
    var earRadius: CGFloat
    var bottomRadius: CGFloat

    /// Damit SwiftUI die Radien flüssig animieren kann, geben wir sie als
    /// "animierbare Daten" heraus.
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(earRadius, bottomRadius) }
        set {
            earRadius = newValue.first
            bottomRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let e = earRadius
        // Unterer Radius darf nicht größer sein als der verfügbare Platz.
        let b = min(bottomRadius, (rect.width - 2 * e) / 2, rect.height / 2)

        var p = Path()
        // SwiftUI-Koordinaten: (0,0) ist oben links, y wächst nach unten.
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        // linkes Ohr
        p.addQuadCurve(to: CGPoint(x: rect.minX + e, y: rect.minY + e),
                       control: CGPoint(x: rect.minX + e, y: rect.minY))
        // linke Kante nach unten
        p.addLine(to: CGPoint(x: rect.minX + e, y: rect.maxY - b))
        // unten links
        p.addQuadCurve(to: CGPoint(x: rect.minX + e + b, y: rect.maxY),
                       control: CGPoint(x: rect.minX + e, y: rect.maxY))
        // Unterkante
        p.addLine(to: CGPoint(x: rect.maxX - e - b, y: rect.maxY))
        // unten rechts
        p.addQuadCurve(to: CGPoint(x: rect.maxX - e, y: rect.maxY - b),
                       control: CGPoint(x: rect.maxX - e, y: rect.maxY))
        // rechte Kante nach oben
        p.addLine(to: CGPoint(x: rect.maxX - e, y: rect.minY + e))
        // rechtes Ohr
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                       control: CGPoint(x: rect.maxX - e, y: rect.minY))
        p.closeSubpath()
        return p
    }
}
