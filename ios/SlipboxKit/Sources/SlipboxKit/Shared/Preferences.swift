import SwiftUI
import SlipboxCore

/// Preferences sit outside the box, in user defaults (handover sections 4 and 10). Read them with
/// `@AppStorage(Preferences.coachingKey) private var coaching: CoachingLevel = .strong`.
///
/// Language is not stored here: the app uses the system's per-app language setting (Settings › Slipbox
/// › Language), which the in-app Language row opens. See ios/README.md.
enum Preferences {
    static let coachingKey = "coaching"
    static let appearanceKey = "appearance"
}

extension Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
