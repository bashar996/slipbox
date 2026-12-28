import Foundation
import SlipboxCore

/// Where a quick slip was started. Becomes the slip's origin, shown with its icon in the inbox.
/// The Shortcuts-facing version of this is `CaptureSource` (an `AppEnum` compiled into the app and the
/// widget extension, ios/Slipbox/AppShared); it has the same first four cases and raw values.
public enum SlipSource: String, Codable, Sendable, CaseIterable {
    case actionButton, controlCenter, lockScreen, shortcuts
    /// Dictate on Slipbox's panel in the Quarto shelf. Not a Shortcuts value.
    case shelfDictate

    public var origin: CaptureOrigin {
        switch self {
        case .actionButton: .actionButton
        case .controlCenter: .controlCenter
        case .lockScreen: .lockScreen
        case .shortcuts: .shortcuts
        case .shelfDictate: .mobileVoice
        }
    }
}

/// A request to show the quick slip sheet, handed from an intent to the app.
public struct QuickSlipRequest: Identifiable, Equatable, Codable, Sendable {
    public var id = UUID()
    public var source: SlipSource
    public var listen: Bool

    public init(source: SlipSource, listen: Bool) {
        self.source = source
        self.listen = listen
    }
}

/// Hands quick slip requests to the running app. The app sets `handler` when it starts; in the widget
/// extension it stays nil, and the intent opens the app, where it runs again with the handler set.
@MainActor
public enum QuickSlipRouter {
    public static var handler: ((QuickSlipRequest) -> Void)?
}
