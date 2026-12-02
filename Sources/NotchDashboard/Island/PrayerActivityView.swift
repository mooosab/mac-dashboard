import SwiftUI

/// Inhalt der geschlossenen Insel während des Gebets-Countdowns:
///
///   [ 🌙 ]  ███ Notch ███  [ Asr · 12 min ]
///
/// Links und rechts der echten Notch ist die Insel breiter ("Flügel"),
/// in der Mitte verdeckt die Kamera-Aussparung den Inhalt ohnehin.
struct PrayerActivityView: View {
    let status: IslandPrayerStatus
    let notchWidth: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: isNow ? "bell.fill" : "moon.stars.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.mint)
                .symbolEffect(.pulse, isActive: isNow)
                .frame(maxWidth: .infinity)

            Color.clear.frame(width: notchWidth) // Platz für die echte Notch

            Text(text)
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(isNow ? .mint : .white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText()) // Zahlen "rollen" beim Wechsel
                .frame(maxWidth: .infinity)
        }
    }

    private var isNow: Bool {
        if case .now = status { return true }
        return false
    }

    private var text: String {
        switch status {
        case let .countdown(name, minutes): "\(name) · \(minutes) min"
        case let .now(name): "Jetzt: \(name)"
        }
    }
}
